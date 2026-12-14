<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('payments', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('reference_id', 40)->unique(); // ours, sent to WaafiPay
            $table->string('plan', 10); // monthly | yearly | manual
            $table->decimal('amount', 8, 2);
            $table->char('currency', 3)->default('USD');
            $table->string('phone', 20)->nullable(); // 252XXXXXXXXX
            $table->string('status', 10)->index(); // pending | approved | failed | expired | manual
            $table->string('transaction_id', 64)->nullable();
            $table->string('response_code', 20)->nullable();
            $table->string('response_msg', 255)->nullable();
            $table->timestamp('period_start')->nullable();
            $table->timestamp('period_end')->nullable();
            $table->timestamp('paid_at')->nullable()->index();
            $table->string('note', 255)->nullable();
            $table->timestamps();
        });

        Schema::create('webhook_events', function (Blueprint $table) {
            $table->string('event_id', 100)->primary();
            $table->timestamp('created_at')->nullable();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('webhook_events');
        Schema::dropIfExists('payments');
    }
};
