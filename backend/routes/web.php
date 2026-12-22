<?php

use App\Http\Controllers\LegalController;
use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return view('welcome');
});

// Public pages for Google Play: privacy policy, terms and account deletion.
Route::get('/privacy', [LegalController::class, 'privacy']);
Route::get('/terms', [LegalController::class, 'terms']);
Route::get('/delete-account', [LegalController::class, 'deleteAccount']);
