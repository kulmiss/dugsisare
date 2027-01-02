<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** Invite friends: a link for each student, who came with it, and which phones were counted. */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('invite_links', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->unique()->constrained()->cascadeOnDelete();
            $t->string('code', 16)->unique();
            $t->unsignedInteger('opens')->default(0);
            $t->timestamps();
        });
        Schema::create('invites', function (Blueprint $t) {
            $t->id();
            // Kept when a student deletes the account, so the same friend cannot be invited again.
            $t->foreignId('inviter_id')->nullable()->constrained('users')->nullOnDelete();
            $t->foreignId('friend_id')->nullable()->unique()->constrained('users')->nullOnDelete();
            $t->string('friend_hash', 64)->unique();
            $t->string('source', 10);
            $t->string('status', 20)->index();
            $t->unsignedSmallInteger('answered')->default(0);
            $t->unsignedSmallInteger('inviter_days')->default(0);
            $t->unsignedSmallInteger('friend_days')->default(0);
            $t->timestamp('rewarded_at')->nullable();
            $t->timestamps();
        });
        Schema::create('invite_phones', function (Blueprint $t) {
            $t->id();
            $t->string('phone_hash', 64)->unique();
            $t->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $t->timestamp('created_at')->nullable();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('invite_phones');
        Schema::dropIfExists('invites');
        Schema::dropIfExists('invite_links');
    }
};
