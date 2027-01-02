<?php

namespace Tests\Feature\Admin;

use App\Filament\Resources\Exams\Pages\ListExams;
use App\Filament\Resources\Payments\Pages\ListPayments;
use App\Filament\Resources\Quizzes\Pages\ListQuizzes;
use App\Filament\Resources\Subjects\Pages\EditSubject;
use App\Filament\Resources\Subjects\Pages\ListSubjects;
use App\Filament\Resources\Textbooks\Pages\ListTextbooks;
use App\Filament\Resources\Users\Pages\ListUsers;
use App\Filament\Support\CsvExport;
use App\Filament\Widgets\ContentOverview;
use App\Filament\Widgets\StatsOverview;
use App\Models\Exam;
use App\Models\Payment;
use App\Models\Quiz;
use App\Models\QuizAttempt;
use App\Models\QuizQuestion;
use App\Models\Subject;
use App\Models\Textbook;
use App\Models\User;
use App\Support\Access;
use App\Support\Stats;
use Carbon\CarbonImmutable;
use Illuminate\Support\Str;
use Livewire\Livewire;

class AdminTablesTest extends AdminTestCase
{
    private function attempt(User $u, int $correct, int $total, $at): void
    {
        QuizAttempt::create(['user_id' => $u->id, 'client_id' => Str::uuid(), 'quiz_title' => 'x',
            'mode' => 'exam', 'correct' => $correct, 'total' => $total, 'completed_at' => $at]);
    }

    private function csv($component): string
    {
        $download = $component->effects['download'] ?? null;
        $this->assertNotNull($download, 'nothing was downloaded');

        return base64_decode($download['content']);
    }

    public function test_deleting_a_subject_first_says_what_goes_with_it(): void
    {
        $full = Subject::factory()->create();
        Exam::factory()->count(2)->create(['subject_id' => $full->id]);
        Textbook::factory()->create(['subject_id' => $full->id]);
        Quiz::factory()->count(3)->create(['subject_id' => $full->id]);
        $empty = Subject::factory()->create();

        $text = 'This also deletes 5 exams, 1 book and 3 quizzes of this subject, for good.';
        Livewire::test(ListSubjects::class)->mountTableAction('delete', $full)->assertMountedActionModalSee($text);
        Livewire::test(ListSubjects::class)->mountTableAction('delete', $empty)->assertMountedActionModalSee('This subject is empty.');
        Livewire::test(EditSubject::class, ['record' => $full->id])->mountAction('delete')->assertMountedActionModalSee($text)
            ->callMountedAction();
        $this->assertSame([$empty->id], Subject::pluck('id')->all());
        $this->assertSame(0, Exam::count() + Textbook::count() + Quiz::count());
    }

    public function test_dashboard_numbers(): void
    {
        // Wednesday 16 Dec 2026, 10:00 in Mogadishu. This week started Saturday 12 Dec.
        $this->travelTo(CarbonImmutable::parse('2026-12-16 10:00', 'Africa/Mogadishu'));
        $a = User::factory()->student()->create(['last_seen_at' => now(), 'premium_until' => now()->addMonth()]);
        $b = User::factory()->student()->create(['last_seen_at' => now()->subDays(10), 'created_at' => now()->subMonth()]);
        $c = User::factory()->student()->create(['created_at' => now()->subMonth()]);

        $this->attempt($a, 8, 10, now());                       // this week
        $this->attempt($b, 2, 10, now()->subDays(6));           // last week: streak still alive
        $this->attempt($c, 5, 10, now()->subDays(20));          // older: no streak

        Payment::factory()->create(['status' => Payment::APPROVED, 'amount' => '8.00', 'paid_at' => now()]);
        Payment::factory()->create(['status' => Payment::APPROVED, 'amount' => '1.00', 'paid_at' => now()->subMonth()]);
        Payment::factory()->create(['status' => Payment::MANUAL, 'amount' => '0.00', 'paid_at' => now()]);
        Payment::factory()->create(['status' => Payment::FAILED, 'amount' => '1.00']);

        $s = app(Stats::class)->summary();
        $this->assertSame(3 + 4, $s['students']); // + students made by the payment factory
        $this->assertSame(1 + 4, $s['new_this_week']);
        $this->assertSame(1, $s['active_7d']);
        $this->assertSame(1, $s['premium']);
        $this->assertSame(8.0, $s['revenue_month']);
        $this->assertSame(1, $s['payments_month']);
        $this->assertSame(3, $s['quizzes_done']);
        $this->assertSame(1, $s['quizzes_this_week']);
        $this->assertSame(50, $s['avg_score_30d']); // 15 of 30
        $this->assertSame(2, $s['streak_students']);

        $days = app(Stats::class)->quizzesPerDay();
        $this->assertCount(14, $days);
        $this->assertSame(1, $days[13]);
        $this->assertSame(1, $days[7]);
        $this->assertSame(2, array_sum($days));

        $this->get('/admin')->assertOk();
        Livewire::test(StatsOverview::class)->assertSee('Revenue this month')->assertSee('$8.00')
            ->assertSee('Students with a streak');
        Livewire::test(ContentOverview::class)->assertSee('Reported mistakes');
    }

