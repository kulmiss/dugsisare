<?php

namespace Database\Seeders;

use App\Models\Device;
use App\Models\Exam;
use App\Models\Grade;
use App\Models\Payment;
use App\Models\Quiz;
use App\Models\QuizAttempt;
use App\Models\QuizQuestion;
use App\Models\Subject;
use App\Models\Textbook;
use App\Models\User;
use App\Support\Settings;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use RuntimeException;

/**
 * Made-up data for trying the admin panel on your own computer (Docker).
 * Never runs in production. Runs once: it does nothing when an admin already exists.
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
        mt_srand(7);
        $this->files();
        $this->quizzes();
        $this->students();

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

    /** Exam papers and textbooks, with small placeholder PDFs on the content disk. */
    private function files(): void
    {
        $disk = Storage::disk('content');
        $pdf = "%PDF-1.4\n1 0 obj<<>>endobj\ntrailer<<>>\n%%EOF\n";
        foreach (Subject::with('grade')->orderBy('sort_order')->get()->groupBy('grade_id')->flatMap(fn ($g) => $g->values()->map(fn ($s, $i) => [$i, $s])) as [$i, $s]) {
            // Grade 12 gets the most papers; the others get two years.
            foreach ($s->grade->name === 'Grade 12' ? [2024, 2023, 2022, 2021] : [2024, 2023] as $yi => $year) {
                if ($i > 7 && $yi > 1) {
                    continue;
                }
                foreach ([1, 2] as $paper) {
                    $path = "exams/demo-{$s->id}-{$year}-{$paper}.pdf";
                    $disk->put($path, $pdf.str_repeat(' ', mt_rand(20_000, 90_000)));
                    Exam::create(['subject_id' => $s->id, 'year' => $year, 'paper' => $paper, 'file_path' => $path, 'is_premium' => $year < 2023])
                        ->forceFill(['download_count' => mt_rand(5, 420), 'created_at' => now()->subDays(mt_rand(0, 60))])->saveQuietly();
                }
            }
            if ($i < 8) {
                $path = "books/demo-{$s->id}.pdf";
                $disk->put($path, $pdf.str_repeat(' ', mt_rand(90_000, 300_000)));
                Textbook::create(['subject_id' => $s->id, 'title' => "{$s->name} {$s->grade->name} Student Book", 'file_path' => $path, 'is_premium' => $i % 3 === 0])
                    ->forceFill(['download_count' => mt_rand(10, 300)])->saveQuietly();
            }
        }
    }

    private function quizzes(): void
    {
        $titles = ['Quick check', 'Past paper practice', 'Key terms', 'Chapter review'];
        foreach (Subject::whereRelation('grade', 'name', 'Grade 12')->orderBy('sort_order')->take(8)->get() as $i => $s) {
            foreach ([0, 1] as $k) {
                $q = Quiz::create([
                    'subject_id' => $s->id, 'title' => "{$s->name}: {$titles[($i + $k) % 4]}",
                    'status' => ($i + $k) % 5 === 4 ? Quiz::NEEDS_REVIEW : Quiz::APPROVED,
                    'time_limit_minutes' => [10, 15, null][$k + $i % 2], 'is_premium' => $k === 1 && $i % 2 === 0,
                ]);
                foreach (range(1, mt_rand(8, 15)) as $n) {
                    QuizQuestion::create([
                        'quiz_id' => $q->id, 'prompt' => "Sample question $n", 'options' => ['A', 'B', 'C', 'D'],
                        'correct_index' => $n % 4, 'topic' => ['Algebra', 'Cells', 'Forces', 'Grammar', 'History'][$n % 5], 'sort_order' => $n,
                    ]);
                }
            }
        }
    }

    /** 60 made-up students with phones, quiz attempts and payments. */
    private function students(): void
    {
        $first = ['Amina', 'Hodan', 'Fartun', 'Sahra', 'Ilhan', 'Hibo', 'Ayaan', 'Nasra', 'Deeqa', 'Ifrah', 'Mohamed', 'Abdirahman', 'Yusuf', 'Ahmed', 'Hassan', 'Abdi', 'Omar', 'Liban', 'Mustafe', 'Bashir', 'Khadar', 'Asha', 'Muna', 'Zamzam', 'Abdullahi', 'Said', 'Farah', 'Hamza', 'Najma', 'Ubah'];
        $last = ['Hassan', 'Warsame', 'Abdi', 'Mohamed', 'Ali', 'Farah', 'Osman', 'Jama', 'Yusuf', 'Nur', 'Aden', 'Ismail', 'Hussein', 'Egal', 'Dirie'];
        $grades = Grade::orderByDesc('sort_order')->pluck('id')->all();
        $quizzes = Quiz::visible()->with('questions')->get();
        $phones = ['Samsung SM-A155F', 'Tecno Spark 20', 'Infinix Hot 40', 'Redmi 13C'];

        foreach (range(0, 59) as $n) {
            $f = $first[$n % count($first)];
            $l = $last[($n * 7) % count($last)];
            $u = User::factory()->student()->create([
                'grade_id' => $grades[$n % count($grades)],
                'name' => "$f $l", 'email' => strtolower("$f.$l".($n > 29 ? $n : '')).'@example.com',
                'last_seen_at' => now()->subHours(mt_rand(1, 24 * 20)), 'created_at' => now()->subDays(mt_rand(0, 90)),
                'premium_until' => $n % 4 === 0 ? now()->addDays(mt_rand(3, 300)) : ($n % 9 === 0 ? now()->subDays(10) : null),
                'banned_at' => $n === 17 ? now()->subDays(3) : null,
            ]);
            foreach (range(1, mt_rand(1, 2)) as $d) {
                Device::create(['user_id' => $u->id, 'device_uuid' => (string) Str::uuid(), 'model' => $phones[mt_rand(0, 3)], 'last_seen_at' => $u->last_seen_at]);
            }
            $tries = $n % 6 === 5 || $quizzes->isEmpty() ? 0 : mt_rand(2, 18);
            for ($t = 0; $t < $tries; $t++) {
                $q = $quizzes->random();
                $total = $q->questions->count();
                QuizAttempt::create([
                    'user_id' => $u->id, 'quiz_id' => $q->id, 'subject_id' => $q->subject_id, 'client_id' => (string) Str::uuid(),
                    'quiz_title' => $q->title, 'mode' => ['practice', 'exam'][mt_rand(0, 1)], 'correct' => mt_rand((int) ($total * 0.3), $total),
                    'total' => $total, 'duration_seconds' => mt_rand(120, 900), 'completed_at' => now()->subDays(mt_rand(0, 30))->subMinutes(mt_rand(0, 600)),
                ]);
            }
            if ($n % 4 === 0) {
                $plan = $n % 8 === 0 ? 'yearly' : 'monthly';
                Payment::create([
                    'user_id' => $u->id, 'reference_id' => 'DEMO-'.Str::upper(Str::random(16)), 'plan' => $plan,
                    'amount' => $plan === 'yearly' ? '8.00' : '1.00', 'currency' => 'USD', 'phone' => '25261'.mt_rand(1000000, 9999999),
                    'status' => 'approved', 'transaction_id' => (string) mt_rand(10000000, 99999999), 'response_msg' => 'RCS_SUCCESS',
                    'paid_at' => now()->subDays(mt_rand(0, 25)), 'period_end' => $u->premium_until,
                ])->forceFill(['created_at' => now()->subDays(mt_rand(0, 25))])->saveQuietly();
            }
            if ($n % 7 === 3) {
                Payment::create([
                    'user_id' => $u->id, 'reference_id' => 'DEMO-'.Str::upper(Str::random(16)), 'plan' => 'monthly', 'amount' => '1.00',
                    'currency' => 'USD', 'phone' => '25261'.mt_rand(1000000, 9999999), 'status' => ['failed', 'pending', 'expired'][$n % 3],
                    'response_msg' => 'Payment cancelled by customer',
                ]);
            }
        }
    }
}
