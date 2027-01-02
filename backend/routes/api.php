<?php

use App\Http\Controllers\Api\AccountController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\CatalogController;
use App\Http\Controllers\Api\FileController;
use App\Http\Controllers\Api\InviteController;
use App\Http\Controllers\Api\NotificationController;
use App\Http\Controllers\Api\PaymentController;
use App\Http\Controllers\Api\PremiumController;
use App\Http\Controllers\Api\ProgressController;
use App\Http\Controllers\Api\QuizController;
use App\Http\Controllers\Api\SavedQuestionController;
use App\Http\Controllers\Api\WaafiWebhookController;
use App\Http\Middleware\BlockDuringMaintenance;
use App\Http\Middleware\EnsureActiveUser;
use App\Http\Middleware\RequireFeature;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    // Public: anyone can browse lists before signing in.
    Route::get('config', [CatalogController::class, 'config']);
    Route::get('catalog', [CatalogController::class, 'catalog']);
    Route::get('subjects/{subject}', [CatalogController::class, 'subject']);

    // WaafiPay calls this. Checked by HMAC signature, not by login.
    Route::post('webhooks/waafipay', WaafiWebhookController::class)->middleware('throttle:120,1,webhook');

    // Counted per internet address, and a school or a mobile network puts many phones behind one.
    // Guessing is not a risk here (Google signs the token), so the limit only stops floods.
    Route::post('auth/google', [AuthController::class, 'google'])->middleware('throttle:300,1,auth');

    // Each throttle names its own bucket (third value). Without a name, every
    // limit shares one counter per user, so browsing would use up the payment limit.
    Route::middleware(['auth:sanctum', EnsureActiveUser::class])->group(function () {
        Route::get('me', [AuthController::class, 'me']);
        Route::put('me/grade', [AuthController::class, 'updateGrade'])->middleware('throttle:30,1,grade');
        Route::put('me/region', [AuthController::class, 'updateRegion'])->middleware('throttle:30,1,region');
        Route::post('auth/logout', [AuthController::class, 'logout']);
        Route::delete('account', [AccountController::class, 'destroy'])->middleware('throttle:6,1,account-delete');

        Route::get('premium', [PremiumController::class, 'show']);
        Route::get('payments', [PaymentController::class, 'index']);
        Route::get('payments/{id}', [PaymentController::class, 'show'])->where('id', '[0-9]{1,18}');
        Route::post('payments', [PaymentController::class, 'store'])->middleware([BlockDuringMaintenance::class, RequireFeature::class.':premium_purchase', 'throttle:6,1,pay']);

        Route::get('progress', [ProgressController::class, 'show'])->middleware([RequireFeature::class.':progress|streaks', 'throttle:60,1,progress']);
        Route::get('badges', [ProgressController::class, 'badges'])->middleware([RequireFeature::class.':streaks', 'throttle:60,1,badges']);
        Route::post('attempts', [ProgressController::class, 'storeAttempt'])->middleware([RequireFeature::class.':quizzes', 'throttle:60,1,attempts']);
        Route::get('study-plan', [ProgressController::class, 'plan'])->middleware([RequireFeature::class.':study_plan', 'throttle:60,1,plan']);
        Route::put('study-plan', [ProgressController::class, 'updatePlan'])->middleware([RequireFeature::class.':study_plan', 'throttle:30,1,plan-save']);
        Route::middleware(RequireFeature::class.':quizzes,saved_questions')->group(function () {
            Route::get('saved-questions', [SavedQuestionController::class, 'index'])->middleware('throttle:60,1,saved');
            Route::put('saved-questions', [SavedQuestionController::class, 'update'])->middleware('throttle:120,1,saved-save');
        });
        Route::get('invite', [InviteController::class, 'show'])->middleware('throttle:60,1,invite');
        Route::post('invite/claim', [InviteController::class, 'claim'])->middleware('throttle:20,1,invite-claim');
        Route::post('invite/answers', [InviteController::class, 'answers'])->middleware('throttle:60,1,invite-answers');
        Route::get('notifications/history', [NotificationController::class, 'history'])->middleware('throttle:60,1,notify-history');
        Route::get('notifications', [NotificationController::class, 'show'])->middleware('throttle:60,1,notify');
        Route::put('notifications', [NotificationController::class, 'update'])->middleware('throttle:30,1,notify-save');
        Route::put('push-token', [NotificationController::class, 'pushToken'])->middleware('throttle:30,1,push-token');

        Route::middleware([BlockDuringMaintenance::class, 'throttle:120,1,content'])->group(function () {
            Route::get('files/{type}/{id}', [FileController::class, 'show'])->where('id', '[0-9]{1,18}')->middleware(RequireFeature::class.':downloads');
            Route::middleware(RequireFeature::class.':quizzes')->group(function () {
                Route::get('quizzes/{id}', [QuizController::class, 'show'])->where('id', '[0-9]{1,18}');
                Route::get('quizzes/{id}/trial', [QuizController::class, 'trial'])->where('id', '[0-9]{1,18}');
                Route::get('subjects/{subject}/mistakes', [QuizController::class, 'mistakes']);
                Route::get('subjects/{subject}/offline', [QuizController::class, 'offline']);
            });
        });
        // Its own limit: one exam can have a dozen pictures, and a whole subject many more.
        Route::get('quizzes/{id}/questions/{question}/image', [QuizController::class, 'image'])
            ->where(['id' => '[0-9]{1,18}', 'question' => '[0-9]{1,18}'])
            ->middleware([BlockDuringMaintenance::class, RequireFeature::class.':quizzes', 'throttle:600,1,quiz-images']);
        Route::post('questions/{question}/reports', [QuizController::class, 'report'])->where('question', '[0-9]{1,18}')->middleware('throttle:30,1,reports');
    });
});