    public function test_dashboard_with_no_data(): void
    {
        $s = app(Stats::class)->summary();
        $this->assertNull($s['avg_score_30d']);
        $this->assertSame(0.0, $s['revenue_month']);
        $this->get('/admin')->assertOk();
    }

    public function test_bulk_approve_skips_quizzes_without_questions_and_hide_works(): void
    {
        $withQs = Quiz::factory()->count(2)->create();
        foreach ($withQs as $q) {
            QuizQuestion::create(['quiz_id' => $q->id, 'prompt' => 'Q', 'options' => ['a', 'b'], 'correct_index' => 0]);
        }
        $empty = Quiz::factory()->create();

        Livewire::test(ListQuizzes::class)
            ->callTableBulkAction('approveSelected', [...$withQs, $empty])
            ->assertNotified('2 shown, 1 skipped');
        $this->assertSame([Quiz::APPROVED, Quiz::APPROVED], $withQs->map(fn ($q) => $q->fresh()->status)->all());
        $this->assertNotNull($withQs[0]->fresh()->approved_at);
        $this->assertSame(Quiz::NEEDS_REVIEW, $empty->fresh()->status);

        Livewire::test(ListQuizzes::class)->callTableBulkAction('hideSelected', $withQs);
        $this->assertSame(0, Quiz::visible()->count());
    }

    public function test_bulk_premium_and_free_on_books_and_quizzes(): void
    {
        $books = Textbook::factory()->count(2)->create(['is_premium' => true]);
        Livewire::test(ListTextbooks::class)->callTableBulkAction('makeFree', $books);
        $this->assertSame(0, Textbook::where('is_premium', true)->count());

        $quiz = Quiz::factory()->create(['is_premium' => false]);
        Livewire::test(ListQuizzes::class)->callTableBulkAction('makePremium', [$quiz]);
        $this->assertTrue($quiz->fresh()->is_premium);
    }

    /** @return array{Exam, Exam} one with a PDF, a quiz and solutions, and one with only a quiz */
    private function twoExams(): array
    {
        $full = Exam::factory()->create(['year' => 2024, 'is_premium' => false, 'solution_path' => 'solutions/a.pdf', 'solution_is_premium' => true]);
        $quizOnly = Exam::factory()->create(['year' => 2023, 'is_premium' => false, 'file_path' => null]);
        foreach ([$full, $quizOnly] as $e) {
            Quiz::factory()->create(['exam_id' => $e->id, 'subject_id' => $e->subject_id, 'is_premium' => false, 'status' => Quiz::APPROVED]);
        }

        return [$full, $quizOnly];
    }

    /** @return array{bool, bool, bool} exam PDF, quiz, solutions */
    private function access(Exam $e): array
    {
        $e = $e->fresh();

        return [$e->is_premium, $e->quiz->is_premium, $e->solution_is_premium];
    }

