<?php

namespace Tests\Feature\Account;

use App\Models\Payment;
use App\Models\User;
use App\Services\Premium\PremiumService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Route;
use Tests\TestCase;

class AccountDeletionTest extends TestCase
{
    use RefreshDatabase;

    public function test_student_can_delete_their_account(): void
    {
        $user = User::factory()->student()->create();
        $token = $user->createToken('phone')->plainTextToken;
        $user->devices()->create(['device_uuid' => 'd-1', 'model' => 'Phone', 'last_seen_at' => now()]);

        $this->withToken($token)->deleteJson('/api/v1/account')->assertNoContent();

        $this->assertModelMissing($user);
        $this->assertDatabaseCount('personal_access_tokens', 0);
        $this->assertDatabaseCount('devices', 0);
    }

    public function test_payment_records_are_kept_without_the_person(): void
    {
        $user = User::factory()->student()->create();
        $payment = Payment::factory()->for($user)->create(['phone' => '252612345678', 'status' => Payment::APPROVED]);

        $this->withToken($user->createToken('phone')->plainTextToken)->deleteJson('/api/v1/account')->assertNoContent();

        $payment->refresh();
        $this->assertNull($payment->user_id);
        $this->assertSame('2526•••5678', $payment->phone);
        $this->assertSame(Payment::APPROVED, $payment->status);
    }

    public function test_a_late_approval_after_deletion_does_not_crash(): void
    {
        $user = User::factory()->student()->create();
        $payment = Payment::factory()->for($user)->create(['status' => Payment::PENDING, 'plan' => 'monthly']);
        $this->withToken($user->createToken('phone')->plainTextToken)->deleteJson('/api/v1/account')->assertNoContent();

        $done = app(PremiumService::class)->approve($payment->refresh(), 'T-1');

        $this->assertSame(Payment::APPROVED, $done->status);
        $this->assertStringContainsString('deleted', $done->note);
    }

    public function test_needs_sign_in(): void
    {
        $this->deleteJson('/api/v1/account')->assertUnauthorized();
    }

    public function test_the_admin_account_cannot_be_deleted_here(): void
    {
        $admin = User::factory()->admin()->create();

        $this->withToken($admin->createToken('x')->plainTextToken)->deleteJson('/api/v1/account')->assertForbidden();
        $this->assertModelExists($admin);
    }

    public function test_web_page_explains_how_to_delete(): void
    {
        $this->get('/delete-account')->assertOk()->assertSee('Delete your Dugsi Sare account')->assertSee('Profile');
    }

    public function test_privacy_and_terms_pages_load(): void
    {
        $this->get('/privacy')->assertOk()->assertSee('Privacy policy');
        $this->get('/terms')->assertOk()->assertSee('Terms of use');
    }

    public function test_the_front_page_is_about_the_app_not_about_laravel(): void
    {
        $this->get('/')->assertOk()->assertSee('Dugsi Sare')->assertSee(url('/privacy'))->assertDontSee('Laravel');
    }

    public function test_pages_and_admin_show_the_app_icon(): void
    {
        $this->get('/privacy')->assertSee('images/app-icon.svg');
        $this->get('/admin/login')->assertOk()->assertSee('images/app-icon.svg');
        $this->assertFileExists(public_path('images/app-icon.svg'));
    }

    public function test_privacy_page_says_what_is_really_collected(): void
    {
        $this->get('/privacy')
            ->assertSee('Google Analytics')
            ->assertSee('advertising ID is turned off')
            ->assertSee('Your quizzes:')
            // Finished quizzes are saved on the server, see ProgressController::storeAttempt().
            ->assertDontSee('Your quiz answers, scores');
    }

    public function test_public_pages_also_load_with_cached_routes(): void
    {
        // The live server runs "php artisan route:cache" (docs/deploy-cpanel.md). Same steps here.
        $routes = Route::getRoutes();
        foreach ($routes as $route) {
            $route->prepareForSerialization();
        }
        Route::setCompiledRoutes($routes->compile());
        foreach (['/', '/privacy', '/terms', '/delete-account'] as $page) {
            $this->get($page)->assertOk();
        }
    }
}
