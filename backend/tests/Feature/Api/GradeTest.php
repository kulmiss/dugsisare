<?php

namespace Tests\Feature\Api;

use App\Models\Exam;
use App\Models\Grade;
use App\Models\Quiz;
use App\Models\Subject;
use App\Models\Textbook;
use App\Models\User;
use App\Support\Features;
use Database\Seeders\DatabaseSeeder;
use Illuminate\Support\Facades\DB;
use Laravel\Sanctum\Sanctum;
use Tests\Feature\Progress\ProgressTestCase;

class GradeTest extends ProgressTestCase
{
    private function migration(): object
    {
        return require database_path('migrations/2026_12_29_100000_add_grades_8_to_12.php');
    }

    public function test_the_update_renames_form_4_keeps_its_subjects_and_adds_the_other_grades(): void
    {
        $this->migration()->down();
        $id = DB::table('grades')->insertGetId(['name' => 'Form 4', 'sort_order' => 4]);
        $subject = DB::table('subjects')->insertGetId(['grade_id' => $id, 'name' => 'Physics', 'icon' => 'physics', 'sort_order' => 1]);
        DB::table('settings')->insert(['key' => 'exam_date', 'value' => '2027-05-20']);

        $this->migration()->up();

        $this->assertSame(['Grade 8', 'Grade 9', 'Grade 10', 'Grade 11', 'Grade 12'], Grade::orderBy('sort_order')->pluck('name')->all());
        $twelve = Grade::findOrFail($id);
        $this->assertSame('Grade 12', $twelve->name);
        $this->assertSame('2027-05-20', $twelve->exam_date->toDateString());
        $this->assertSame([$subject], $twelve->subjects()->pluck('id')->all()); // nothing added back that the admin removed
        $this->assertSame(1, Grade::whereNotNull('exam_date')->count());
        $this->assertDatabaseMissing('settings', ['key' => 'exam_date']);
        $this->assertContains('Science', Grade::where('name', 'Grade 8')->sole()->subjects->pluck('name')->all());
    }

    public function test_the_update_adds_nothing_to_an_empty_database_and_the_seeder_can_run_twice(): void
    {
        $this->assertSame(0, Grade::count());
        $this->seed(DatabaseSeeder::class);
        $n = Subject::count();
        $this->seed(DatabaseSeeder::class);
        $this->assertSame(5, Grade::count());
        $this->assertSame($n, Subject::count());
    }

    public function test_catalog_sends_every_shown_grade_highest_first(): void
    {
        $this->seed(DatabaseSeeder::class);
        Grade::all()->each(fn (Grade $g) => Exam::factory()->create(['subject_id' => $g->subjects()->value('id')]));
        Grade::where('name', 'Grade 9')->update(['is_active' => false]);
        Grade::where('name', 'Grade 8')->update(['exam_date' => '2099-06-01']);

        $grades = $this->getJson('/api/v1/catalog')->assertOk()->json('grades');
        $this->assertSame(['Grade 12', 'Grade 11', 'Grade 10', 'Grade 8'], array_column($grades, 'name'));
        $this->assertSame([12, 11, 10, 8], array_column($grades, 'order'));
        $this->assertSame([null, null, null, '2099-06-01'], array_column($grades, 'exam_date'));
        $this->getJson('/api/v1/config')->assertJsonPath('exam.date', null); // Grade 12 has none
    }

    public function test_a_grade_is_shown_only_when_it_has_something_to_open(): void
    {
        $names = fn () => array_column($this->getJson('/api/v1/catalog')->assertOk()->json('grades'), 'name');
        $this->seed(DatabaseSeeder::class);
        $this->assertSame([], $names());

        $subject = fn (int $n) => Grade::where('name', "Grade $n")->sole()->subjects()->value('id');
        $exam = Exam::factory()->create(['subject_id' => $subject(8)]);
        Textbook::factory()->create(['subject_id' => $subject(9)]);
        $quiz = Quiz::factory()->create(['subject_id' => $subject(10)]); // not approved yet
        $this->assertSame(['Grade 9', 'Grade 8'], $names());
        $quiz->update(['status' => Quiz::APPROVED]);
        $this->assertSame(['Grade 10', 'Grade 9', 'Grade 8'], $names());

        app(Features::class)->set(['quizzes' => false]);
        $this->assertSame(['Grade 9', 'Grade 8'], $names());
        $exam->delete();
        $this->assertSame(['Grade 9'], $names());
    }

