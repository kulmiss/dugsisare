<?php

namespace App\Support;

use App\Models\Setting;

/**
 * Switches for every app feature, set by the admin on the Features page.
 * All are on by default. The app hides what is off; the server refuses it too.
 */
class Features
{
    /** key => [label, help] in the order the admin sees them. */
    public const ALL = [
        'exams' => ['Exam papers', 'Past national exam papers in every subject.'],
        'solutions' => ['Solved exams', 'The Solutions button under an exam paper. Hidden too when exam papers are off.'],
        'textbooks' => ['Textbooks', 'Student books and guides.'],
        'quizzes' => ['Quizzes', 'Practice and exam-mode quizzes.'],
        'downloads' => ['New downloads', 'Off: students cannot download new files. Files already on their phone still open.'],
        'premium_purchase' => ['Premium purchases', 'Off: students cannot buy Premium in the app. Current Premium keeps working.'],
        'progress' => ['Progress tab', 'Scores over time and weak topics.'],
        'study_plan' => ['Study plan', 'Premium daily goal and practise-first topics.'],
        'streaks' => ['Streaks and badges', 'Weekly streak, the badge on Home and the 4/8/12 week badges.'],
        'exam_countdown' => ['Exam countdown', 'Days to the national exam on Home and Progress.'],
        'notify_new_content' => ['Notification: new exams, solutions and textbooks', ''],
        'notify_new_quizzes' => ['Notification: new quizzes', ''],
        'notify_daily_reminder' => ['Notification: daily study reminder', ''],
        'notify_streak' => ['Notification: streak warning', 'Friday evening, for students about to lose their streak.'],
        'rating_prompt' => ['Ask for a rating', 'Asks once, after the third finished quiz.'],
        'share_app' => ['Share app', 'The "Share app" row in Profile.'],
    ];

    private const KEY = 'features';

    private ?array $values = null;

    /** @return array<string,bool> every feature, on unless the admin turned it off */
    public function all(): array
    {
        if ($this->values === null) {
            $saved = json_decode((string) Setting::whereKey(self::KEY)->value('value'), true);
            $saved = is_array($saved) ? $saved : [];
            $this->values = [];
            foreach (array_keys(self::ALL) as $k) {
                $this->values[$k] = array_key_exists($k, $saved) ? (bool) $saved[$k] : true;
            }
        }

        return $this->values;
    }

    public function on(string $feature): bool
    {
        return $this->all()[$feature] ?? true;
    }

    /** @param array<string,mixed> $values unknown keys are ignored */
    public function set(array $values): void
    {
        $next = $this->all();
        foreach ($values as $k => $v) {
            if (array_key_exists($k, self::ALL)) {
                $next[$k] = (bool) $v;
            }
        }
        Setting::updateOrCreate(['key' => self::KEY], ['value' => json_encode($next)]);
        $this->values = null;
    }

    public function fresh(): static
    {
        $this->values = null;

        return $this;
    }
}
