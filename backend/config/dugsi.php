<?php

return [
    // Somalia time. Streak weeks (Saturday to Friday), daily reminders and the exam countdown use it.
    'timezone' => 'Africa/Mogadishu',

    // Where the daily sales email goes (8 AM Somalia time, only when there were sales).
    'sales_email' => env('SALES_EMAIL'),

    // Where "php artisan dugsi:seed-exams" looks for exam zips. Empty: /exams in the repository.
    'exams_folder' => env('EXAMS_FOLDER') ?: dirname(base_path()).'/exams',

    // Database backups kept on the server disk.
    'backup_days' => 7,

    // Shows a "Draft" note on the privacy, terms and delete-account pages.
    // Set LEGAL_PAGES_DRAFT=false after you have checked the text.
    'legal_draft' => (bool) env('LEGAL_PAGES_DRAFT', true),
];
