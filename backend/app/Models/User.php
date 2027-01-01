<?php

namespace App\Models;

use Database\Factories\UserFactory;
use Filament\Auth\MultiFactor\App\Contracts\HasAppAuthentication;
use Filament\Auth\MultiFactor\App\Contracts\HasAppAuthenticationRecovery;
use Filament\Models\Contracts\FilamentUser;
use Filament\Panel;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\Relation;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;
use SensitiveParameter;

#[Fillable(['name', 'email', 'password', 'google_id', 'avatar_url', 'is_admin', 'banned_at', 'last_seen_at', 'grade_id', 'region', 'app_authentication_secret', 'premium_until',
    'daily_goal', 'notify_new_content', 'notify_new_quizzes', 'notify_daily_reminder', 'notify_streak', 'reminder_time', 'reminded_on', 'streak_warned_on'])]
#[Hidden(['password', 'remember_token', 'app_authentication_secret', 'app_authentication_recovery_codes'])]
class User extends Authenticatable implements FilamentUser, HasAppAuthentication, HasAppAuthenticationRecovery
{
    /** @use HasFactory<UserFactory> */
    use HasApiTokens, HasFactory, Notifiable;

    /** Same defaults as the database, so a new student has them before reloading. */
    protected $attributes = [
        'notify_new_content' => true,
        'notify_new_quizzes' => true,
        'notify_daily_reminder' => true,
        'notify_streak' => true,
        'reminder_time' => '19:00',
    ];

    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'password' => 'hashed',
            'is_admin' => 'boolean',
            'is_demo' => 'boolean',
            'banned_at' => 'datetime',
            'last_seen_at' => 'datetime',
            'premium_until' => 'datetime',
            'daily_goal' => 'integer',
            'notify_new_content' => 'boolean',
            'notify_new_quizzes' => 'boolean',
            'notify_daily_reminder' => 'boolean',
            'notify_streak' => 'boolean',
            'reminded_on' => 'date',
            'streak_warned_on' => 'date',
            'badges_counted_at' => 'datetime',
            'app_authentication_secret' => 'encrypted',
            'app_authentication_recovery_codes' => 'encrypted:array',
        ];
    }

    /** The grade the student picked in the app. Null: not picked yet. */
    public function grade(): BelongsTo
    {
        return $this->belongsTo(Grade::class);
    }

    public function devices(): HasMany
    {
        return $this->hasMany(Device::class);
    }

    public function quizAttempts(): HasMany
    {
        return $this->hasMany(QuizAttempt::class);
    }

    public function payments(): HasMany
    {
        return $this->hasMany(Payment::class);
    }

    /**
     * Notifications to this student, to the student's grade, or to everyone since the student joined.
     * Types the student has turned off are left out: those phones do not get them.
     */
    public function sentNotifications(): HasMany
    {
        $off = array_keys(array_filter([
            'new_content' => ! $this->notify_new_content,
            'new_quizzes' => ! $this->notify_new_quizzes,
        ]));

        return Relation::noConstraints(fn () => $this->hasMany(SentNotification::class))->where(
            fn (Builder $q) => $q->where('user_id', $this->id)->orWhere(
                fn (Builder $all) => $all->whereNull('user_id')
                    ->where('sent_notifications.created_at', '>=', $this->created_at)
                    ->where(fn (Builder $g) => $g->whereNull('grade_id')->orWhere('grade_id', $this->grade_id))
                    ->whereNotIn('type', $off)));
    }

    /** Push tokens of this student's signed-in phones. */
    public function pushTokens(): array
    {
        return $this->devices()->whereNotNull('push_token')->pluck('push_token')->all();
    }

    /**
     * Marks a once-a-day message as done before it is sent. False when another run
     * already did, so two runs at the same time never send it twice.
     */
    public function claimToday(string $column, string $today): bool
    {
        return static::whereKey($this->id)
            ->where(fn ($q) => $q->whereNull($column)->orWhere($column, '<', $today))
            ->update([$column => $today]) === 1;
    }

    public function hasPremium(): bool
    {
        return $this->premium_until !== null && $this->premium_until->isFuture();
    }

    public function isBanned(): bool
    {
        return $this->banned_at !== null;
    }

    /** Signs this user out on every phone. */
    public function signOutEverywhere(): void
    {
        $this->tokens()->delete();
        $this->devices()->delete();
    }

    // ---- Admin panel ----

    public function canAccessPanel(Panel $panel): bool
    {
        return $this->is_admin && ! $this->isBanned() && $this->password !== null;
    }

    public function getAppAuthenticationSecret(): ?string
    {
        return $this->app_authentication_secret;
    }

    public function saveAppAuthenticationSecret(#[SensitiveParameter] ?string $secret): void
    {
        $this->app_authentication_secret = $secret;
        $this->save();
    }

    public function getAppAuthenticationHolderName(): string
    {
        return $this->email;
    }

    public function getAppAuthenticationRecoveryCodes(): ?array
    {
        return $this->app_authentication_recovery_codes;
    }

    public function saveAppAuthenticationRecoveryCodes(#[SensitiveParameter] ?array $codes): void
    {
        $this->app_authentication_recovery_codes = $codes;
        $this->save();
    }
}
