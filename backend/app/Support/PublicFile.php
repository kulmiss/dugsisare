<?php

namespace App\Support;

/** The address of a file in public/. It changes with the file, because browsers keep the old one for a week. */
class PublicFile
{
    public static function url(string $path): string
    {
        return asset($path).'?v='.(@filemtime(public_path($path)) ?: 0);
    }
}
