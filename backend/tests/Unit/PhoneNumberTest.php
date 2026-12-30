<?php

namespace Tests\Unit;

use App\Services\Premium\PhoneNumber;
use PHPUnit\Framework\TestCase;

class PhoneNumberTest extends TestCase
{
    /** The same forms as in the app: app/test/features/premium/premium_screen_test.dart. */
    public function test_wallet_numbers_are_read_in_every_form_the_app_accepts(): void
    {
        foreach (['61 234 5678', '0612345678', '+252 61 234 5678', '252612345678', '00252 61 234 5678', '+252 061 234 5678', '00252 061 234 5678'] as $input) {
            $this->assertSame('252612345678', PhoneNumber::normalize($input), $input);
        }
        foreach (['12345', '51 234 5678', '6123456789', ''] as $input) {
            $this->assertNull(PhoneNumber::normalize($input), $input);
        }
    }
}
