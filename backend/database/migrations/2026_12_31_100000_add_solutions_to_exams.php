<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /** A second PDF per exam, with the answers worked out. */
    public function up(): void
    {
        Schema::table('exams', function (Blueprint $table) {
            $table->string('solution_path')->nullable();
            $table->unsignedBigInteger('solution_size')->default(0);
            $table->char('solution_sha256', 64)->nullable();
            $table->boolean('solution_is_premium')->default(true);
            $table->unsignedInteger('solution_download_count')->default(0);
            $table->timestamp('solution_added_at')->nullable()->index();
        });
    }

    public function down(): void
    {
        Schema::table('exams', function (Blueprint $table) {
            $table->dropIndex(['solution_added_at']);
        });
        Schema::table('exams', function (Blueprint $table) {
            $table->dropColumn(['solution_path', 'solution_size', 'solution_sha256', 'solution_is_premium', 'solution_download_count', 'solution_added_at']);
        });
    }
};
