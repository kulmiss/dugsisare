<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** Progress, streaks, study plan and push notifications. */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('quiz_questions', function (Blueprint $table) {
            // Short topic name, like "Quadratic equations". Empty: the quiz title is used.
            $table->string('topic', 120)->nullable()->after('prompt');
        });

        Schema::table('quizzes', function (Blueprint $table) {
            // When the quiz first became visible. Used for the "new quiz" push.
            $table->timestamp('approved_at')->nullable();
        });

        Schema::table('users', function (Blueprint $table) {
            $table->unsignedSmallInteger('daily_goal')->nullable(); // questions a day, picked by the student
            $table->boolean('notify_new_content')->default(true);
            $table->boolean('notify_new_quizzes')->default(true);
            $table->boolean('notify_daily_reminder')->default(true);
            $table->boolean('notify_streak')->default(true);
            $table->string('reminder_time', 5)->default('19:00'); // HH:MM, Somalia time
            $table->date('reminded_on')->nullable();
            $table->date('streak_warned_on')->nullable();
        });

        Schema::table('devices', function (Blueprint $table) {
            $table->string('push_token', 4096)->nullable();
        });

        Schema::create('quiz_attempts', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->foreignId('quiz_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignId('subject_id')->nullable()->constrained()->nullOnDelete();
            $table->uuid('client_id'); // set by the phone, so a retry after a lost answer is not counted twice
            $table->string('quiz_title');
            $table->string('mode', 10); // practice | exam
            $table->unsignedSmallInteger('correct');
            $table->unsignedSmallInteger('total');
            $table->unsignedInteger('duration_seconds')->default(0);
            $table->timestamp('completed_at')->index();
            $table->timestamps();
            $table->unique(['user_id', 'client_id']);
            $table->index(['user_id', 'completed_at']);
        });

        Schema::create('quiz_attempt_answers', function (Blueprint $table) {
            $table->id();
            $table->foreignId('quiz_attempt_id')->constrained()->cascadeOnDelete();
            $table->foreignId('question_id')->nullable()->constrained('quiz_questions')->nullOnDelete();
            $table->string('topic', 120);
            $table->boolean('is_correct');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('quiz_attempt_answers');
        Schema::dropIfExists('quiz_attempts');
        Schema::table('devices', fn (Blueprint $t) => $t->dropColumn('push_token'));
        Schema::table('users', fn (Blueprint $t) => $t->dropColumn([
            'daily_goal', 'notify_new_content', 'notify_new_quizzes', 'notify_daily_reminder',
            'notify_streak', 'reminder_time', 'reminded_on', 'streak_warned_on',
        ]));
        Schema::table('quizzes', fn (Blueprint $t) => $t->dropColumn('approved_at'));
        Schema::table('quiz_questions', fn (Blueprint $t) => $t->dropColumn('topic'));
    }
};
