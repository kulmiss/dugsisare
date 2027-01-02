<?php

namespace App\Providers\Filament;

use App\Filament\Pages\Dashboard;
use App\Filament\Support\InitialsAvatarProvider;
use App\Http\Controllers\QuestionImageController;
use App\Support\PublicFile;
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
            ->brandLogo(PublicFile::url('images/wordmark-light.svg'))
            ->darkModeBrandLogo(PublicFile::url('images/wordmark-dark.svg'))
            ->brandLogoHeight('1.6rem')
            ->favicon(PublicFile::url('images/app-icon.svg'))
            ->colors([
                'primary' => Color::generateV3Palette('#0B5F59'), // 500 is the brand teal, buttons a shade darker
                'gray' => Color::Stone,
                'danger' => Color::hex('#B3412F'),
            ])
            ->font('Plus Jakarta Sans', url: PublicFile::url('css/admin-font.css'), provider: LocalFontProvider::class)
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
            ->authenticatedRoutes(fn () => Route::get('question-image/{question}', QuestionImageController::class)->name('question-image'))
            ->pages([Dashboard::class])
            ->discoverWidgets(in: app_path('Filament/Widgets'), for: 'App\Filament\Widgets')
            ->widgets([])
            // When the server stops on an error that no page could catch, such as too little memory.
            ->registerErrorNotification('The server had an error', 'It stopped before it finished. Try again. If it happens again, open App > Update and install the newest version.', 500)
            ->renderHook(PanelsRenderHook::STYLES_AFTER, fn (): string => '<link rel="stylesheet" href="'.e(PublicFile::url('css/admin-extra.css')).'">')
            // Formulas in exam questions.
            ->renderHook(PanelsRenderHook::HEAD_END, fn (): string => '<link rel="stylesheet" href="'.e(PublicFile::url('vendor/katex/katex.min.css')).'">'
                .'<script src="'.e(PublicFile::url('vendor/katex/katex.min.js')).'"></script><script src="'.e(PublicFile::url('vendor/katex/auto-render.min.js')).'"></script>'
                .'<script src="'.e(PublicFile::url('js/admin-math.js')).'"></script>')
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
