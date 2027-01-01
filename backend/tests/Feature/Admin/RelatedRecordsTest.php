<?php

namespace Tests\Feature\Admin;

use App\Filament\Resources\Exams\Pages\CreateExam;
use App\Filament\Resources\Exams\Pages\EditExam;
use App\Filament\Resources\Grades\Pages\EditGrade;
use App\Filament\Resources\Grades\RelationManagers\StudentsRelationManager;
use App\Filament\Resources\Grades\RelationManagers\SubjectsRelationManager;
use App\Filament\Resources\Payments\Pages\ListPayments;
use App\Filament\Resources\Quizzes\Pages\EditQuiz;
use App\Filament\Resources\Quizzes\RelationManagers\AttemptsRelationManager;
use App\Filament\Resources\Subjects\Pages\CreateSubject;
use App\Filament\Resources\Subjects\Pages\EditSubject;
use App\Filament\Resources\Subjects\RelationManagers\ExamsRelationManager;
use App\Filament\Resources\Subjects\RelationManagers\QuizzesRelationManager;
use App\Filament\Resources\Subjects\RelationManagers\TextbooksRelationManager;
use App\Filament\Resources\Users\Pages\EditUser;
use App\Filament\Resources\Users\RelationManagers\PaymentsRelationManager;
use App\Filament\Resources\Users\RelationManagers\QuizAttemptsRelationManager;
use App\Models\Exam;
use App\Models\Grade;
use App\Models\Payment;
use App\Models\Quiz;
use App\Models\QuizAttempt;
use App\Models\Subject;
use App\Models\Textbook;
use App\Models\User;
use Illuminate\Support\Str;
use Livewire\Features\SupportTesting\Testable;
use Livewire\Livewire;

/** Open a record in the admin and see what belongs to it. */
class RelatedRecordsTest extends AdminTestCase
{
    private function related(string $manager, $owner, string $page): Testable
    {
        return Livewire::test($manager, ['ownerRecord' => $owner, 'pageClass' => $page])->assertOk();
    }

    private function attempt(User $student, Quiz $quiz): QuizAttempt
    {
        return QuizAttempt::create(['user_id' => $student->id, 'quiz_id' => $quiz->id, 'subject_id' => $quiz->subject_id, 'client_id' => Str::uuid(),
            'quiz_title' => $quiz->title, 'mode' => 'exam', 'correct' => 7, 'total' => 10, 'completed_at' => now()]);
    }

    public function test_a_grade_shows_its_own_subjects_and_students(): void
    {
        [$a, $b] = Grade::factory()->count(2)->sequence(['name' => 'Grade 8'], ['name' => 'Grade 9'])->create();
        [$sa, $sb] = [Subject::factory()->create(['grade_id' => $a->id]), Subject::factory()->create(['grade_id' => $b->id])];
        [$ua, $ub] = [User::factory()->student()->create(['grade_id' => $a->id]), User::factory()->student()->create(['grade_id' => $b->id])];
        $this->admin->update(['grade_id' => $a->id]);

        $this->related(SubjectsRelationManager::class, $a, EditGrade::class)
            ->assertCanSeeTableRecords([$sa])->assertCanNotSeeTableRecords([$sb])
            ->assertSee("/admin/subjects/{$sa->id}/edit")
            ->assertSee("/admin/subjects/create?grade_id={$a->id}");
        $second = Subject::factory()->create(['grade_id' => $a->id, 'sort_order' => 5]);
        $this->related(SubjectsRelationManager::class, $a, EditGrade::class)->call('reorderTable', [$second->id, $sa->id]);
        $this->assertSame([$second->id, $sa->id], $a->subjects()->pluck('id')->all());
        $this->related(StudentsRelationManager::class, $a, EditGrade::class)
            ->assertCanSeeTableRecords([$ua])->assertCanNotSeeTableRecords([$ub, $this->admin])
            ->assertSee("/admin/users/{$ua->id}/edit");
        $this->get("/admin/grades/{$a->id}/edit")->assertOk()->assertSee('Subjects')->assertSee('Students');
    }

