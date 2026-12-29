<?php

namespace Tests\Feature\Api;

use App\Models\Grade;
use App\Models\Quiz;
use App\Models\Subject;
use App\Models\User;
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
        Grade::where('name', 'Grade 9')->update(['is_active' => false]);
        Grade::where('name', 'Grade 8')->update(['exam_date' => '2099-06-01']);

        $grades = $this->getJson('/api/v1/catalog')->assertOk()->json('grades');
        $this->assertSame(['Grade 12', 'Grade 11', 'Grade 10', 'Grade 8'], array_column($grades, 'name'));
        $this->assertSame([12, 11, 10, 8], array_column($grades, 'order'));
        $this->assertSame([null, null, null, '2099-06-01'], array_column($grades, 'exam_date'));
        $this->getJson('/api/v1/config')->assertJsonPath('exam.date', null); // Grade 12 has none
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
        $this->getJson('/api/v1/study-plan')->assertJsonPath('next_quiz.id', $quiz12->id)->assertJsonPath('exam.days_left', 35);

        $this->attempt($user, $this->at('2026-12-15 10:00'), 0, 10, $quiz12->subject);
        $user->update(['grade_id' => $eight->id]);
        Sanctum::actingAs($user->fresh());
        $this->getJson('/api/v1/study-plan')->assertJsonPath('next_quiz.id', $quiz8->id)->assertJsonPath('exam.date', null);
        $this->getJson('/api/v1/progress')->assertJsonPath('exam.date', null)
            ->assertJsonPath('quizzes_done', 0)->assertJsonPath('history', [])->assertJsonPath('subjects', [])
            ->assertJsonPath('streak.current', 1); // a streak is about studying every week, in any grade

        // Back to Grade 12 on the phone, before the account knows: its scores are there again.
        $this->getJson("/api/v1/progress?grade_id={$twelve->id}")->assertJsonPath('quizzes_done', 1)->assertJsonCount(1, 'subjects');
        $this->getJson("/api/v1/study-plan?grade_id={$twelve->id}")->assertJsonPath('next_quiz.id', $quiz12->id)->assertJsonPath('week.3.answered', 10);
        $this->getJson('/api/v1/study-plan')->assertJsonPath('week.3.answered', 0);
        $this->getJson('/api/v1/progress?grade_id=9999')->assertJsonPath('quizzes_done', 0);
        $this->assertSame(2, Quiz::visible()->count());
    }
}
