<?php

namespace App\Support;

/** A small, real PDF with text pages, each marked SAMPLE. Written by hand, so the server needs no PDF package. */
class DemoPdf
{
    private const WIDTH = 595;

    private const HEIGHT = 842;

    /** @var list<string> drawing commands of each page */
    private array $pages = [];

    private int $y = 0;

    public function __construct(private string $footer) {}

    public function page(): static
    {
        $this->pages[] = '';
        $this->y = self::HEIGHT - 70;
        // Large pale "SAMPLE" across the page, under the text.
        $this->draw('q 0.93 g BT /F2 120 Tf 0.707 0.707 -0.707 0.707 130 190 Tm (SAMPLE) Tj ET Q');
        $this->write(self::text($this->footer.'  -  Page '.count($this->pages)), 50, 36, 8, 'F1');

        return $this;
    }

    public function heading(string $text, int $size = 16): static
    {
        return $this->lines($text, $size, 'F2', 6);
    }

    public function paragraph(string $text, int $size = 11): static
    {
        return $this->lines($text, $size, 'F1', 8);
    }

    public function output(): string
    {
        $objects = [
            1 => '<< /Type /Catalog /Pages 2 0 R >>',
            3 => '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>',
            4 => '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>',
        ];
        $kids = [];
        foreach ($this->pages as $i => $content) {
            $n = 5 + $i * 2;
            $kids[] = "$n 0 R";
            $objects[$n] = '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 '.self::WIDTH.' '.self::HEIGHT.'] '
                .'/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> /Contents '.($n + 1).' 0 R >>';
            $objects[$n + 1] = '<< /Length '.strlen($content)." >>\nstream\n$content\nendstream";
        }
        $objects[2] = '<< /Type /Pages /Kids ['.implode(' ', $kids).'] /Count '.count($kids).' >>';
        ksort($objects);

        $pdf = "%PDF-1.4\n";
        $xref = "xref\n0 ".(count($objects) + 1)."\n0000000000 65535 f \n";
        foreach ($objects as $n => $body) {
            $xref .= sprintf("%010d 00000 n \n", strlen($pdf));
            $pdf .= "$n 0 obj\n$body\nendobj\n";
        }

        return $pdf.$xref.'trailer << /Size '.(count($objects) + 1).' /Root 1 0 R >>'."\nstartxref\n".strlen($pdf)."\n%%EOF\n";
    }

    private function lines(string $text, int $size, string $font, int $after): static
    {
        // Helvetica letters are about half as wide as they are tall.
        foreach (explode("\n", wordwrap(self::text($text), (int) ((self::WIDTH - 100) / ($size * 0.54)), "\n", true)) as $line) {
            if ($this->pages === [] || $this->y < 70) {
                $this->page();
            }
            $this->write($line, 50, $this->y, $size, $font);
            $this->y -= (int) ($size * 1.45);
        }
        $this->y -= $after;

        return $this;
    }

    private function write(string $line, int $x, int $y, int $size, string $font): void
    {
        $this->draw("BT /$font $size Tf $x $y Td (".addcslashes($line, '()\\').') Tj ET');
    }

    private function draw(string $command): void
    {
        $this->pages[array_key_last($this->pages)] .= $command."\n";
    }

    /** The built-in PDF fonts know only the Windows-1252 letters. */
    private static function text(string $text): string
    {
        return mb_convert_encoding(strtr($text, ['−' => '-', 'Ω' => 'ohm']), 'Windows-1252', 'UTF-8');
    }
}
