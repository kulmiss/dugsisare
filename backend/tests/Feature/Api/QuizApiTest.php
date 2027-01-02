<?php

namespace Tests\Feature\Api;

use App\Models\Exam;
use App\Models\QuestionReport;
use App\Models\Quiz;
use App\Models\QuizAttempt;
use App\Models\QuizQuestion;
use App\Models\Subject;
use App\Models\User;
use App\Support\Access;
use App\Support\Features;
use App\Support\Settings;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class QuizApiTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('content');
    }

    /** A live exam quiz with $n questions; the right answer is always the second option. */
    private function quiz(array $attrs = [], int $n = 1, string $topic = 'Algebra'): Quiz
    {
        $q = Quiz::factory()->approved()->create($attrs + ['title' => 'Physics 2025', 'time_limit_minutes' => 120]);
        foreach (range(1, $n) as $i) {
            $q->questions()->create(['number' => $i, 'topic' => $topic, 'prompt' => "What is \$$i + 2\$?", 'options' => ['3', '4'], 'correct_index' => 1, 'steps' => ['Count.']]);
        }

        return $q;
    }

    private function picture(QuizQuestion $q): QuizQuestion
    {
        $img = imagecreatetruecolor(30, 20);
        ob_start();
        imagepng($img);
        Storage::disk('content')->put("questions/$q->id.png", ob_get_clean());
        $q->update(['image_path' => "questions/$q->id.png"]);

        return $q;
    }

    private function signIn(bool $premium = false): User
    {
        $user = User::factory()->student()->create(['premium_until' => $premium ? now()->addMonth() : null]);
        Sanctum::actingAs($user);

        return $user;
    }

    /** @param array<int,?int> $answers question id => chosen */
    private function attempt(string $mode, array $answers, array $with): TestResponse
    {
        return $this->postJson('/api/v1/attempts', $with + ['client_id' => (string) Str::uuid(), 'mode' => $mode,
            'answers' => array_map(fn ($id, $c) => ['question_id' => $id, 'chosen' => $c], array_keys($answers), $answers)]);
    }

    public function test_signed_in_student_gets_a_live_quiz_with_answers_for_offline_use(): void
    {
        $this->signIn();
        $quiz = $this->quiz();
        $q = $this->picture($quiz->questions()->sole());
        $res = $this->getJson("/api/v1/quizzes/$quiz->id")->assertOk()
            ->assertJsonPath('title', 'Physics 2025')
            ->assertJsonPath('time_limit_minutes', 120)
            ->assertJsonPath('questions.0.number', 1)
            ->assertJsonPath('questions.0.topic', 'Algebra')
            ->assertJsonPath('questions.0.options', ['3', '4'])
            ->assertJsonPath('questions.0.correct_index', 1)
            ->assertJsonPath('questions.0.steps', ['Count.'])
            ->assertJsonPath('questions.0.image.width', 30)
            ->assertJsonPath('questions.0.image.sha256', $q->image_sha256)
            ->assertJsonMissingPath('questions.0.source');
        $this->get('/api/v1'.$res->json('questions.0.image.path'))->assertOk()->assertHeader('X-Content-SHA256', $q->image_sha256);
        $this->getJson("/api/v1/quizzes/$quiz->id", ['If-None-Match' => $res->headers->get('ETag')])->assertStatus(304);
    }

    public function test_hidden_quizzes_and_those_without_an_exam_are_not_found(): void
    {
        $this->signIn();
        $this->getJson('/api/v1/quizzes/'.$this->quiz(['status' => Quiz::NEEDS_REVIEW])->id)->assertNotFound();
        $this->getJson('/api/v1/quizzes/'.$this->quiz(['exam_id' => null])->id)->assertNotFound();
    }

    public function test_premium_quiz_needs_premium_unless_the_section_is_free(): void
    {
        $this->signIn();
        $paid = $this->quiz(['is_premium' => true]);
        $free = $this->quiz();
        $this->getJson("/api/v1/quizzes/$paid->id")->assertStatus(402);
        app(Access::class)->set(['quizzes' => 'free']);
        $this->getJson("/api/v1/quizzes/$paid->id")->assertOk();
        app(Access::class)->set(['quizzes' => 'premium']);
        $this->getJson("/api/v1/quizzes/$free->id")->assertStatus(402);
    }

    public function test_the_first_questions_of_a_premium_quiz_can_be_tried_and_the_rest_never_leave_the_server(): void
    {
        $this->signIn();
        app(Settings::class)->set(['free_questions' => 2]);
        $quiz = $this->quiz(['is_premium' => true], 5);
        $pictures = $quiz->questions()->get()->map(fn ($q) => $this->picture($q));

        $res = $this->getJson("/api/v1/quizzes/$quiz->id/trial")->assertOk()->assertJsonPath('total', 5)->assertJsonCount(2, 'questions');
        $this->assertStringNotContainsString('$3 + 2$', $res->getContent());
        $image = fn (int $i) => $this->get("/api/v1/quizzes/$quiz->id/questions/{$pictures[$i]->id}/image", ['Accept' => 'application/json']);
        $image(1)->assertOk();
        $image(2)->assertStatus(402);

        app(Settings::class)->set(['free_questions' => 0]);
        $this->getJson("/api/v1/quizzes/$quiz->id/trial")->assertStatus(402);
        $image(0)->assertStatus(402);

        // A try is not a finished quiz.
        $this->attempt('practice', [$pictures[0]->id => 1], ['quiz_id' => $quiz->id])->assertStatus(402);
    }

    public function test_my_mistakes_are_the_questions_whose_last_answer_was_wrong(): void
    {
        $user = $this->signIn(premium: true);
        $quiz = $this->quiz([], 3);
        [$a, $b, $c] = $quiz->questions()->pluck('id')->all();
        $subject = ['subject_id' => $quiz->subject_id];
        $mistakes = fn () => $this->getJson("/api/v1/subjects/$quiz->subject_id/mistakes")->assertOk()->json('question_ids');

        $this->travel(-2)->hours();
        $this->attempt('practice', [$a => 0, $b => 0, $c => 1], ['quiz_id' => $quiz->id])->assertCreated();
        $this->assertEqualsCanonicalizing([$a, $b], $mistakes());
        $this->travelBack();
        $this->attempt('mistakes', [$a => 1, $b => 0], $subject)->assertCreated();
        $this->assertSame('My mistakes', QuizAttempt::latest('id')->value('quiz_title'));
        $this->assertSame([$b], $mistakes());

        // Only questions the student can open, and only for who has this section.
        $quiz->update(['is_premium' => true]);
        $user->update(['premium_until' => now()->subDay()]);
        $this->signInAs($user);
        $this->getJson("/api/v1/subjects/$quiz->subject_id/mistakes")->assertStatus(402);
        app(Access::class)->set(['mistakes' => 'free']);
        $this->assertSame([], $mistakes());
        app(Features::class)->set(['mistakes' => false]);
        $this->getJson("/api/v1/subjects/$quiz->subject_id/mistakes")->assertStatus(403);
    }

    private function signInAs(User $user): void
    {
        Sanctum::actingAs($user->fresh());
    }

    public function test_practise_by_topic_takes_questions_from_every_exam_of_the_subject(): void
    {
        $user = $this->signIn(premium: true);
        $subject = Subject::factory()->create();
        $one = $this->quiz(['subject_id' => $subject->id], topic: 'Waves')->questions()->sole();
        $two = $this->quiz(['subject_id' => $subject->id, 'is_premium' => true], topic: 'Waves')->questions()->sole();
        $elsewhere = $this->quiz(topic: 'Waves')->questions()->sole();

        $this->attempt('topic', [$one->id => 1, $two->id => 0, $elsewhere->id => 1], ['subject_id' => $subject->id])->assertCreated()
            ->assertJsonPath('attempt.total', 2)->assertJsonPath('attempt.correct', 1);
        $this->assertSame('Waves', QuizAttempt::sole()->quiz_title);

        // It counts for the topics and the streak, but it is not a finished exam.
        $this->getJson('/api/v1/progress')->assertJsonPath('quizzes_done', 0)->assertJsonPath('streak.current', 1);

        $user->update(['premium_until' => null]);
        $this->signInAs($user);
        $this->attempt('topic', [$one->id => 1], ['subject_id' => $subject->id])->assertStatus(402);
        app(Access::class)->set(['topics' => 'free']);
        $this->attempt('topic', [$one->id => 1, $two->id => 1], ['subject_id' => $subject->id])->assertCreated()->assertJsonPath('attempt.total', 1);
        $this->attempt('topic', [$one->id => 1], [])->assertStatus(422);
        $this->attempt('practice', [$one->id => 1], [])->assertStatus(422);
        $this->assertSame(2, QuizAttempt::count());
    }

    public function test_a_mixed_exam_takes_questions_from_several_years_and_counts_as_an_exam(): void
    {
        $user = $this->signIn(premium: true);
        $subject = Subject::factory()->create();
        $one = $this->quiz(['subject_id' => $subject->id])->questions()->sole();
        $paid = $this->quiz(['subject_id' => $subject->id, 'is_premium' => true])->questions()->sole();
        $elsewhere = $this->quiz()->questions()->sole();
        $with = ['subject_id' => $subject->id];

        $this->attempt('mixed', [$one->id => 1, $paid->id => null, $elsewhere->id => 1], $with)->assertCreated()
            ->assertJsonPath('attempt.total', 2)->assertJsonPath('attempt.correct', 1);
        $this->assertSame(['Mixed exam', null, 1], [QuizAttempt::sole()->quiz_title, QuizAttempt::sole()->quiz_id, QuizAttempt::sole()->answered]);
        $this->getJson("/api/v1/progress?grade_id=$subject->grade_id")->assertJsonPath('quizzes_done', 1)->assertJsonPath('average_percent', 50)
            ->assertJsonPath('history.0.quiz_title', 'Mixed exam')->assertJsonPath('subjects.0.quizzes_done', 1);
        // What was wrong or left open is in My mistakes.
        $this->getJson("/api/v1/subjects/$subject->id/mistakes")->assertJsonPath('question_ids', [$paid->id]);

        $user->update(['premium_until' => null]);
        $this->signInAs($user);
        $this->attempt('mixed', [$one->id => 1], $with)->assertStatus(402);
        // Free for everyone: still no questions of a Premium exam.
        app(Access::class)->set(['mixed_exam' => 'free']);
        $this->attempt('mixed', [$one->id => 1, $paid->id => 1], $with)->assertCreated()->assertJsonPath('attempt.total', 1);
        $this->attempt('mixed', [$paid->id => 1], $with)->assertStatus(422);
        $this->attempt('mixed', [$one->id => 1], [])->assertStatus(422);
    }

    public function test_a_subject_is_downloaded_for_offline_by_who_may(): void
    {
        $user = $this->signIn(premium: true);
        $quiz = $this->quiz(['is_premium' => true]);
        $free = $this->quiz(['subject_id' => $quiz->subject_id]);
        $url = "/api/v1/subjects/$quiz->subject_id/offline";
        $this->assertEqualsCanonicalizing([$quiz->id, $free->id], $this->getJson($url)->assertOk()->json('quiz_ids'));
        $user->update(['premium_until' => null]);
        $this->signInAs($user);
        $this->getJson($url)->assertStatus(402);
        app(Access::class)->set(['offline_quizzes' => 'free']);
        $this->getJson($url)->assertOk()->assertJsonPath('quiz_ids', [$free->id]);
    }

    public function test_a_student_reports_a_mistake(): void
    {
        $this->signIn();
        $id = $this->quiz()->questions()->value('id');
        $this->postJson("/api/v1/questions/$id/reports", ['reason' => 'answer'])->assertNoContent();
        $this->postJson("/api/v1/questions/$id/reports", ['reason' => 'answer'])->assertNoContent();
        $this->postJson("/api/v1/questions/$id/reports", ['reason' => 'rude'])->assertStatus(422);
        $this->postJson('/api/v1/questions/999/reports', ['reason' => 'answer'])->assertNotFound();
        $this->assertSame(1, QuestionReport::sole()->students);
    }

    public function test_progress_and_study_plan_follow_their_free_or_premium(): void
    {
        $this->signIn();
        $this->quiz();
        $this->getJson('/api/v1/study-plan')->assertStatus(402);
        $this->getJson('/api/v1/progress')->assertOk()->assertJsonMissingPath('locked');
        app(Access::class)->set(['study_plan' => 'free', 'progress' => 'premium']);
        $this->getJson('/api/v1/study-plan')->assertOk();
        $this->getJson('/api/v1/progress')->assertOk()->assertJsonPath('locked', true)->assertJsonPath('subjects', [])->assertJsonStructure(['streak']);
    }

    public function test_deleting_an_exam_takes_its_quiz_and_pictures_along(): void
    {
        $quiz = $this->quiz();
        $q = $this->picture($quiz->questions()->sole());
        Exam::findOrFail($quiz->exam_id)->delete();
        $this->assertSame(0, Quiz::count() + QuizQuestion::count());
        Storage::disk('content')->assertMissing($q->image_path);
    }

    public function test_guest_must_sign_in(): void
    {
        $quiz = $this->quiz();
        foreach (["quizzes/$quiz->id", "quizzes/$quiz->id/trial", "subjects/$quiz->subject_id/mistakes", "subjects/$quiz->subject_id/offline"] as $path) {
            $this->getJson("/api/v1/$path")->assertUnauthorized();
        }
    }

    public function test_a_number_too_big_for_the_database_is_not_found(): void
    {
        $this->signIn();
        $id = str_repeat('9', 24);
        foreach (["quizzes/$id", "files/exam/$id", "payments/$id"] as $path) {
            $this->getJson("/api/v1/$path")->assertNotFound();
        }
    }
}
