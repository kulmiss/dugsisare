<?php

namespace App\Exceptions;

use Exception;
use Illuminate\Http\JsonResponse;

/** An error the app understands: {"code": "...", "message": "..."}. */
class ApiError extends Exception
{
    public function __construct(public string $errorCode, string $message, public int $status = 400)
    {
        parent::__construct($message);
    }

    /** True means "handled": normal refusals stay out of the log. Real server faults are still logged. */
    public function report(): bool
    {
        return $this->status < 500 || $this->errorCode === 'maintenance';
    }

    public function render(): JsonResponse
    {
        return response()->json(['code' => $this->errorCode, 'message' => $this->getMessage()], $this->status);
    }
}
