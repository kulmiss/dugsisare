<?php

namespace App\Support;

use App\Models\Exam;
use App\Models\Grade;
use App\Models\Payment;
use App\Models\Quiz;
use App\Models\Subject;
use App\Models\Textbook;
use App\Models\User;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Throwable;

/**
 * Made-up exams with their quizzes, books, students, scores and payments, to see the app and the admin full.
 * Safe on the live server: every row has is_demo = true and every file is in the "demo" folder, and
 * remove() deletes only those. No admin login is made, no setting is changed, nobody gets a message.
 * A demo item the admin puts real content in stops being demo (see the models), so it stays.
 */
class DemoData
{
    public const STUDENTS = 240;

    private const DIR = 'demo';

    private const MODELS = ['exams' => Exam::class, 'textbooks' => Textbook::class, 'quizzes' => Quiz::class, 'students' => User::class, 'payments' => Payment::class];

    /** @return array<string,int> how many demo rows there are of each kind */
    public function counts(): array
    {
        return array_map(fn (string $model) => $model::where('is_demo', true)->count(), self::MODELS);
    }

    public function exists(): bool
    {
        return array_sum($this->counts()) > 0;
    }

    /** Call only when exists() is false. */
    public function add(): void
    {
        mt_srand(7); // the same demo each time
        try {
            DB::transaction(function () {
                $subjects = Subject::with('grade')->orderBy('sort_order')->get();
                foreach ($subjects as $subject) {
                    $this->files($subject);
                }
                $this->students();
            });
        } catch (Throwable $e) {
            Storage::disk('content')->deleteDirectory(self::DIR);
            throw $e;
        } finally {
            mt_srand();
        }
    }

    public function remove(): void
    {
        DB::transaction(function () {
            // Also Premium the admin gave to a demo student: nobody real is behind it.
            Payment::where('is_demo', true)
                ->orWhereIn('user_id', User::where('is_demo', true)->where('is_admin', false)->select('id'))->delete();
            // Scores and phones go with their student. A demo student who was made an admin is somebody's login now.
            User::where('is_demo', true)->where('is_admin', false)->delete();
            User::where('is_demo', true)->update(['is_demo' => false]);
            Quiz::where('is_demo', true)->delete();
            Exam::where('is_demo', true)->delete();
            Textbook::where('is_demo', true)->delete();
        });
        // After the rows: if deleting those fails, nothing is lost.
        Storage::disk('content')->deleteDirectory(self::DIR);
    }

    private function files(Subject $subject): void
    {
        $lastYear = now()->year - 1;
        // Grades 8 and 12 have a national exam, so they get more years.
        $years = in_array($subject->grade->name, ['Grade 8', 'Grade 12'], true) ? 4 : 2;
        foreach (range($lastYear, $lastYear - $years + 1) as $year) {
            if (Exam::where(['subject_id' => $subject->id, 'year' => $year])->exists()) {
                continue; // a real exam
            }
            $path = self::DIR."/exam-{$subject->id}-{$year}.pdf";
            Storage::disk('content')->put($path, $this->examPdf($subject, $year));
            $exam = new Exam(['subject_id' => $subject->id, 'year' => $year, 'file_path' => $path, 'is_premium' => $year <= $lastYear - 2]);
            $this->save($exam, 420);
            $this->quiz($exam->setRelation('subject', $subject), $year < $lastYear);
        }
        foreach (['Student Book', 'Revision Guide'] as $i => $kind) {
            $path = self::DIR."/book-{$subject->id}-{$i}.pdf";
            Storage::disk('content')->put($path, $this->bookPdf($subject, $kind));
            $this->save(new Textbook(['subject_id' => $subject->id, 'title' => "{$subject->name} $kind (sample)", 'file_path' => $path, 'is_premium' => $i === 1, 'sort_order' => 100 + $i]), 300);
        }
    }

    private function save(Exam|Textbook $item, int $maxDownloads): void
    {
        $at = now()->subDays(mt_rand(0, 60));
        $item->forceFill(['is_demo' => true, 'download_count' => mt_rand(5, $maxDownloads), 'created_at' => $at, 'updated_at' => $at])->save();
    }

    private function examPdf(Subject $subject, int $year): string
    {
        $pdf = (new DemoPdf("SAMPLE, not a real exam paper  -  {$subject->name} {$subject->grade->name}"))->page()
            ->heading("{$subject->name} $year", 22)
            ->heading("{$subject->grade->name}  -  SAMPLE, NOT A REAL EXAM PAPER", 12)
            ->paragraph('This file only shows how a paper looks in the app. Answer all the questions. Time: 2 hours.');
        foreach ($this->questions($subject, 16) as $i => $q) {
            $pdf->paragraph(($i + 1).'. '.$q['prompt']);
            $pdf->paragraph(collect($q['options'])->map(fn ($o, $k) => 'ABCD'[$k].") $o")->implode('      '));
        }

        return $pdf->output();
    }

