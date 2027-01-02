<?php

namespace App\Services\Exams;

use Closure;
use RuntimeException;
use ZipArchive;

/**
 * The files of one exam: quiz.json, images/, exam.pdf and solutions.pdf, in a zip, in a folder, or a quiz.json alone.
 * Files are read by name and never unpacked into a folder, so a zip cannot write anything on the server.
 */
class ExamSource
{
    public const MAX_JSON = 5 * 1024 * 1024;

    public const MAX_IMAGE = 5 * 1024 * 1024;

    public const MAX_PDF = 50 * 1024 * 1024;

    /** One exam zip inside a big zip. */
    public const MAX_ZIP = 120 * 1024 * 1024;

    private ?ZipArchive $zip = null;

    /** @var ?resource the exam zip taken out of a big zip. PHP deletes the file when this source is gone. */
    private $unpacked = null;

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
            $s->zip = self::openZip($path);
            [$exams, $zips] = $s->inside();
            if (count($exams) + count($zips) > 1) {
                throw new InvalidExamFile(['There are '.(count($exams) + count($zips)).' exams in this zip. Load it by itself, from the list of exams.']);
            }
            $s->base = $exams[0] ?? throw new InvalidExamFile(['There is no quiz.json in this zip.']);

            return $s;
        }
        if (in_array(ltrim($start, "\xEF\xBB\xBF \t\r\n")[0] ?? '', ['{'], true)) {
            $s->base = "\0".$path; // a quiz.json alone: no other files

            return $s;
        }
        throw new InvalidExamFile(['This is not a zip or a quiz.json file.']);
    }

    /**
     * The exams of one big zip, as zips or as folders, by name. Each is opened only when it is its turn, so one
     * that is damaged does not stop the others. Null when the file is not such a zip: then it is one exam.
     *
     * @return ?array<string, Closure(): self>
     */
    public static function several(string $path): ?array
    {
        if (! is_file($path) || file_get_contents($path, length: 4) !== "PK\x03\x04") {
            return null;
        }
        $big = new self;
        $big->zip = self::openZip($path);
        [$exams, $zips] = $big->inside();
        if ($zips === [] && count($exams) < 2) {
            return null;
        }
        $all = [];
        foreach ($exams as $base) {
            $all[rtrim($base, '/')] = function () use ($big, $base) {
                $s = new self;
                $s->zip = $big->zip;
                $s->base = $base;

                return $s;
            };
        }
        foreach ($zips as $name) {
            $all[$name] = function () use ($big, $name) {
                $file = $big->stream($name, self::MAX_ZIP);
                $s = self::open(stream_get_meta_data($file)['uri']);
                $s->unpacked = $file;

                return $s;
            };
        }
        uksort($all, strnatcasecmp(...));

        return $all;
    }

    private static function openZip(string $path): ZipArchive
    {
        $zip = new ZipArchive;
        if ($zip->open($path, ZipArchive::RDONLY) !== true) {
            throw new InvalidExamFile(['This zip is damaged. Upload it again.']);
        }

        return $zip;
    }

    /**
     * The folders with a quiz.json ("" is the top) and the zips. What is inside the folder of an exam belongs to
     * that exam. Macs add copies under __MACOSX.
     *
     * @return array{list<string>, list<string>}
     */
    private function inside(): array
    {
        $exams = $zips = [];
        for ($i = 0; $i < min($this->zip->numFiles, 5000); $i++) {
            $name = (string) $this->zip->getNameIndex($i);
            if (str_starts_with($name, '__MACOSX/') || str_starts_with(basename($name), '._')) {
                continue;
            }
            if (basename($name) === 'quiz.json') {
                $exams[] = substr($name, 0, -strlen('quiz.json'));
            } elseif (str_ends_with(strtolower($name), '.zip')) {
                $zips[] = $name;
            }
        }
        usort($exams, fn ($a, $b) => substr_count($a, '/') <=> substr_count($b, '/'));
        $top = [];
        foreach ($exams as $base) {
            if (array_filter($top, fn ($t) => str_starts_with($base, $t)) === []) {
                $top[] = $base;
            }
        }

        return [$top, array_values(array_filter($zips, fn ($z) => array_filter($top, fn ($t) => str_starts_with($z, $t)) === []))];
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
