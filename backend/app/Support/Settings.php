<?php

namespace App\Support;

use App\Models\Setting;

/** App switches the admin can change without a new release. */
class Settings
{
    public const DEFAULTS = [
        'price_monthly' => '1.00',
        'price_season' => '2.50',
        'price_yearly' => '8.00',
        'free_questions' => '10', // to try in each Premium exam quiz; 0 = none
        'maintenance' => '0',
        'announcement' => null,
        'min_app_version' => '1.0.0',
        'support_whatsapp' => null,
        'support_email' => null,
        'push_content_since' => null, // last check for new content to announce
    ];

    private ?array $values = null;

    public function fresh(): static
    {
        $this->values = null;

        return $this;
    }

    public function all(): array
    {
        return $this->values ??= array_merge(self::DEFAULTS, Setting::pluck('value', 'key')->all());
    }

    public function get(string $key): ?string
    {
        return $this->all()[$key] ?? null;
    }

    public function set(array $values): void
    {
        foreach ($values as $key => $value) {
            if (array_key_exists($key, self::DEFAULTS)) {
                Setting::updateOrCreate(['key' => $key], ['value' => $value === null || $value === '' ? null : (string) $value]);
            }
        }
        $this->values = null;
    }

    public function priceMonthly(): string
    {
        return number_format((float) $this->get('price_monthly'), 2, '.', '');
    }

    /** The exam season plan: 3 months. */
    public function priceSeason(): string
    {
        return number_format((float) $this->get('price_season'), 2, '.', '');
    }

    /** How many questions of a Premium exam quiz a student can try before buying. */
    public function freeQuestions(): int
    {
        return max(0, (int) $this->get('free_questions'));
    }

    public function priceYearly(): string
    {
        return number_format((float) $this->get('price_yearly'), 2, '.', '');
    }

    public function maintenance(): bool
    {
        return (bool) $this->get('maintenance');
    }

    public function announcement(): ?string
    {
        return $this->get('announcement');
    }

    public function minAppVersion(): string
    {
        return $this->get('min_app_version') ?? '1.0.0';
    }
}
