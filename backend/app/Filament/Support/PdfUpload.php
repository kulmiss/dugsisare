<?php

namespace App\Filament\Support;

use Filament\Forms\Components\FileUpload;

/** PDF picker used for exams and textbooks: private disk, PDF only, max 50 MB. */
class PdfUpload
{
    public const MAX_KB = 50 * 1024;

    public static function make(string $directory, string $name = 'file_path'): FileUpload
    {
        return FileUpload::make($name)
            ->label('PDF file')->validationAttribute('PDF file')
            ->disk('content')
            ->directory($directory)
            ->visibility('private')
            ->acceptedFileTypes(['application/pdf'])
            ->maxSize(self::MAX_KB)
            ->helperText('PDF only, up to 50 MB. Goes live as soon as you save.');
    }
}
