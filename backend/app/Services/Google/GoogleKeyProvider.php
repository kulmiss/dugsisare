<?php

namespace App\Services\Google;

interface GoogleKeyProvider
{
    /** Google's public signing keys as a JWKS array: ['keys' => [...]]. */
    public function keys(): array;
}
