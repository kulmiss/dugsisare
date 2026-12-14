<?php

use App\Http\Controllers\Api\AuthController;
use App\Http\Middleware\EnsureActiveUser;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    Route::post('auth/google', [AuthController::class, 'google'])->middleware('throttle:20,1');

    Route::middleware(['auth:sanctum', EnsureActiveUser::class])->group(function () {
        Route::get('me', [AuthController::class, 'me']);
        Route::post('auth/logout', [AuthController::class, 'logout']);
    });
});
