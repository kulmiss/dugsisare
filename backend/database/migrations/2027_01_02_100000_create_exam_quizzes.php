<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Every quiz is a real exam now: a quiz belongs to an exam, and its questions have the number they
 * have on the paper, a picture when they need one, and the answer worked out in steps.
 * Quizzes from before have no exam. They stay in the database, hidden, so no score is lost.
 */
return new class extends Migration
{
    public function up(): void
    {
        // An exam can come with its questions first and its PDF later.
        Schema::table('exams', fn (Blueprint $t) => $t->string('file_path')->nullable()->change());

        Schema::table('quizzes', function (Blueprint $table) {
            $table->foreignId('exam_id')->nullable()->unique()->constrained()->cascadeOnDelete();
        });

        Schema::table('quiz_questions', function (Blueprint $table) {
            $table->unsignedSmallInteger('number')->nullable(); // as printed on the exam paper
            $table->json('steps')->nullable(); // ["Take 3 from both sides.", "..."]
            $table->string('image_path')->nullable();
            $table->unsignedInteger('image_size')->default(0);
            $table->char('image_sha256', 64)->nullable();
            $table->unsignedSmallInteger('image_width')->nullable();
            $table->unsignedSmallInteger('image_height')->nullable();
            $table->unique(['quiz_id', 'number']);
        });

        // One row for each question and reason. How many students said so is counted, not listed.
        Schema::create('question_reports', function (Blueprint $table) {
            $table->id();
            $table->foreignId('question_id')->constrained('quiz_questions')->cascadeOnDelete();
            $table->string('reason', 20);
            $table->unsignedInteger('students')->default(0);
            $table->timestamp('reported_at')->nullable();
            $table->timestamp('fixed_at')->nullable()->index();
            $table->timestamps();
            $table->unique(['question_id', 'reason']);
        });
        Schema::create('question_report_user', function (Blueprint $table) {
            $table->foreignId('question_report_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->primary(['question_report_id', 'user_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('question_report_user');
        Schema::dropIfExists('question_reports');
        // MySQL needs an index that starts with quiz_id for its foreign key.
        Schema::table('quiz_questions', fn (Blueprint $t) => $t->index('quiz_id'));
        Schema::table('quiz_questions', fn (Blueprint $t) => $t->dropUnique(['quiz_id', 'number']));
        Schema::table('quiz_questions', fn (Blueprint $t) => $t->dropColumn([
            'number', 'steps', 'image_path', 'image_size', 'image_sha256', 'image_width', 'image_height',
        ]));
        Schema::table('quizzes', function (Blueprint $table) {
            $table->dropForeign(['exam_id']);
            $table->dropUnique(['exam_id']);
            $table->dropColumn('exam_id');
        });
    }
};
