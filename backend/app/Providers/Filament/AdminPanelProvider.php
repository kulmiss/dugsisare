<?php

namespace App\Providers\Filament;

use App\Filament\Pages\Dashboard;
use App\Filament\Support\InitialsAvatarProvider;
use App\Models\QuizQuestion;
use Filament\Auth\MultiFactor\App\AppAuthentication;
use Filament\FontProviders\LocalFontProvider;
use Filament\Http\Middleware\Authenticate;
use Filament\Http\Middleware\AuthenticateSession;
use Filament\Http\Middleware\DisableBladeIconComponents;
use Filament\Http\Middleware\DispatchServingFilamentEvent;
use Filament\Panel;
use Filament\PanelProvider;
use Filament\Support\Colors\Color;
use Filament\Support\Enums\Width;
use Filament\View\PanelsRenderHook;
use Illuminate\Cookie\Middleware\AddQueuedCookiesToResponse;
use Illuminate\Cookie\Middleware\EncryptCookies;
use Illuminate\Foundation\Http\Middleware\PreventRequestForgery;
use Illuminate\Routing\Middleware\SubstituteBindings;
use Illuminate\Session\Middleware\StartSession;
use Illuminate\Support\Facades\Route;
use Illuminate\Support\Facades\Storage;
use Illuminate\View\Middleware\ShareErrorsFromSession;

/**
 * The owner's admin panel at /admin. Password + authenticator app (2FA) required.
 * Own quiet deep-teal theme, no paid theme.
 */
class AdminPanelProvider extends PanelProvider
{
    public function panel(Panel $panel): Panel
    {
        return $panel
            ->default()
            ->id('admin')
            ->path('admin')
            ->login()
            ->profile(isSimple: false) // where an admin turns the authenticator app on or off
            ->brandName('Dugsi Sare')
            ->brandLogo(asset('images/wordmark-light.svg'))
            ->darkModeBrandLogo(asset('images/wordmark-dark.svg'))
            ->brandLogoHeight('1.6rem')
            ->favicon(asset('images/app-icon.svg'))
            ->colors([
                'primary' => Color::generateV3Palette('#0B5F59'), // 500 is the brand teal, buttons a shade darker
                'gray' => Color::Stone,
                'danger' => Color::hex('#B3412F'),
            ])
            ->font('Plus Jakarta Sans', url: asset('css/admin-font.css'), provider: LocalFontProvider::class)
            ->defaultAvatarProvider(InitialsAvatarProvider::class)
            ->maxContentWidth(Width::SevenExtraLarge)
            ->sidebarCollapsibleOnDesktop()
            // Optional: an admin who turns on the authenticator app in their profile is asked for the code at every sign-in.
            ->multiFactorAuthentication([
                AppAuthentication::make()->recoverable(),
            ], isRequired: false)
            ->navigationGroups(['Content', 'Students', 'App'])
            ->discoverResources(in: app_path('Filament/Resources'), for: 'App\Filament\Resources')
            ->discoverPages(in: app_path('Filament/Pages'), for: 'App\Filament\Pages')
            // Pictures of exam questions are on the private disk.
            ->authenticatedRoutes(fn () => Route::get('question-image/{question}', function (QuizQuestion $question) {
                $disk = Storage::disk('content');
                abort_unless($question->image_path && $disk->exists($question->image_path), 404);

                return response()->file($disk->path($question->image_path), ['Cache-Control' => 'private, max-age=86400']);
            })->name('question-image'))
            ->pages([Dashboard::class])
            ->discoverWidgets(in: app_path('Filament/Widgets'), for: 'App\Filament\Widgets')
            ->widgets([])
            ->renderHook(PanelsRenderHook::STYLES_AFTER, fn (): string => '<link rel="stylesheet" href="'.e(asset('css/admin-extra.css')).'">')
            // Formulas in exam questions.
            ->renderHook(PanelsRenderHook::HEAD_END, fn (): string => '<link rel="stylesheet" href="'.e(asset('vendor/katex/katex.min.css')).'">'
                .'<script src="'.e(asset('vendor/katex/katex.min.js')).'"></script><script src="'.e(asset('vendor/katex/auto-render.min.js')).'"></script>'
                .'<script src="'.e(asset('js/admin-math.js')).'"></script>')
            ->renderHook(PanelsRenderHook::USER_MENU_BEFORE, fn (): string => view('filament.theme-toggle')->render())
            ->middleware([
                DisableBladeIconComponents::class,
                EncryptCookies::class,
                AddQueuedCookiesToResponse::class,
                StartSession::class,
                ShareErrorsFromSession::class,
                PreventRequestForgery::class,
                AuthenticateSession::class,
                SubstituteBindings::class,
                DispatchServingFilamentEvent::class,
            ])
            ->authMiddleware([
                Authenticate::class,
            ]);
    }
}