    public function test_a_chosen_grade_that_becomes_empty_falls_back_and_comes_back(): void
    {
        $this->travelTo($this->at('2026-12-16 10:00'));
        $eight = Grade::factory()->create(['name' => 'Grade 8', 'sort_order' => 8, 'exam_date' => '2027-01-06']);
        $nine = Grade::factory()->create(['name' => 'Grade 9', 'sort_order' => 9, 'exam_date' => '2027-01-10']);
        Grade::factory()->create(['exam_date' => '2027-01-20']); // Grade 12, empty
        $exam = Exam::factory()->create(['subject_id' => Subject::factory()->create(['grade_id' => $eight->id])->id]);
        Exam::factory()->create(['subject_id' => Subject::factory()->create(['grade_id' => $nine->id])->id]);

        // Until they pick, students are in the highest grade they can see, not in an empty Grade 12.
        $this->getJson('/api/v1/config')->assertJsonPath('exam.date', '2027-01-10');

        Sanctum::actingAs($user = $this->premium());
        $this->putJson('/api/v1/me/grade', ['grade_id' => $eight->id])->assertOk();
        $this->getJson('/api/v1/study-plan')->assertJsonPath('exam.date', '2027-01-06');
        $exam->delete();
        Sanctum::actingAs($user->fresh());
        $this->getJson('/api/v1/study-plan')->assertJsonPath('exam.date', '2027-01-10');
        $this->assertSame($eight->id, $user->fresh()->grade_id); // kept for when it has papers again
        Exam::factory()->create(['subject_id' => $exam->subject_id]);
        $this->getJson('/api/v1/study-plan')->assertJsonPath('exam.date', '2027-01-06');
    }

    public function test_a_student_saves_their_grade(): void
    {
        $grade = Grade::factory()->create();
        $hidden = Grade::factory()->create(['is_active' => false]);
        $this->putJson('/api/v1/me/grade', ['grade_id' => $grade->id])->assertUnauthorized();

        Sanctum::actingAs($user = User::factory()->student()->create());
        $this->putJson('/api/v1/me/grade', ['grade_id' => $grade->id])->assertOk()->assertJsonPath('user.grade_id', $grade->id);
        $this->getJson('/api/v1/me')->assertJsonPath('user.grade_id', $grade->id);
        foreach ([$hidden->id, 9999, null] as $bad) {
            $this->putJson('/api/v1/me/grade', ['grade_id' => $bad])->assertStatus(422);
        }
        $this->assertSame($grade->id, $user->fresh()->grade_id);
    }

    public function test_the_study_plan_and_countdown_follow_the_students_grade(): void
    {
        $this->travelTo($this->at('2026-12-16 10:00'));
        $eight = Grade::factory()->create(['name' => 'Grade 8', 'sort_order' => 8]);
        $twelve = Grade::factory()->create(['exam_date' => '2027-01-20']);
        [$quiz8, $quiz12] = array_map(fn ($g) => $this->quiz(['A'], [
            'subject_id' => Subject::factory()->create(['grade_id' => $g->id])->id,
        ]), [$eight, $twelve]);

        Sanctum::actingAs($user = $this->premium());
        $this->getJson('/api/v1/study-plan')->assertJsonPath('next_exam.quiz_id', $quiz12->id)->assertJsonPath('exam.days_left', 35);

        $this->attempt($user, $this->at('2026-12-15 10:00'), 0, 10, $quiz12->subject);
        $user->update(['grade_id' => $eight->id]);
        Sanctum::actingAs($user->fresh());
        $this->getJson('/api/v1/study-plan')->assertJsonPath('next_exam.quiz_id', $quiz8->id)->assertJsonPath('exam.date', null);
        $this->getJson('/api/v1/progress')->assertJsonPath('exam.date', null)
            ->assertJsonPath('quizzes_done', 0)->assertJsonPath('history', [])->assertJsonPath('subjects', [])
            ->assertJsonPath('streak.current', 1); // a streak is about studying every week, in any grade

        // Back to Grade 12 on the phone, before the account knows: its scores are there again.
        $this->getJson("/api/v1/progress?grade_id={$twelve->id}")->assertJsonPath('quizzes_done', 1)->assertJsonCount(1, 'subjects');
        $this->getJson("/api/v1/study-plan?grade_id={$twelve->id}")->assertJsonPath('next_exam.quiz_id', $quiz12->id)->assertJsonPath('week.3.answered', 10);
        $this->getJson('/api/v1/study-plan')->assertJsonPath('week.3.answered', 0);
        $this->getJson('/api/v1/progress?grade_id=9999')->assertJsonPath('quizzes_done', 0);
        $this->assertSame(2, Quiz::visible()->count());
    }
}
