<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** The badges each student has earned. A row is never removed: a badge stays, also after the streak breaks or Premium ends. */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('user_badges', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->constrained()->cascadeOnDelete();
            $t->string('badge', 40); // a key of App\Services\Progress\Badges
            // The quiz that earned it, for "New badge" on its result. Null: earned before, or by time.
            $t->foreignId('quiz_attempt_id')->nullable()->constrained()->nullOnDelete();
            $t->timestamp('earned_at');
            $t->unique(['user_id', 'badge']);
        });

        // Null until the quizzes from before the badges are counted.
        Schema::table('users', fn (Blueprint $t) => $t->timestamp('badges_counted_at')->nullable());

        // Questions with an answer. Null on quizzes from before this: then all of them count.
        Schema::table('quiz_attempts', fn (Blueprint $t) => $t->unsignedSmallInteger('answered')->nullable()->after('total'));
    }

    public function down(): void
    {
        Schema::table('quiz_attempts', fn (Blueprint $t) => $t->dropColumn('answered'));
        Schema::table('users', fn (Blueprint $t) => $t->dropColumn('badges_counted_at'));
        Schema::dropIfExists('user_badges');
    }
};
