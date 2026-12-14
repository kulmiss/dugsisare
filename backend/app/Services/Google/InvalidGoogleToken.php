<?php

namespace App\Services\Google;

use App\Exceptions\ApiError;

class InvalidGoogleToken extends ApiError
{
    public function __construct()
    {
        parent::__construct('invalid_google_token', 'Google sign-in could not be verified.', 401);
    }
}
