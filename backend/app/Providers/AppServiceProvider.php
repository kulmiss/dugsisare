<?php

namespace App\Providers;

use App\Services\Google\GoogleKeyProvider;
use App\Services\Google\HttpGoogleKeyProvider;
use App\Support\Access;
use App\Support\Features;
use App\Support\Settings;
use Filament\Support\Facades\FilamentTimezone;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        $this->app->bind(GoogleKeyProvider::class, HttpGoogleKeyProvider::class);
        // One copy per request, so the switches are read from the database once.
        $this->app->scoped(Features::class);
        $this->app->scoped(Access::class);
        $this->app->scoped(Settings::class);
    }

    public function boot(): void
    {
        // The admin panel shows times in Somalia time, like its date filters and the sales email.
        FilamentTimezone::set(config('dugsi.timezone'));
    }
}
