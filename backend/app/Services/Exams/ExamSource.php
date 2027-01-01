<?php

namespace App\Services\Exams;

use RuntimeException;
use ZipArchive;

/**
 * The files of one exam: quiz.json, images/, exam.pdf and solutions.pdf, in a zip, in a folder, or a quiz.json alone.
 * Files are read by name and never unpacked, so a zip cannot write anything on the server.
 */
class ExamSource
{
    public const MAX_JSON = 5 * 1024 * 1024;

    public const MAX_IMAGE = 5 * 1024 * 1024;

    public const MAX_PDF = 50 * 1024 * 1024;

    private ?ZipArchive $zip = null;

    /** Where quiz.json is: "" or "maths-2025/", because phones often zip the folder itself. */
    private string $base = '';

    private function __construct() {}

    public static function open(string $path): self
    {
        $s = new self;
        if (is_dir($path)) {
            $s->base = rtrim($path, '/').'/';
            if (! is_file($s->base.'quiz.json')) {
                throw new InvalidExamFile(['There is no quiz.json in this folder.']);
            }

            return $s;
        }
        $start = (string) @file_get_contents($path, length: 4);
        if (str_starts_with($start, "PK\x03\x04")) {
            $zip = new ZipArchive;
            if ($zip->open($path, ZipArchive::RDONLY) !== true) {
                throw new InvalidExamFile(['This zip is damaged. Upload it again.']);
            }
            $s->zip = $zip;
            $s->base = $s->findQuizJson() ?? throw new InvalidExamFile(['There is no quiz.json in this zip.']);

            return $s;
        }
        if (in_array(ltrim($start, "\xEF\xBB\xBF \t\r\n")[0] ?? '', ['{'], true)) {
            $s->base = "\0".$path; // a quiz.json alone: no other files

            return $s;
        }
        throw new InvalidExamFile(['This is not a zip or a quiz.json file.']);
    }

    /** The one nearest to the top. Macs add copies under __MACOSX. */
    private function findQuizJson(): ?string
    {
        $found = [];
        for ($i = 0; $i < min($this->zip->numFiles, 5000); $i++) {
            $name = (string) $this->zip->getNameIndex($i);
            if (basename($name) === 'quiz.json' && ! str_starts_with($name, '__MACOSX/')) {
                $found[] = substr($name, 0, -strlen('quiz.json'));
            }
        }
        usort($found, fn ($a, $b) => substr_count($a, '/') <=> substr_count($b, '/'));

        return $found[0] ?? null;
    }

    public function json(): string
    {
        if (str_starts_with($this->base, "\0")) {
            return (string) file_get_contents(substr($this->base, 1), length: self::MAX_JSON);
        }

        return (string) $this->read('quiz.json', self::MAX_JSON);
    }

    /** A small file, whole. Null when it is not there. */
    public function read(string $name, int $max): ?string
    {
        $size = $this->size($name, $max);
        if ($size === null) {
            return null;
        }
        // The size in a zip is only what the zip says: never read more than that.
        $data = $this->zip ? $this->zip->getFromName($this->base.$name, $size + 1) : file_get_contents($this->base.$name);
        if ($data === false || strlen($data) !== $size) {
            throw $this->unreadable($name);
        }

        return $data;
    }

    /**
     * A big file, as a stream: a PDF can be 50 MB, and many servers give PHP only 128 MB of memory.
     *
     * @return ?resource null when it is not there
     */
    public function stream(string $name, int $max)
    {
        $size = $this->size($name, $max);
        if ($size === null) {
            return null;
        }
        if (! $this->zip) {
            return fopen($this->base.$name, 'rb') ?: throw $this->unreadable($name);
        }
        // Out of the zip into a file without a name. PHP deletes it when it is closed.
        $in = $this->zip->getStream($this->base.$name) ?: throw $this->unreadable($name);
        $out = tmpfile() ?: throw new RuntimeException('The server could not make a temporary file.');
        $copied = stream_copy_to_stream($in, $out, $size + 1);
        fclose($in);
        if ($copied !== $size) {
            throw $this->unreadable($name);
        }
        rewind($out);

        return $out;
    }

    /** Null when it is not there. */
    private function size(string $name, int $max): ?int
    {
        // A name from quiz.json must stay inside the folder.
        if (str_starts_with($this->base, "\0") || str_contains($name, '..') || str_starts_with($name, '/') || str_contains($name, "\0")) {
            return null;
        }
        $path = $this->base.$name;
        if ($this->zip) {
            $size = $this->zip->statName($path)['size'] ?? null;
        } else {
            $size = is_file($path) && ! is_link($path) ? filesize($path) : null;
        }
        if ($size !== null) {
            $this->checkSize($name, $size, $max);
        }

        return $size;
    }

    private function unreadable(string $name): InvalidExamFile
    {
        return new InvalidExamFile(["$name could not be read. Make the zip again."]);
    }

    private function checkSize(string $name, int $size, int $max): void
    {
        if ($size > $max) {
            throw new InvalidExamFile(["$name is too big: ".round($size / 1048576, 1).' MB. The most is '.intdiv($max, 1048576).' MB.']);
        }
    }
}
