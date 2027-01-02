<?php

use App\Http\Controllers\InviteLinkController;
use App\Http\Controllers\LegalController;
use Illuminate\Support\Facades\Route;

Route::get('/', [LegalController::class, 'home']);

// Public pages for Google Play: privacy policy, terms and account deletion.
Route::get('/privacy', [LegalController::class, 'privacy']);
Route::get('/terms', [LegalController::class, 'terms']);
Route::get('/delete-account', [LegalController::class, 'deleteAccount']);

// Invite friends, and links to one exam. Android asks for the last one before it opens our links in the app.
Route::get('/i/{code}', [InviteLinkController::class, 'invite'])->where('code', '[a-z0-9]{4,16}');
Route::get('/e/{subject}/{exam}/{code?}', [InviteLinkController::class, 'exam'])
    ->where(['subject' => '[0-9]{1,18}', 'exam' => '[0-9]{1,18}', 'code' => '[a-z0-9]{4,16}']);
Route::get('/invite-picture/{name}.png', [InviteLinkController::class, 'picture'])->where('name', 'link|study|exam-[0-9]{1,18}');
Route::get('/invite-upload/{file}', [InviteLinkController::class, 'upload'])->where('file', '[A-Za-z0-9_-]+\.(png|jpg|jpeg|webp)');
Route::get('/.well-known/assetlinks.json', [InviteLinkController::class, 'assetLinks']);
