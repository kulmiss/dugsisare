<?php

namespace App\Providers;

use App\Services\Google\GoogleKeyProvider;
use App\Services\Google\HttpGoogleKeyProvider;
use App\Support\Features;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        $this->app->bind(GoogleKeyProvider::class, HttpGoogleKeyProvider::class);
        // One copy per request, so the switches are read from the database once.
        $this->app->scoped(Features::class);
    }

    public function boot(): void
    {
        //
    }
}
