<?php

namespace App\Support;

use App\Models\Setting;
use App\Models\User;

/**
 * Who can open each section: everyone, or Premium students only. Set on the Features page.
 * "choose" means each exam or book has its own Free or Premium. The server checks it on every
 * request, and the lists carry the result, so app versions from before this follow it too.
 */
class Access
{
    public const FREE = 'free';

    public const PREMIUM = 'premium';

    public const CHOOSE = 'choose';

    /** section => what it is until the admin changes it. The first four can be set for each exam or book. */
    public const DEFAULTS = [
        'exams' => self::CHOOSE,
        'quizzes' => self::CHOOSE,
        'solutions' => self::CHOOSE,
        'textbooks' => self::CHOOSE,
        'topics' => self::PREMIUM,
        'mistakes' => self::PREMIUM,
        'saved_questions' => self::FREE,
        'mixed_exam' => self::PREMIUM,
        'offline_quizzes' => self::PREMIUM,
        'progress' => self::FREE,
        'study_plan' => self::PREMIUM,
    ];

    private const KEY = 'feature_access';

    private ?array $values = null;

    /** @return list<string> the choices for a section */
    public static function choices(string $section): array
    {
        return self::DEFAULTS[$section] === self::CHOOSE ? [self::FREE, self::PREMIUM, self::CHOOSE] : [self::FREE, self::PREMIUM];
    }

    /** @return array<string,string> */
    public function all(): array
    {
        if ($this->values === null) {
            $saved = json_decode((string) Setting::whereKey(self::KEY)->value('value'), true);
            $this->values = self::DEFAULTS;
            foreach (is_array($saved) ? $saved : [] as $k => $v) {
                if (isset(self::DEFAULTS[$k]) && in_array($v, self::choices($k), true)) {
                    $this->values[$k] = $v;
                }
            }
        }

        return $this->values;
    }

    /** @param array<string,mixed> $values unknown sections and choices are ignored */
    public function set(array $values): void
    {
        $next = $this->all();
        foreach ($values as $k => $v) {
            if (isset(self::DEFAULTS[$k]) && in_array($v, self::choices($k), true)) {
                $next[$k] = $v;
            }
        }
        Setting::updateOrCreate(['key' => self::KEY], ['value' => json_encode($next)]);
        $this->values = null;
    }

    /** $own: the Free or Premium of this one exam or book. It counts only while the section says "choose". */
    public function isPremium(string $section, bool $own = false): bool
    {
        return match ($this->all()[$section]) {
            self::FREE => false,
            self::PREMIUM => true,
            default => $own,
        };
    }

    public function allows(User $user, string $section, bool $own = false): bool
    {
        return ! $this->isPremium($section, $own) || $user->hasPremium();
    }
}
