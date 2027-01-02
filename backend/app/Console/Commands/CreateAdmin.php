<?php

namespace App\Console\Commands;

use App\Models\User;
use Illuminate\Console\Command;

/** Creates the one superadmin. Run once on the server: php artisan dugsi:create-admin you@example.com */
class CreateAdmin extends Command
{
    protected $signature = 'dugsi:create-admin {email} {--name=Owner} {--password=}';

    protected $description = 'Create the single superadmin for /admin (password; authenticator app optional in Profile).';

    public function handle(): int
    {
        if (User::where('is_admin', true)->exists()) {
            $this->error('An admin already exists. There is only one superadmin.');

            return self::FAILURE;
        }

        $email = strtolower(trim($this->argument('email')));
        if (! filter_var($email, FILTER_VALIDATE_EMAIL)) {
            $this->error('That email does not look right.');

            return self::FAILURE;
        }

        if (User::where('email', $email)->exists()) {
            $this->error('This email is already used by a student account in the app. Use another email for the admin.');
            $this->line('Or delete that student account first: in the app, Profile > Account > Delete account.');

            return self::FAILURE;
        }

        $password = $this->option('password') ?: $this->secret('Password (12+ characters)');
        if (strlen((string) $password) < 12) {
            $this->error('Use at least 12 characters.');

            return self::FAILURE;
        }

        User::create([
            'name' => $this->option('name'),
            'email' => $email,
            'password' => $password,
            'is_admin' => true,
        ])->forceFill(['email_verified_at' => now()])->save();

        $this->info('Admin created. Open /admin and sign in. To add 2FA: Profile > Authenticator app > Set up.');

        return self::SUCCESS;
    }
}
