<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** Marks made-up rows from "dugsi:demo-data add", so "dugsi:demo-data remove" deletes those and nothing else. */
return new class extends Migration
{
    private const TABLES = ['exams', 'textbooks', 'quizzes', 'users', 'payments'];

    public function up(): void
    {
        foreach (self::TABLES as $table) {
            Schema::table($table, fn (Blueprint $t) => $t->boolean('is_demo')->default(false)->index());
        }
    }

    public function down(): void
    {
        foreach (self::TABLES as $table) {
            Schema::table($table, function (Blueprint $t) {
                $t->dropIndex(['is_demo']);
                $t->dropColumn('is_demo');
            });
        }
    }
};
