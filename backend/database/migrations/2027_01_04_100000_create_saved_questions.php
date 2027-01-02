<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** Questions a student saved with the bookmark, to study later. A corrected question stays saved; a removed one goes with its question. */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('saved_questions', function (Blueprint $t) {
            $t->id(); // also the order: the newest has the highest
            $t->foreignId('user_id')->constrained()->cascadeOnDelete();
            $t->foreignId('question_id')->constrained('quiz_questions')->cascadeOnDelete();
            $t->timestamp('created_at')->nullable();
            $t->unique(['user_id', 'question_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('saved_questions');
    }
};