    private function bookPdf(Subject $subject, string $kind): string
    {
        $pdf = (new DemoPdf("SAMPLE, not a real textbook  -  {$subject->name} {$subject->grade->name}"))->page()
            ->heading($subject->name, 34)
            ->heading("$kind  -  {$subject->grade->name}", 18)
            ->paragraph('SAMPLE, not a real textbook. This file only shows how a book looks in the app.');
        foreach (range(1, 8) as $chapter) {
            $pdf->page()->heading("Chapter $chapter", 22)
                ->paragraph('This page stands in for a real chapter. Use it to try scrolling, zooming, dark mode and reading offline.')
                ->heading('Examples', 14);
            foreach ($this->questions($subject, 5) as $q) {
                $pdf->paragraph($q['prompt'])->paragraph('Answer: '.$q['options'][$q['correct_index']].'. '.$q['explanation']);
            }
        }

        return $pdf->output();
    }

    /** Questions from all the topics of the subject. */
    private function questions(Subject $subject, int $count): array
    {
        $topics = DemoQuestions::topics($subject->name, $subject->icon);
        $each = (int) ceil($count / count($topics));

        return array_slice(array_merge(...array_map(fn ($t) => DemoQuestions::make($t, $each), $topics)), 0, $count);
    }

    /** The quiz of a sample exam, with a formula and a picture so they can be seen in the app. */
    private function quiz(Exam $exam, bool $premium): void
    {
        $at = now()->subDays(mt_rand(31, 90));
        $quiz = (new Quiz)->forceFill([
            'exam_id' => $exam->id, 'subject_id' => $exam->subject_id, 'title' => $exam->title(), 'status' => Quiz::APPROVED, 'approved_at' => $at,
            'time_limit_minutes' => 20, 'is_premium' => $premium, 'review_note' => 'Demo data', 'is_demo' => true, 'created_at' => $at, 'updated_at' => $at,
        ]);
        $quiz->save();
        $questions = $this->questions($exam->subject, 20);
        if ($exam->subject->icon === 'math') {
            array_splice($questions, 1, 0, DemoQuestions::withFormulas());
        }
        $none = ['image_path' => null, 'image_size' => 0, 'image_sha256' => null, 'image_width' => null, 'image_height' => null];
        $rows = [];
        foreach ($questions as $i => $q) {
            $picture = $q['picture'] ?? null;
            unset($q['picture']);
            $rows[] = ['quiz_id' => $quiz->id, 'number' => $i + 1, 'sort_order' => $i + 1, 'source' => 'Demo data', 'created_at' => $at, 'updated_at' => $at,
                'options' => json_encode($q['options'], JSON_UNESCAPED_UNICODE),
                'steps' => json_encode($q['steps'] ?? [$q['explanation']], JSON_UNESCAPED_UNICODE)]
                + ($picture ? $this->picture($quiz, $picture) : $none) + $q;
        }
        DB::table('quiz_questions')->insert($rows);
    }

    /** A right-angled triangle with the lengths of its short sides. */
    private function picture(Quiz $quiz, array $sides): array
    {
        $img = imagecreatetruecolor(600, 400);
        $black = imagecolorallocate($img, 20, 20, 20);
        imagefill($img, 0, 0, imagecolorallocate($img, 255, 255, 255));
        imagesetthickness($img, 4);
        imagepolygon($img, [120, 60, 120, 320, 480, 320], $black);
        imagerectangle($img, 120, 290, 150, 320, $black);
        imagestring($img, 5, 70, 185, "{$sides[0]} cm", $black);
        imagestring($img, 5, 280, 340, "{$sides[1]} cm", $black);
        ob_start();
        imagepng($img);
        $png = (string) ob_get_clean();
        $path = self::DIR."/question-{$quiz->id}.png";
        Storage::disk('content')->put($path, $png);

        return ['image_path' => $path, 'image_size' => strlen($png), 'image_sha256' => hash('sha256', $png), 'image_width' => 600, 'image_height' => 400];
    }

