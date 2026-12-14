<?php

namespace App\Providers;

use App\Services\Google\GoogleKeyProvider;
use App\Services\Google\HttpGoogleKeyProvider;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        $this->app->bind(GoogleKeyProvider::class, HttpGoogleKeyProvider::class);
    }

    public function boot(): void
    {
        //
    }
}
