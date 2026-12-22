<?php

namespace Tests\Feature\Admin;

use App\Models\User;
use Filament\Auth\Pages\Login;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Artisan;
use Livewire\Livewire;
use Tests\TestCase;

class AdminAccessTest extends TestCase
{
    use RefreshDatabase;

    public function test_guest_is_sent_to_the_login_page(): void
    {
        $this->get('/admin')->assertRedirect('/admin/login');
    }

    public function test_a_student_cannot_open_the_admin_panel(): void
    {
        $student = User::factory()->create(['is_admin' => false]);
        $this->actingAs($student)->get('/admin')->assertForbidden();
    }

    public function test_admin_without_authenticator_app_can_open_the_panel(): void
    {
        $admin = User::factory()->admin()->create(['app_authentication_secret' => null]);
        $this->actingAs($admin)->get('/admin')->assertOk();
    }

    public function test_panel_has_the_light_dark_switch_and_hides_the_sidebar_scrollbar(): void
    {
        $admin = User::factory()->admin()->create(['app_authentication_secret' => null]);
        $this->actingAs($admin)->get('/admin')->assertOk()
            ->assertSee('dugsi-theme-toggle', false)
            ->assertSee('css/admin-extra.css', false);
        $this->assertStringContainsString('scrollbar-width: none', file_get_contents(public_path('css/admin-extra.css')));
    }

    public function test_admin_can_turn_on_the_authenticator_app_from_the_profile(): void
    {
        $admin = User::factory()->admin()->create(['app_authentication_secret' => null]);
        $this->actingAs($admin)->get('/admin/profile')->assertOk()->assertSee('Authenticator app');
    }

    public function test_password_alone_signs_in_an_admin_without_the_authenticator_app(): void
    {
        $admin = User::factory()->admin()->create(['app_authentication_secret' => null, 'password' => 'a-long-password-1']);
        Livewire::test(Login::class)
            ->fillForm(['email' => $admin->email, 'password' => 'a-long-password-1'])
            ->call('authenticate');
        $this->assertAuthenticatedAs($admin);
    }

    public function test_admin_with_the_authenticator_app_still_needs_the_code(): void
    {
        $admin = User::factory()->admin()->create(['password' => 'a-long-password-1']);
        Livewire::test(Login::class)
            ->fillForm(['email' => $admin->email, 'password' => 'a-long-password-1'])
            ->call('authenticate');
        $this->assertGuest();
    }

    public function test_admin_with_authenticator_app_can_open_the_panel(): void
    {
        $admin = User::factory()->admin()->create();
        $this->actingAs($admin)->get('/admin')->assertOk();
    }

    public function test_banned_admin_flag_does_not_matter_only_is_admin_counts(): void
    {
        $admin = User::factory()->admin()->create(['banned_at' => now()]);
        $this->actingAs($admin)->get('/admin')->assertForbidden();
    }

    public function test_create_admin_command_makes_the_single_superadmin(): void
    {
        $code = Artisan::call('dugsi:create-admin', ['email' => 'owner@example.com', '--name' => 'Owner', '--password' => 'a-long-password-123']);
        $this->assertSame(0, $code);
        $admin = User::where('email', 'owner@example.com')->sole();
        $this->assertTrue($admin->is_admin);
        $this->assertTrue(password_verify('a-long-password-123', $admin->password));

        $code = Artisan::call('dugsi:create-admin', ['email' => 'second@example.com', '--name' => 'Two', '--password' => 'another-long-pass-1']);
        $this->assertSame(1, $code);
        $this->assertSame(1, User::where('is_admin', true)->count());
    }

    public function test_create_admin_command_rejects_short_passwords(): void
    {
        $code = Artisan::call('dugsi:create-admin', ['email' => 'owner@example.com', '--name' => 'Owner', '--password' => 'short']);
        $this->assertSame(1, $code);
        $this->assertSame(0, User::count());
    }

    public function test_create_admin_explains_when_a_student_already_uses_the_email(): void
    {
        // The owner often tries the app with their own Google account first.
        User::factory()->student()->create(['email' => 'owner@example.com']);

        $code = Artisan::call('dugsi:create-admin', ['email' => 'owner@example.com', '--password' => 'a-long-password-123']);

        $this->assertSame(1, $code);
        $this->assertStringContainsString('already used by a student', Artisan::output());
        $this->assertFalse(User::where('is_admin', true)->exists());
    }
}