    public function test_free_or_premium_is_changed_in_the_exams_table(): void
    {
        [$full, $quizOnly] = $this->twoExams();
        $none = Exam::factory()->create(['year' => 2022]);
        $set = fn (string $column, Exam $e, string $to) => Livewire::test(ListExams::class)->call('updateTableColumnState', $column, (string) $e->id, $to);

        $set('exam_access', $full, 'premium')->assertNotified($full->title().', Exam PDF: now Premium');
        $this->assertSame([true, false, true], $this->access($full));
        $set('quiz_access', $full, 'premium');
        $this->assertSame([true, true, true], $this->access($full));
        $set('solution_access', $full, 'free');
        $this->assertSame([true, true, false], $this->access($full));
        $set('exam_access', $full, 'free');
        $this->assertSame([false, true, false], $this->access($full));

        // Nothing there to change, and a value that is not a choice.
        $before = $this->access($quizOnly);
        $set('exam_access', $quizOnly, 'premium');
        $set('solution_access', $quizOnly, 'free');
        $set('quiz_access', $quizOnly, 'nonsense');
        $set('quiz_access', $none, 'premium');
        $this->assertSame($before, $this->access($quizOnly));
        $this->assertSame(2, Quiz::count());

        // The Features page decides for all: say so, and change nothing here.
        app(Access::class)->set(['quizzes' => 'free']);
        $set('quiz_access', $quizOnly, 'premium')->assertSee('for all, see Features');
        $this->assertSame($before, $this->access($quizOnly));
    }

    public function test_free_or_premium_for_several_exams_at_once(): void
    {
        [$full, $quizOnly] = $this->twoExams();
        $before = $this->access($quizOnly);
        Livewire::test(ListExams::class)
            ->callTableBulkAction('changeAccess', [$full, $quizOnly], ['exams' => 'premium', 'quizzes' => 'premium', 'solutions' => 'free'])
            ->assertHasNoTableBulkActionErrors()->assertNotified('Saved');
        $this->assertSame([true, true, false], $this->access($full));
        $this->assertSame([$before[0], true, $before[2]], $this->access($quizOnly));

        Livewire::test(ListExams::class)->callTableBulkAction('changeAccess', [$full], ['quizzes' => 'free']);
        $this->assertSame([true, false, false], $this->access($full));
        Livewire::test(ListExams::class)->callTableBulkAction('changeAccess', [$full], [])->assertNotified('Nothing was changed');
        $this->assertSame([true, false, false], $this->access($full));
    }

    public function test_bulk_ban_signs_out_and_unban(): void
    {
        $students = User::factory()->student()->count(2)->create();
        $students[0]->createToken('phone');

        Livewire::test(ListUsers::class)->callTableBulkAction('banSelected', $students)->assertNotified('2 banned');
        $this->assertTrue($students[0]->fresh()->isBanned());
        $this->assertSame(0, $students[0]->tokens()->count());

        Livewire::test(ListUsers::class)->callTableBulkAction('unbanSelected', [$students[1]]);
        $this->assertFalse($students[1]->fresh()->isBanned());
        $this->assertTrue($students[0]->fresh()->isBanned());
    }

    public function test_student_filters(): void
    {
        $premium = User::factory()->student()->create(['premium_until' => now()->addDay()]);
        $expired = User::factory()->student()->create(['premium_until' => now()->subDay(), 'created_at' => now()->subYear()]);
        $free = User::factory()->student()->create();
        $this->attempt($free, 1, 2, now());

        Livewire::test(ListUsers::class)->resetTableFilters()
            ->filterTable('premium', true)
            ->assertCanSeeTableRecords([$premium])->assertCanNotSeeTableRecords([$expired, $free])
            ->filterTable('premium', false)
            ->assertCanSeeTableRecords([$expired, $free])->assertCanNotSeeTableRecords([$premium]);

        Livewire::test(ListUsers::class)->resetTableFilters()
            ->filterTable('quizzes', true)
            ->assertCanSeeTableRecords([$free])->assertCanNotSeeTableRecords([$premium, $expired]);

        Livewire::test(ListUsers::class)->resetTableFilters()
            ->filterTable('created_at', ['from' => now()->subMonth()->toDateString(), 'until' => null])
            ->assertCanSeeTableRecords([$premium, $free])->assertCanNotSeeTableRecords([$expired])
            ->filterTable('created_at', ['from' => null, 'until' => now()->subMonth()->toDateString()])
            ->assertCanSeeTableRecords([$expired])->assertCanNotSeeTableRecords([$premium, $free]);
    }

