<?php

namespace App\Services\Premium;

class PurchaseResult
{
    public const APPROVED = 'approved';

    public const FAILED = 'failed';

    public const UNKNOWN = 'unknown'; // no answer: wait for the webhook

    public function __construct(
        public string $outcome,
        public ?string $transactionId = null,
        public ?string $code = null,
        public ?string $message = null,
    ) {}
}
