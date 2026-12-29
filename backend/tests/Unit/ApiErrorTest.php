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

    /** A phone being told "Premium only" is normal. It must not fill the log and hide real errors. */
    public function test_normal_refusals_are_not_logged_but_a_missing_key_is(): void
    {
        $this->assertTrue((new ApiError('premium_required', 'Premium only.', 402))->report());
        $this->assertTrue((new ApiError('maintenance', 'Please try again soon.', 503))->report());
        $this->assertFalse((new ApiError('premium_unavailable', 'No signing key.', 503))->report());
    }
}
