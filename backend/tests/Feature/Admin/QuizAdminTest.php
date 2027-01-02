<?php

namespace Tests\Feature\Admin;

use App\Filament\Resources\Quizzes\Pages\EditQuiz;
use App\Filament\Resources\Quizzes\Pages\ListQuizzes;
use App\Filament\Resources\Quizzes\RelationManagers\QuestionsRelationManager;
use App\Filament\Resources\Reports\Pages\ListReports;
use App\Models\QuestionReport;
use App\Models\Quiz;
use App\Models\QuizQuestion;
use App\Models\User;
use Filament\Actions\Testing\TestAction;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Route;
use Illuminate\Support\Facades\Storage;
use Livewire\Features\SupportTesting\Testable;
use Livewire\Livewire;

class QuizAdminTest extends AdminTestCase
{
    private function question(array $with = []): QuizQuestion
    {
        return Quiz::factory()->approved()->create()->questions()->create($with + [
            'number' => 1, 'prompt' => 'Solve $2x + 3 = 11$.', 'options' => ['$3$', '$4$', '$7$'], 'correct_index' => 1, 'steps' => ['Take 3 from both sides.'],
        ]);
    }

    private function questions(Quiz $quiz): Testable
    {
        return Livewire::test(QuestionsRelationManager::class, ['ownerRecord' => $quiz, 'pageClass' => EditQuiz::class]);
    }

    public function test_a_quiz_is_hidden_and_shown_again_from_the_list(): void
    {
        $quiz = Quiz::factory()->approved()->create();
        $old = Quiz::factory()->approved()->create(['exam_id' => null]);
        Livewire::test(ListQuizzes::class)->callTableAction('unapprove', $quiz)
            ->assertTableActionHidden('approve', $old)->assertSee('Old quiz, not an exam');
        $this->assertFalse(Quiz::visible()->exists());
        Livewire::test(ListQuizzes::class)->callTableAction('approve', $quiz);
        $this->assertTrue(Quiz::visible()->whereKey($quiz->id)->exists());
        $this->get('/admin/quizzes/create')->assertNotFound(); // quizzes come from exams
    }

    public function test_a_teacher_corrects_a_question_and_adds_a_picture(): void
    {
        $q = $this->question();
        $this->questions($q->quiz)->assertCanSeeTableRecords([$q])
            ->callTableAction('edit', $q, ['prompt' => 'Solve $2x + 5 = 11$.', 'correct_index' => 0, 'topic' => 'Equations',
                'image_path' => UploadedFile::fake()->image('q.png', 300, 200)])
            ->assertHasNoTableActionErrors();

        $q->refresh();
        $this->assertSame(['Solve $2x + 5 = 11$.', 0, 'Equations'], [$q->prompt, $q->correct_index, $q->topic]);
        $this->assertSame(['$3$', '$4$', '$7$'], $q->options); // a plain list of strings
        $this->assertSame(['Take 3 from both sides.'], $q->steps);
        $this->assertSame([300, 200], [$q->image_width, $q->image_height]);
        $this->get("/admin/question-image/$q->id")->assertOk();
        $this->actingAs(User::factory()->student()->create())->get("/admin/question-image/$q->id")->assertForbidden();

        $file = $q->image_path;
        $q->update(['image_path' => null]);
        Storage::disk('content')->assertMissing($file);
        $this->assertNull($q->image_sha256);
    }

    public function test_a_question_is_added_with_a_number_of_its_own(): void
    {
        $q = $this->question();
        $data = ['number' => 1, 'prompt' => 'Q', 'options' => [['text' => 'a'], ['text' => 'b']], 'correct_index' => 1];
        $this->questions($q->quiz)->callTableAction('create', data: $data)->assertHasTableActionErrors(['number']);
        $this->questions($q->quiz)->callTableAction('create', data: ['number' => 2, 'correct_index' => 3] + $data)->assertHasTableActionErrors(['correct_index']);
        $this->questions($q->quiz)->callTableAction('create', data: ['number' => 2, 'prompt' => 'It costs $5'] + $data)->assertHasTableActionErrors(['prompt']);
        $this->questions($q->quiz)->callTableAction('create', data: ['number' => 2] + $data)->assertHasNoTableActionErrors();
        $this->assertSame([1, 2], $q->quiz->questions()->pluck('number')->all());
    }