    public function test_a_subject_shows_its_own_exams_textbooks_and_quizzes(): void
    {
        [$a, $b] = Subject::factory()->count(2)->create();
        foreach ([
            [ExamsRelationManager::class, Exam::class, 'exams'],
            [TextbooksRelationManager::class, Textbook::class, 'textbooks'],
            [QuizzesRelationManager::class, Quiz::class, 'quizzes'],
        ] as [$manager, $model, $path]) {
            [$mine, $other] = [$model::factory()->create(['subject_id' => $a->id]), $model::factory()->create(['subject_id' => $b->id])];
            $list = $this->related($manager, $a, EditSubject::class)
                ->assertCanSeeTableRecords([$mine])->assertCanNotSeeTableRecords([$other])
                ->assertSee("/admin/$path/{$mine->id}/edit")
                ->assertTableColumnHidden('subject.name')->assertTableColumnHidden('subject.grade.name');
            $link = "/admin/$path/create?subject_id={$a->id}";
            $model === Quiz::class ? $list->assertDontSee($link) : $list->assertSee($link); // a quiz comes with its exam
        }
        $this->get("/admin/subjects/{$a->id}/edit")->assertOk()->assertSee('Exam papers')->assertSee('Textbooks')->assertSee('Exam quizzes');
    }

    public function test_a_student_shows_payments_and_quizzes_done(): void
    {
        [$a, $b] = User::factory()->student()->count(2)->create();
        [$pa, $pb] = [Payment::factory()->create(['user_id' => $a->id]), Payment::factory()->create(['user_id' => $b->id])];
        $quiz = Quiz::factory()->create();
        [$ta, $tb] = [$this->attempt($a, $quiz), $this->attempt($b, $quiz)];

        $this->related(PaymentsRelationManager::class, $a, EditUser::class)
            ->assertCanSeeTableRecords([$pa])->assertCanNotSeeTableRecords([$pb]);
        $this->related(QuizAttemptsRelationManager::class, $a, EditUser::class)
            ->assertCanSeeTableRecords([$ta])->assertCanNotSeeTableRecords([$tb])
            ->assertSee('7/10 (70%)')->assertSee("/admin/quizzes/{$quiz->id}/edit");

        // The attempt stays when its quiz is deleted, with no link.
        $quiz->delete();
        $this->related(QuizAttemptsRelationManager::class, $a, EditUser::class)
            ->assertSee($quiz->title)->assertDontSee("/admin/quizzes/{$quiz->id}/edit");
    }

    public function test_a_quiz_shows_the_students_who_did_it(): void
    {
        [$quiz, $other] = Quiz::factory()->count(2)->create();
        $student = User::factory()->student()->create();
        [$mine, $not] = [$this->attempt($student, $quiz), $this->attempt($student, $other)];
        $byAdmin = $this->attempt($this->admin, $quiz);

        $this->related(AttemptsRelationManager::class, $quiz, EditQuiz::class)
            ->assertCanSeeTableRecords([$mine, $byAdmin])->assertCanNotSeeTableRecords([$not])
            ->assertSee("/admin/users/{$student->id}/edit")
            ->assertDontSee("/admin/users/{$this->admin->id}/edit"); // the admin has no student page
    }

    public function test_pages_link_back_up(): void
    {
        $exam = Exam::factory()->create();
        Livewire::test(EditExam::class, ['record' => $exam->id])->assertActionHasUrl('openSubject', url("/admin/subjects/{$exam->subject_id}/edit"));
        Livewire::test(EditSubject::class, ['record' => $exam->subject_id])->assertActionHasUrl('openGrade', url("/admin/grades/{$exam->subject->grade_id}/edit"));

        $payment = Payment::factory()->create();
        Livewire::test(ListPayments::class)->assertSee("/admin/users/{$payment->user_id}/edit");
    }

    public function test_new_from_a_list_fills_in_the_grade_or_subject(): void
    {
        $subject = Subject::factory()->create(['grade_id' => Grade::factory()->create(['name' => 'Grade 8', 'sort_order' => 1])->id]);
        Grade::factory()->create(['name' => 'Grade 11', 'sort_order' => 99]);

        Livewire::withQueryParams(['subject_id' => $subject->id])->test(CreateExam::class)->assertSchemaStateSet(['subject_id' => $subject->id]);
        Livewire::withQueryParams(['grade_id' => $subject->grade_id])->test(CreateSubject::class)->assertSchemaStateSet(['grade_id' => $subject->grade_id]);
    }
}
