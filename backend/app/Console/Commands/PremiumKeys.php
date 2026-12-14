<?php

namespace App\Console\Commands;

use Illuminate\Console\Command;

class PremiumKeys extends Command
{
    protected $signature = 'dugsi:premium-keys';

    protected $description = 'Make the key pair that signs Premium status (secret for .env, public for the app).';

    public function handle(): int
    {
        $kp = sodium_crypto_sign_keypair();
        $this->line('Put this in the server .env (SECRET, never in git):');
        $this->line('PREMIUM_SIGNING_KEY='.base64_encode(sodium_crypto_sign_secretkey($kp)));
        $this->newLine();
        $this->line('Give this to the app build (public, safe to share):');
        $this->line('--dart-define=PREMIUM_PUBLIC_KEY='.base64_encode(sodium_crypto_sign_publickey($kp)));

        return self::SUCCESS;
    }
}
