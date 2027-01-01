<?php

namespace App\Support;

/** How big a file PHP on this server takes. Above it the upload fails without a clear reason, so the forms say it first. */
class UploadLimit
{
    /** The smaller of what we allow and what the server allows, in KB. */
    public static function kb(int $max): int
    {
        if (PHP_SAPI === 'cli') {
            return $max; // no uploads there, and its settings are not those of the site
        }

        return self::smallest($max, (string) ini_get('upload_max_filesize'), (string) ini_get('post_max_size'));
    }

    /** "64M" and so on, as in php.ini. 0 means no limit. */
    public static function smallest(int $max, string ...$ini): int
    {
        $limits = array_filter(array_map(ini_parse_quantity(...), $ini), fn (int $b) => $b > 0);

        return min($max, ...array_map(fn (int $b) => intdiv($b, 1024), array_values($limits)), ...[$max]);
    }

    public static function mb(int $maxKb): string
    {
        return rtrim(rtrim(number_format(self::kb($maxKb) / 1024, 1, '.', ''), '0'), '.').' MB';
    }
}