    private function students(): void
    {
        $first = ['Amina', 'Hodan', 'Fartun', 'Sahra', 'Ilhan', 'Hibo', 'Ayaan', 'Nasra', 'Deeqa', 'Ifrah', 'Mohamed', 'Abdirahman', 'Yusuf', 'Ahmed', 'Hassan', 'Abdi', 'Omar', 'Liban', 'Mustafe', 'Bashir', 'Khadar', 'Asha', 'Muna', 'Zamzam', 'Abdullahi', 'Said', 'Farah', 'Hamza', 'Najma', 'Ubah'];
        $last = ['Hassan', 'Warsame', 'Abdi', 'Mohamed', 'Ali', 'Farah', 'Osman', 'Jama', 'Yusuf', 'Nur', 'Aden', 'Ismail', 'Hussein', 'Egal', 'Dirie', 'Guled', 'Samatar'];
        $phones = ['Samsung SM-A155F', 'Tecno Spark 20', 'Infinix Hot 40', 'Redmi 13C', 'itel A70'];
        $regions = array_keys(Regions::ALL);
        $grades = Grade::orderByDesc('sort_order')->pluck('id')->all();
        $quizzes = Quiz::visible()->where('is_demo', true)->with('subject')->withCount('questions')->get()->groupBy('subject.grade_id');
        $taken = User::where('email', 'like', '%@example.com')->pluck('email')->flip();

        $devices = $attempts = $payments = [];
        for ($n = 0; $n < self::STUDENTS; $n++) {
            $name = $first[$n % count($first)].' '.$last[($n * 7 + intdiv($n, count($first))) % count($last)];
            // example.com belongs to nobody, so no real person can sign in as a demo student or get mail.
            $email = strtolower(str_replace(' ', '.', $name)).".$n@example.com";
            if (isset($taken[$email])) {
                continue;
            }
            $joined = now()->subDays((int) (90 * (mt_rand(0, 1000) / 1000) ** 1.5))->subMinutes(mt_rand(1, 1400));
            $seen = $this->between($n % 5 === 4 ? $joined : now()->subDays(6)->max($joined), now());
            $grade = $grades ? $grades[mt_rand(0, 2) === 0 ? 0 : $n % count($grades)] : null;
            $buys = $n % 4 === 0;
            $plan = $n % 12 === 0 ? 'yearly' : ($n % 12 === 4 ? 'season' : 'monthly');
            $paidAt = $this->between(now()->subDays(28)->max($joined), now());
            $until = $buys ? $paidAt->copy()->addDays(['yearly' => 365, 'season' => 91, 'monthly' => 30][$plan]) : null;
            $userId = DB::table('users')->insertGetId([
                'name' => $name, 'email' => $email, 'grade_id' => $grade, 'region' => $n % 10 === 9 ? null : $regions[mt_rand(0, count($regions) - 1)],
                'daily_goal' => $buys ? [10, 20, 30][mt_rand(0, 2)] : null, 'premium_until' => $until,
                'last_seen_at' => $seen, 'banned_at' => $n === 17 ? $seen : null, 'is_demo' => true, 'created_at' => $joined, 'updated_at' => $joined,
            ]);
            foreach (range(1, mt_rand(1, 2)) as $ignored) {
                // No push token, so no notification is ever sent to them.
                $devices[] = ['user_id' => $userId, 'device_uuid' => (string) Str::uuid(), 'model' => $phones[mt_rand(0, count($phones) - 1)],
                    'last_seen_at' => $seen, 'created_at' => $joined, 'updated_at' => $joined];
            }

            $own = $quizzes->get($grade);
            foreach ($own && $n % 6 !== 5 ? range(1, mt_rand(3, 24)) : [] as $ignored) {
                $quiz = $own->random();
                $total = $quiz->questions_count;
                $at = $this->between(now()->subDays(30)->max($joined), $seen);
                $attempts[] = ['user_id' => $userId, 'quiz_id' => $quiz->id, 'subject_id' => $quiz->subject_id, 'client_id' => (string) Str::uuid(),
                    'quiz_title' => $quiz->title, 'mode' => ['practice', 'exam'][mt_rand(0, 1)], 'correct' => mt_rand((int) ($total * 0.3), $total),
                    'total' => $total, 'duration_seconds' => mt_rand(120, 900), 'completed_at' => $at, 'created_at' => $at, 'updated_at' => $at];
            }

            if ($buys) {
                $payments[] = $this->payment($userId, $plan, Payment::APPROVED, $paidAt, $until);
            } elseif ($n % 7 === 3) {
                $payments[] = $this->payment($userId, 'monthly', $n % 2 ? Payment::FAILED : Payment::EXPIRED, $paidAt);
            }
        }
        foreach (['devices' => $devices, 'quiz_attempts' => $attempts, 'payments' => $payments] as $table => $rows) {
            foreach (array_chunk($rows, 200) as $chunk) {
                DB::table($table)->insert($chunk);
            }
        }
    }

    private function payment(int $userId, string $plan, string $status, Carbon $at, ?Carbon $until = null): array
    {
        $settings = app(Settings::class);
        $paid = $status === Payment::APPROVED;

        return [
            'user_id' => $userId, 'reference_id' => 'DEMO-'.Str::upper(Str::random(16)), 'plan' => $plan,
            'amount' => ['yearly' => $settings->priceYearly(), 'season' => $settings->priceSeason(), 'monthly' => $settings->priceMonthly()][$plan], 'currency' => 'USD',
            'phone' => '252610000'.mt_rand(100, 999), 'status' => $status, 'transaction_id' => $paid ? 'DEMO-'.mt_rand(10000000, 99999999) : null,
            'response_msg' => $paid ? 'RCS_SUCCESS' : 'Payment cancelled by customer', 'period_start' => $paid ? $at : null, 'period_end' => $until,
            'paid_at' => $paid ? $at : null, 'note' => 'Demo data', 'is_demo' => true, 'created_at' => $at, 'updated_at' => $at,
        ];
    }

    private function between(Carbon $from, Carbon $to): Carbon
    {
        return $from->copy()->addSeconds(mt_rand(0, max(0, $to->getTimestamp() - $from->getTimestamp())));
    }
}
