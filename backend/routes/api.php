<?php

use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\CatalogController;
use App\Http\Controllers\Api\FileController;
use App\Http\Controllers\Api\QuizController;
use App\Http\Middleware\BlockDuringMaintenance;
use App\Http\Middleware\EnsureActiveUser;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    // Public: anyone can browse lists before signing in.
    Route::get('config', [CatalogController::class, 'config']);
    Route::get('catalog', [CatalogController::class, 'catalog']);
    Route::get('subjects/{subject}', [CatalogController::class, 'subject']);

    Route::post('auth/google', [AuthController::class, 'google'])->middleware('throttle:20,1');

    Route::middleware(['auth:sanctum', EnsureActiveUser::class])->group(function () {
        Route::get('me', [AuthController::class, 'me']);
        Route::post('auth/logout', [AuthController::class, 'logout']);

        Route::middleware([BlockDuringMaintenance::class, 'throttle:120,1'])->group(function () {
            Route::get('files/{type}/{id}', [FileController::class, 'show'])->whereNumber('id');
            Route::get('quizzes/{id}', [QuizController::class, 'show'])->whereNumber('id');
        });
    });
});
