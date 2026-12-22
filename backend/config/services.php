<?php

return [

    /*
    |--------------------------------------------------------------------------
    | Third Party Services
    |--------------------------------------------------------------------------
    |
    | This file is for storing the credentials for third party services such
    | as Resend, Postmark, AWS, and more. This file provides the de facto
    | location for this type of information, allowing packages to have
    | a conventional file to locate the various service credentials.
    |
    */

    'postmark' => [
        'key' => env('POSTMARK_API_KEY'),
    ],

    'resend' => [
        'key' => env('RESEND_API_KEY'),
    ],

    'ses' => [
        'key' => env('AWS_ACCESS_KEY_ID'),
        'secret' => env('AWS_SECRET_ACCESS_KEY'),
        'region' => env('AWS_DEFAULT_REGION', 'us-east-1'),
    ],

    'slack' => [
        'notifications' => [
            'bot_user_oauth_token' => env('SLACK_BOT_USER_OAUTH_TOKEN'),
            'channel' => env('SLACK_BOT_USER_DEFAULT_CHANNEL'),
        ],
    ],

    // Google sign-in. Comma-separated OAuth client ids allowed as the token audience
    // (the "Web" client id used as serverClientId in the app). Public, not secret.
    'google' => [
        'client_ids' => array_values(array_filter(array_map('trim', explode(',', (string) env('GOOGLE_CLIENT_IDS', ''))))),
    ],

    // WaafiPay. Keys live ONLY in the server .env. Never in the app, never in git.
    // Push notifications. Path to the Firebase service-account JSON (keep it outside public_html).
    'firebase' => [
        'credentials' => env('FIREBASE_CREDENTIALS'),
    ],

    'waafipay' => [
        'url' => env('WAAFI_URL', 'https://api.waafipay.net/asm'), // sandbox: https://sandbox.waafipay.com/asm
        'merchant_uid' => env('WAAFI_MERCHANT_UID'),
        'api_user_id' => env('WAAFI_API_USER_ID'),
        'api_key' => env('WAAFI_API_KEY'),
        'webhook_secret' => env('WAAFI_WEBHOOK_SECRET'),
        'timeout' => (int) env('WAAFI_TIMEOUT', 90),
    ],

    // Ed25519 key that signs Premium status. Make one with: php artisan dugsi:premium-keys
    'premium' => [
        'signing_key' => env('PREMIUM_SIGNING_KEY'),
    ],

];
