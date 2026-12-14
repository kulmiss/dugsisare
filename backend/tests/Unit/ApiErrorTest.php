<?php

namespace Tests\Unit;

use App\Exceptions\ApiError;
use PHPUnit\Framework\TestCase;

class ApiErrorTest extends TestCase
{
    public function test_keeps_code_message_and_status(): void
    {
        $error = new ApiError('banned', 'This account is blocked.', 403);

        $this->assertSame('banned', $error->errorCode);
        $this->assertSame('This account is blocked.', $error->getMessage());
        $this->assertSame(403, $error->status);
    }

    public function test_status_defaults_to_400(): void
    {
        $this->assertSame(400, (new ApiError('bad', 'Bad request'))->status);
    }
}
