<?php

namespace Tests\Feature\Admin;

use App\Filament\Resources\Quizzes\Pages\CreateQuiz;
use App\Filament\Resources\Quizzes\Pages\EditQuiz;
use App\Filament\Resources\Quizzes\Pages\ListQuizzes;
use App\Models\Quiz;
use App\Models\Subject;
use Filament\Actions\Testing\TestAction;
use Livewire\Livewire;

class QuizAdminTest extends AdminTestCase
{
    public function test_new_quiz_needs_review_and_is_hidden_until_approved(): void
    {
        $subject = Subject::factory()->create();
        Livewire::test(CreateQuiz::class)
            ->fillForm([
                'subject_id' => $subject->id,
                'title' => 'Algebra quick check',
                'time_limit_minutes' => 5,
                'questions' => [[
                    'prompt' => 'Solve for x: 2x + 3 = 11',
                    'options' => [['text' => 'x = 3'], ['text' => 'x = 4'], ['text' => 'x = 7'], ['text' => 'x = 8']],
                    'correct_index' => 1,
                    'explanation' => 'Take 3 from both sides: 2x = 8, so x = 4.',
                    'source' => 'Worked by hand',
                ]],
            ])
            ->call('create')
            ->assertHasNoFormErrors();

        $quiz = Quiz::sole();
        $this->assertSame(Quiz::NEEDS_REVIEW, $quiz->status);
        $this->assertSame(1, $quiz->questions()->count());
        // The form state is items; the database keeps a plain list of strings.
        $this->assertSame(['x = 3', 'x = 4', 'x = 7', 'x = 8'], $quiz->questions()->first()->options);
        $this->assertFalse(Quiz::visible()->exists());
    }

    public function test_approve_action_makes_the_quiz_visible(): void
    {
        $quiz = Quiz::factory()->create(['status' => Quiz::NEEDS_REVIEW]);
        Livewire::test(ListQuizzes::class)->callTableAction('approve', $quiz);
        $this->assertSame(Quiz::APPROVED, $quiz->refresh()->status);
        $this->assertTrue(Quiz::visible()->whereKey($quiz->id)->exists());
    }

    public function test_question_needs_at_least_two_options_and_a_valid_answer(): void
    {
        $subject = Subject::factory()->create();
        Livewire::test(CreateQuiz::class)
            ->fillForm([
                'subject_id' => $subject->id,
                'title' => 'Bad',
                'questions' => [['prompt' => 'Q?', 'options' => [['text' => 'only one']], 'correct_index' => 3]],
            ])
            ->call('create')
            ->assertHasFormErrors();
        $this->assertSame(0, Quiz::count());
    }

    /** Opens a saved question (B is right) and returns the page, the question path and its options. */
    private function editQuestion(): array
    {
        $quiz = Quiz::factory()->create();
        $quiz->questions()->delete();
        $quiz->questions()->create(['prompt' => '2x + 3 = 11', 'options' => ['x = 3', 'x = 4', 'x = 7'], 'correct_index' => 1, 'sort_order' => 1]);
        $page = Livewire::test(EditQuiz::class, ['record' => $quiz->id]);
        $item = array_key_first($page->get('data.questions'));

        return [$quiz, $page, "questions.$item.options", array_keys($page->get("data.questions.$item.options"))];
    }

    public function test_arabic_questions_are_typed_from_right_to_left(): void
    {
        [, $page] = $this->editQuestion();
        // The question, its explanation and the three options. "auto" follows the letters typed.
        $this->assertSame(5, substr_count($page->html(), 'dir="auto"'));
    }

    public function test_moving_an_option_keeps_the_same_correct_answer(): void
    {
        [$quiz, $page, $path, $keys] = $this->editQuestion();
        $page->callAction(TestAction::make('reorder')->schemaComponent($path)->arguments(['items' => [$keys[1], $keys[0], $keys[2]]]))
            ->call('save')->assertHasNoFormErrors();

        $q = $quiz->questions()->sole();
        $this->assertSame(['x = 4', 'x = 3', 'x = 7'], $q->options);
        $this->assertSame(0, $q->correct_index);
    }

    public function test_deleting_an_option_keeps_the_same_correct_answer(): void
    {
        [$quiz, $page, $path, $keys] = $this->editQuestion();
        $page->callAction(TestAction::make('delete')->schemaComponent($path)->arguments(['item' => $keys[0]]))
            ->call('save')->assertHasNoFormErrors();

        $q = $quiz->questions()->sole();
        $this->assertSame(['x = 4', 'x = 7'], $q->options);
        $this->assertSame(0, $q->correct_index);
    }

    public function test_deleting_the_correct_option_asks_for_the_answer_again(): void
    {
        [$quiz, $page, $path, $keys] = $this->editQuestion();
        $page->callAction(TestAction::make('delete')->schemaComponent($path)->arguments(['item' => $keys[1]]))
            ->call('save')->assertHasFormErrors();

        $this->assertSame(1, $quiz->questions()->sole()->correct_index); // nothing was saved
        $this->assertCount(3, $quiz->questions()->sole()->options);
    }
}
