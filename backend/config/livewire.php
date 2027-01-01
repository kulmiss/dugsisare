<?php

// Only what differs from Livewire's own defaults. Livewire replaces this whole array, not
// single keys, so every key must be listed.
return [
    'temporary_file_upload' => [
        'disk' => env('LIVEWIRE_TEMPORARY_FILE_UPLOAD_DISK'),
        // The default stops at 12 MB. The upload fields check the kind and the size themselves (PdfUpload 50 MB, exam zip 120 MB).
        'rules' => ['required', 'file', 'max:'.(120 * 1024)],
        'directory' => null,
        // The default allows 60 files a minute: too few for a bulk upload of small papers.
        'middleware' => 'throttle:600,1',
        'preview_mimes' => [],
        // Minutes. The default of 5 is too short for a 50 MB book on slow internet.
        'max_upload_time' => 30,
        'cleanup' => true,
    ],
];