    public function test_payment_filters(): void
    {
        $yearly = Payment::factory()->create(['plan' => 'yearly', 'status' => Payment::APPROVED]);
        $monthly = Payment::factory()->create(['plan' => 'monthly', 'status' => Payment::FAILED]);

        Livewire::test(ListPayments::class)->resetTableFilters()
            ->filterTable('plan', 'yearly')
            ->assertCanSeeTableRecords([$yearly])->assertCanNotSeeTableRecords([$monthly]);
        Livewire::test(ListPayments::class)->resetTableFilters()
            ->filterTable('status', [Payment::FAILED])
            ->assertCanSeeTableRecords([$monthly])->assertCanNotSeeTableRecords([$yearly]);
    }

    public function test_subject_filter_matches_what_the_app_shows(): void
    {
        $shown = Subject::factory()->create();
        Exam::factory()->for($shown)->create();
        $hiddenQuizOnly = Subject::factory()->create();
        Quiz::factory()->for($hiddenQuizOnly)->create(); // not approved: students do not see it
        $empty = Subject::factory()->create();

        Livewire::test(ListSubjects::class)->resetTableFilters()
            ->filterTable('has_content', true)
            ->assertCanSeeTableRecords([$shown])->assertCanNotSeeTableRecords([$hiddenQuizOnly, $empty])
            ->filterTable('has_content', false)
            ->assertCanSeeTableRecords([$hiddenQuizOnly, $empty])->assertCanNotSeeTableRecords([$shown]);
    }

    public function test_students_csv_follows_the_filters(): void
    {
        $a = User::factory()->student()->create(['name' => 'Amina Hassan', 'premium_until' => now()->addDay()]);
        $b = User::factory()->student()->create(['name' => '=HYPERLINK("x")']);
        $this->attempt($a, 3, 4, now());

        $all = $this->csv(Livewire::test(ListUsers::class)->resetTableFilters()->callTableAction('exportCsv'));
        $this->assertStringStartsWith("\xEF\xBB\xBF".'Name,Email,Joined', $all);
        $this->assertStringContainsString('Amina Hassan', $all);
        $this->assertStringContainsString(',75,', $all); // average score
        // A name that looks like a formula is kept as text.
        $this->assertStringContainsString('"\'=HYPERLINK(""x"")"', $all);
        $this->assertStringNotContainsString($this->admin->email, $all);

        $premiumOnly = $this->csv(Livewire::test(ListUsers::class)->resetTableFilters()->filterTable('premium', true)->callTableAction('exportCsv'));
        $this->assertStringContainsString('Amina Hassan', $premiumOnly);
        $this->assertStringNotContainsString('HYPERLINK', $premiumOnly);
    }

    public function test_payments_csv_masks_phone_numbers(): void
    {
        Payment::factory()->create(['status' => Payment::APPROVED, 'amount' => '8.00', 'transaction_id' => 'T-1']);

        $csv = $this->csv(Livewire::test(ListPayments::class)->callTableAction('exportCsv'));
        $this->assertStringContainsString('T-1', $csv);
        $this->assertStringContainsString('8.00', $csv);
        $this->assertStringNotContainsString('252615123456', $csv);
    }

    public function test_csv_cell_rules(): void
    {
        $this->assertSame("'=1+1", CsvExport::cell('=1+1'));
        $this->assertSame("'@x", CsvExport::cell('@x'));
        $this->assertSame('yes', CsvExport::cell(true));
        $this->assertSame('', CsvExport::cell(null));
        // Somalia time, three hours ahead of the UTC the database holds.
        $this->assertSame('2026-12-16 13:00', CsvExport::cell(CarbonImmutable::parse('2026-12-16 10:00', 'UTC')));
        $this->assertSame('8.00', CsvExport::cell('8.00'));
    }
}
