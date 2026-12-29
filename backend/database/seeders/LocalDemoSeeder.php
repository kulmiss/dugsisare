<?php

namespace Database\Seeders;

use App\Models\Grade;
use App\Models\User;
use App\Support\DemoData;
use App\Support\Settings;
use Illuminate\Database\Seeder;
use RuntimeException;

/**
 * Made-up data for trying the admin panel on your own computer (Docker).
 * Never runs in production (there, use "php artisan dugsi:demo-data add"). Runs once: it does nothing when an admin already exists.
 *
 * Admin: LOCAL_ADMIN_EMAIL / LOCAL_ADMIN_PASSWORD (defaults below). Signs in with the password;
 * the authenticator app (2FA) is optional and turned on from Profile.
 */
class LocalDemoSeeder extends Seeder
{
    public const ADMIN_EMAIL = 'admin@dugsisare.test';

    public const ADMIN_PASSWORD = 'dugsisare-local';

    public function run(): void
    {
        if (app()->isProduction()) {
            throw new RuntimeException('LocalDemoSeeder is for local use only.');
        }
        if (User::where('is_admin', true)->exists()) {
            $this->command?->info('Demo data already there. Skipped.');

            return;
        }

        $this->call([DatabaseSeeder::class, SampleQuizSeeder::class]);
        app(DemoData::class)->add();

        // Grades 8 and 12 have a national exam.
        Grade::where('name', 'Grade 12')->update(['exam_date' => now()->addMonths(5)->startOfMonth()->addDays(19)->toDateString()]);
        Grade::where('name', 'Grade 8')->update(['exam_date' => now()->addMonths(5)->startOfMonth()->addDays(5)->toDateString()]);
        app(Settings::class)->set([
            'announcement' => 'The exam timetable is out. Check the Exams tab.',
        ]);

        User::create([
            'name' => 'Admin',
            'email' => env('LOCAL_ADMIN_EMAIL', self::ADMIN_EMAIL),
            'password' => env('LOCAL_ADMIN_PASSWORD', self::ADMIN_PASSWORD),
            'is_admin' => true,
        ])->forceFill(['email_verified_at' => now()])->save();
    }
}
