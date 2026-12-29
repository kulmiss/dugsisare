<?php

namespace App\Http\Controllers;

use App\Support\Settings;
use Illuminate\Contracts\View\View;

/**
 * The front page, and the public pages for Google Play: privacy policy, terms and account deletion.
 * A controller, not closures in routes/web.php: those break once routes are cached.
 */
class LegalController extends Controller
{
    public function __construct(private Settings $settings) {}

    public function home(): View
    {
        return $this->page('home');
    }

    public function privacy(): View
    {
        return $this->page('privacy');
    }

    public function terms(): View
    {
        return $this->page('terms');
    }

    public function deleteAccount(): View
    {
        return $this->page('delete-account');
    }

    private function page(string $view): View
    {
        return view("legal.$view", [
            'updated' => $view === 'privacy' ? '29 December 2026' : '14 December 2026',
            'email' => $this->settings->get('support_email'),
            'whatsapp' => $this->settings->get('support_whatsapp'),
        ]);
    }
}
