<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** Every notification that was sent, for the student's page in the admin and the list in the app. */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('sent_notifications', function (Blueprint $t) {
            $t->id();
            // One student, or one grade, or (both null) every student.
            $t->foreignId('user_id')->nullable()->constrained()->cascadeOnDelete();
            $t->foreignId('grade_id')->nullable()->constrained()->cascadeOnDelete();
            $t->string('type', 40);
            $t->string('title');
            $t->text('body');
            $t->json('data');
            $t->timestamp('created_at')->index();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('sent_notifications');
    }
};
