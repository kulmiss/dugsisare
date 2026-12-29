<?php

namespace Tests\Feature;

use App\Models\Exam;
use App\Models\User;
use App\Support\DemoData;
use Database\Seeders\LocalDemoSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use RuntimeException;
use Tests\TestCase;

class LocalDemoSeederTest extends TestCase
{
    use RefreshDatabase;

    public function test_it_fills_demo_data_once_with_an_admin_without_the_authenticator_app(): void
    {
        Storage::fake('content');

        $this->seed(LocalDemoSeeder::class);
        $this->seed(LocalDemoSeeder::class); // second start of Docker changes nothing

        $admin = User::where('is_admin', true)->sole();
        $this->assertSame(LocalDemoSeeder::ADMIN_EMAIL, $admin->email);
        $this->assertTrue(Hash::check(LocalDemoSeeder::ADMIN_PASSWORD, $admin->password));
        $this->assertNull($admin->app_authentication_secret);
        $this->assertSame(DemoData::STUDENTS, User::where('is_admin', false)->count());
        $this->assertGreaterThan(0, Exam::count());
        Storage::disk('content')->assertExists(Exam::first()->file_path);
    }

    public function test_it_refuses_to_run_in_production(): void
    {
        $this->app['env'] = 'production';

        $this->expectException(RuntimeException::class);
        $this->app->make(LocalDemoSeeder::class)->run();
    }
}
