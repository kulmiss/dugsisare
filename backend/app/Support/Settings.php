<?php

namespace App\Support;

use App\Models\Setting;

/** App switches the admin can change without a new release. */
class Settings
{
    public const DEFAULTS = [
        'price_monthly' => '1.00',
        'price_yearly' => '8.00',
        'maintenance' => '0',
        'announcement' => null,
        'min_app_version' => '1.0.0',
        'support_whatsapp' => null,
        'support_email' => null,
        'exam_date' => null, // national exam day, Y-m-d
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
