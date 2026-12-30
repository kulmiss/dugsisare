<?php

namespace App\Console\Commands;

use Illuminate\Console\Command;

class PremiumKeys extends Command
{
    protected $signature = 'dugsi:premium-keys';

    protected $description = 'Show the public Premium key for the app build. On a new server: make the key pair first.';

    public function handle(): int
    {
        $current = (string) config('services.premium.signing_key');
        if ($current !== '') {
            // Never a new pair here: phones refuse Premium that another key has signed.
            $secret = base64_decode($current, true);
            if ($secret === false || strlen($secret) !== SODIUM_CRYPTO_SIGN_SECRETKEYBYTES) {
                $this->error('PREMIUM_SIGNING_KEY in the server .env is not a whole key. Put the right one back, or empty it and run this again for a new pair.');

                return self::FAILURE;
            }
            $this->line('This server already has a key. Give its public half to the app build (safe to share):');
            $this->line('--dart-define=PREMIUM_PUBLIC_KEY='.base64_encode(sodium_crypto_sign_publickey_from_secretkey($secret)));

            return self::SUCCESS;
        }

        $kp = sodium_crypto_sign_keypair();
        $this->line('Put this in the server .env (SECRET, never in git):');
        $this->line('PREMIUM_SIGNING_KEY='.base64_encode(sodium_crypto_sign_secretkey($kp)));
        $this->newLine();
        $this->line('Give this to the app build (public, safe to share):');
        $this->line('--dart-define=PREMIUM_PUBLIC_KEY='.base64_encode(sodium_crypto_sign_publickey($kp)));

        return self::SUCCESS;
    }
}
