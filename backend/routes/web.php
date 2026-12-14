<?php

use App\Support\Settings;
use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return view('welcome');
});

// Public pages for Google Play: privacy policy, terms and account deletion.
$legal = fn (string $view) => fn (Settings $s) => view("legal.$view", [
    'updated' => '14 December 2026',
    'email' => $s->get('support_email'),
    'whatsapp' => $s->get('support_whatsapp'),
]);
Route::get('/privacy', $legal('privacy'));
Route::get('/terms', $legal('terms'));
Route::get('/delete-account', $legal('delete-account'));
