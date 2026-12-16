<?php

use App\Http\Controllers\Api\AccountController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\CatalogController;
use App\Http\Controllers\Api\FileController;
use App\Http\Controllers\Api\NotificationController;
use App\Http\Controllers\Api\PaymentController;
use App\Http\Controllers\Api\PremiumController;
use App\Http\Controllers\Api\ProgressController;
use App\Http\Controllers\Api\QuizController;
use App\Http\Controllers\Api\WaafiWebhookController;
use App\Http\Middleware\BlockDuringMaintenance;
use App\Http\Middleware\EnsureActiveUser;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    // Public: anyone can browse lists before signing in.
    Route::get('config', [CatalogController::class, 'config']);
    Route::get('catalog', [CatalogController::class, 'catalog']);
    Route::get('subjects/{subject}', [CatalogController::class, 'subject']);

    // WaafiPay calls this. Checked by HMAC signature, not by login.
    Route::post('webhooks/waafipay', WaafiWebhookController::class)->middleware('throttle:120,1');

    Route::post('auth/google', [AuthController::class, 'google'])->middleware('throttle:20,1');

    Route::middleware(['auth:sanctum', EnsureActiveUser::class])->group(function () {
        Route::get('me', [AuthController::class, 'me']);
        Route::post('auth/logout', [AuthController::class, 'logout']);
        Route::delete('account', [AccountController::class, 'destroy'])->middleware('throttle:6,1');

        Route::get('premium', [PremiumController::class, 'show']);
        Route::get('payments', [PaymentController::class, 'index']);
        Route::get('payments/{id}', [PaymentController::class, 'show'])->whereNumber('id');
        Route::post('payments', [PaymentController::class, 'store'])->middleware([BlockDuringMaintenance::class, 'throttle:6,1']);

        Route::get('progress', [ProgressController::class, 'show'])->middleware('throttle:60,1');
        Route::post('attempts', [ProgressController::class, 'storeAttempt'])->middleware('throttle:60,1');
        Route::get('study-plan', [ProgressController::class, 'plan'])->middleware('throttle:60,1');
        Route::put('study-plan', [ProgressController::class, 'updatePlan'])->middleware('throttle:30,1');
        Route::get('notifications', [NotificationController::class, 'show'])->middleware('throttle:60,1');
        Route::put('notifications', [NotificationController::class, 'update'])->middleware('throttle:30,1');
        Route::put('push-token', [NotificationController::class, 'pushToken'])->middleware('throttle:30,1');

        Route::middleware([BlockDuringMaintenance::class, 'throttle:120,1'])->group(function () {
            Route::get('files/{type}/{id}', [FileController::class, 'show'])->whereNumber('id');
            Route::get('quizzes/{id}', [QuizController::class, 'show'])->whereNumber('id');
        });
    });
});
