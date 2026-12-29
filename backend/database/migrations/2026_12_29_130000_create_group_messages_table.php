<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** Admin notifications to a group of students. Cron sends them, see App\Console\Commands\SendGroupMessages. */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('group_messages', function (Blueprint $t) {
            $t->id();
            $t->string('title', 60);
            $t->string('body', 200);
            $t->json('grade_ids')->nullable();
            $t->json('regions')->nullable();
            $t->boolean('premium')->nullable();
            $t->text('audience');
            $t->unsignedInteger('total');
            $t->unsignedInteger('reached')->default(0);
            $t->unsignedBigInteger('last_user_id')->default(0);
            $t->timestamp('finished_at')->nullable()->index();
            $t->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('group_messages');
    }
};
