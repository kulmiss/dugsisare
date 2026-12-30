<?php

namespace Tests\Feature\Premium;

use Illuminate\Support\Facades\Artisan;
use Tests\TestCase;

class PremiumKeysTest extends TestCase
{
    /** Asked again later, for a new app build: another key would make every phone refuse Premium. */
    public function test_a_server_with_a_key_shows_the_public_half_of_that_key(): void
    {
        $pair = sodium_crypto_sign_keypair();
        $secret = base64_encode(sodium_crypto_sign_secretkey($pair));
        config(['services.premium.signing_key' => $secret]);

        $this->assertSame(0, Artisan::call('dugsi:premium-keys'));

        $out = Artisan::output();
        $this->assertStringContainsString('PREMIUM_PUBLIC_KEY='.base64_encode(sodium_crypto_sign_publickey($pair)), $out);
        $this->assertStringNotContainsString('PREMIUM_SIGNING_KEY=', $out);
    }

    public function test_a_new_server_gets_a_new_pair_that_fits_together(): void
    {
        config(['services.premium.signing_key' => null]);

        $this->assertSame(0, Artisan::call('dugsi:premium-keys'));

        $out = Artisan::output();
        $this->assertSame(1, preg_match('/PREMIUM_SIGNING_KEY=(\S+)/', $out, $secret));
        $this->assertSame(1, preg_match('/PREMIUM_PUBLIC_KEY=(\S+)/', $out, $public));
        $this->assertSame(base64_decode($public[1]), sodium_crypto_sign_publickey_from_secretkey(base64_decode($secret[1])));
    }

    public function test_a_damaged_key_is_named_and_not_replaced(): void
    {
        config(['services.premium.signing_key' => 'abc']);

        $this->assertSame(1, Artisan::call('dugsi:premium-keys'));
        $this->assertStringNotContainsString('PREMIUM_PUBLIC_KEY=', Artisan::output());
    }
}
