<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->text('app_authentication_secret')->nullable();
            $table->text('app_authentication_recovery_codes')->nullable();
        });

        Schema::create('grades', function (Blueprint $table) {
            $table->id();
            $table->string('name'); // "Form 4"
            $table->unsignedSmallInteger('sort_order')->default(0);
            $table->boolean('is_active')->default(true);
            $table->timestamps();
        });

        Schema::create('subjects', function (Blueprint $table) {
            $table->id();
            $table->foreignId('grade_id')->constrained()->cascadeOnDelete();
            $table->string('name');
            $table->string('icon', 40)->default('book'); // app line-icon key
            $table->unsignedSmallInteger('sort_order')->default(0);
            $table->timestamps();
        });

        Schema::create('exams', function (Blueprint $table) {
            $table->id();
            $table->foreignId('subject_id')->constrained()->cascadeOnDelete();
            $table->unsignedSmallInteger('year');
            $table->unsignedTinyInteger('paper'); // 1 or 2
            $table->string('file_path');
            $table->unsignedBigInteger('file_size')->default(0);
            $table->char('file_sha256', 64)->nullable();
            $table->boolean('is_premium')->default(false);
            $table->unsignedInteger('download_count')->default(0);
            $table->timestamps();
            $table->unique(['subject_id', 'year', 'paper']);
        });

        Schema::create('textbooks', function (Blueprint $table) {
            $table->id();
            $table->foreignId('subject_id')->constrained()->cascadeOnDelete();
            $table->string('title');
            $table->string('source_url', 1024)->nullable();
            $table->string('file_path');
            $table->unsignedBigInteger('file_size')->default(0);
            $table->char('file_sha256', 64)->nullable();
            $table->boolean('is_premium')->default(false);
            $table->unsignedSmallInteger('sort_order')->default(0);
            $table->unsignedInteger('download_count')->default(0);
            $table->timestamps();
        });

        Schema::create('quizzes', function (Blueprint $table) {
            $table->id();
            $table->foreignId('subject_id')->constrained()->cascadeOnDelete();
            $table->string('title');
            $table->string('status', 20)->default('needs_review'); // needs_review | approved
            $table->unsignedSmallInteger('time_limit_minutes')->nullable();
            $table->boolean('is_premium')->default(false);
            $table->text('review_note')->nullable();
            $table->timestamps();
        });

        Schema::create('quiz_questions', function (Blueprint $table) {
            $table->id();
            $table->foreignId('quiz_id')->constrained()->cascadeOnDelete();
            $table->text('prompt');
            $table->json('options'); // ["option A", "option B", ...]
            $table->unsignedTinyInteger('correct_index');
            $table->text('explanation')->nullable();
            $table->string('source', 500)->nullable(); // where this fact comes from
            $table->unsignedSmallInteger('sort_order')->default(0);
            $table->timestamps();
        });

        Schema::create('settings', function (Blueprint $table) {
            $table->string('key')->primary();
            $table->text('value')->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        foreach (['settings', 'quiz_questions', 'quizzes', 'textbooks', 'exams', 'subjects', 'grades'] as $t) {
            Schema::dropIfExists($t);
        }
        Schema::table('users', fn (Blueprint $t) => $t->dropColumn(['app_authentication_secret', 'app_authentication_recovery_codes']));
    }
};
