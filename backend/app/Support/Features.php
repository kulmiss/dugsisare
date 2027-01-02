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
        'exams' => ['Exam papers', 'The original exam PDFs.'],
        'solutions' => ['Solutions', 'Every question of an exam solved, as a PDF.'],
        'textbooks' => ['Textbooks', 'Student books and guides.'],
        'quizzes' => ['Exam quizzes', 'Practice and Exam mode, made from the exam questions. Off: also hides Practise by topic, My mistakes, Saved questions and the mixed exam.'],
        'topics' => ['Practise by topic', 'Exam questions from every year, grouped by topic.'],
        'mistakes' => ['My mistakes', 'The questions a student got wrong, to try again.'],
        'saved_questions' => ['Saved questions', 'A bookmark on every question, and a list of the saved ones to study later.'],
        'mixed_exam' => ['Mixed exam', 'A timed exam with random questions from several years. Shows for a subject once it has the quizzes of 2 years.'],
        'offline_quizzes' => ['Quizzes without internet', 'Download all quizzes of a subject to the phone.'],
        'downloads' => ['New downloads', 'Off: students cannot download new files. Files already on their phone still open.'],
        'premium_purchase' => ['Premium purchases', 'Off: students cannot buy Premium in the app. Current Premium keeps working.'],
        'season_plan' => ['Exam season plan', '3 months of Premium, beside monthly and yearly. Its price is in App settings.'],
        'progress' => ['Progress tab', 'Scores over time and weak topics.'],
        'study_plan' => ['Study plan', 'Daily goal and what to practise first.'],
        'streaks' => ['Streaks and badges', 'Weekly streak, its number on Home and the 100 badges.'],
        'exam_countdown' => ['Exam countdown', 'Days to the national exam on Home and Progress.'],
        'notify_new_content' => ['Notification: new exams, solutions and textbooks', ''],
        'notify_new_quizzes' => ['Notification: new exam quizzes', ''],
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
