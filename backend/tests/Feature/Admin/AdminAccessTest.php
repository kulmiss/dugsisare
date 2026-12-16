<?php

namespace Tests\Feature\Admin;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Artisan;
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

    public function test_admin_without_authenticator_app_must_set_it_up_first(): void
    {
        $admin = User::factory()->admin()->create(['app_authentication_secret' => null]);
        $res = $this->actingAs($admin)->get('/admin');
        $res->assertRedirect();
        $this->assertStringContainsString('multi-factor-authentication', $res->headers->get('Location'));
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
}