    /** Opens the question (B is right) and returns the page, the path of its options and their keys. */
    private function open(QuizQuestion $q): array
    {
        $page = $this->questions($q->quiz)->mountTableAction('edit', $q);

        return [$page, array_keys($page->get('mountedActions.0.data.options'))];
    }

    public function test_arabic_questions_are_typed_from_right_to_left(): void
    {
        [$page] = $this->open($this->question());
        // "auto" follows the letters typed: in the preview, the question, the options and the steps.
        $page->assertMountedActionModalSeeHtml('dir="auto"')->assertMountedActionModalSee('As students see it now');
        // A poem keeps its lines in the preview, as in the app.
        $this->assertStringContainsString('.dugsi-question p { white-space: pre-line; }', file_get_contents(public_path('css/admin-extra.css')));
    }

    public function test_moving_or_deleting_an_option_keeps_the_same_correct_answer(): void
    {
        foreach ([
            ['reorder', fn ($k) => ['items' => [$k[1], $k[0], $k[2]]], ['$4$', '$3$', '$7$'], 0],
            ['delete', fn ($k) => ['item' => $k[0]], ['$4$', '$7$'], 0],
            ['delete', fn ($k) => ['item' => $k[1]], null, null], // the right one is gone: the teacher must pick again
        ] as [$action, $arguments, $options, $correct]) {
            $q = $this->question();
            [$page, $keys] = $this->open($q);
            $page->callAction(TestAction::make($action)->schemaComponent('options')->arguments($arguments($keys)))->callMountedTableAction();
            $q->refresh();
            if ($options === null) {
                $page->assertHasTableActionErrors(['correct_index']);
                $this->assertCount(3, $q->options); // nothing was saved
            } else {
                $page->assertHasNoTableActionErrors();
                $this->assertSame([$options, $correct], [$q->options, $q->correct_index]);
            }
        }
    }

    public function test_reports_are_checked_corrected_and_marked_as_fixed(): void
    {
        $q = $this->question();
        $other = $this->question();
        foreach (User::factory()->student()->count(2)->create() as $u) {
            QuestionReport::add($q, 'answer', $u);
            QuestionReport::add($q, 'answer', $u); // the same student counts once
        }
        QuestionReport::add($other, 'unclear', $u);
        [$first, $second] = [QuestionReport::where('question_id', $q->id)->sole(), QuestionReport::where('question_id', $other->id)->sole()];
        $this->assertSame(2, $first->students);
        $this->get('/admin/reports')->assertOk()->assertSee('The answer is wrong');

        Livewire::test(ListReports::class)->assertCanSeeTableRecords([$first, $second], inOrder: true)
            ->callTableAction('correct', $first, ['correct_index' => 2])->assertHasNoTableActionErrors()
            ->assertCanNotSeeTableRecords([$first])
            ->callTableAction('fixed', $second)->assertCanNotSeeTableRecords([$second])
            ->set('activeTab', 'fixed')->assertCanSeeTableRecords([$first, $second]);
        $this->assertSame([2, ['$3$', '$4$', '$7$']], [$q->refresh()->correct_index, $q->options]);

        QuestionReport::add($q, 'answer', $u); // reported again after the correction
        $this->assertSame([1, null], [$first->refresh()->students, $first->fixed_at]);
    }

    /** "php artisan optimize" on the live server caches the routes, and a function as a route can break there. */
    public function test_our_own_routes_are_controllers(): void
    {
        $functions = collect(Route::getRoutes()->getRoutes())
            ->filter(fn ($route) => $route->getActionName() === 'Closure' && ! str_starts_with($route->uri(), 'livewire-'))
            ->map->uri()->values()->all();
        $this->assertSame([], array_values(array_diff($functions, ['up', 'storage/{path}'])));
    }

    public function test_the_logo_and_styles_have_an_address_that_changes_with_the_file(): void
    {
        $page = $this->get('/admin')->assertOk();
        foreach (['images/wordmark-light.svg', 'images/wordmark-dark.svg', 'images/app-icon.svg', 'css/admin-extra.css', 'js/admin-math.js'] as $file) {
            $page->assertSee("$file?v=".filemtime(public_path($file)), false);
        }
    }
}
