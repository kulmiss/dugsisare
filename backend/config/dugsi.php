<?php

return [
    // Where the daily sales email goes (8 AM Somalia time, only when there were sales).
    'sales_email' => env('SALES_EMAIL'),

    // Database backups kept on the server disk.
    'backup_days' => 7,
];
