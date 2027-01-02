<?php

namespace Tests\Feature\Admin;

use App\Models\Exam;
use App\Models\Quiz;
use App\Models\Textbook;
use App\Models\User;

/** Every admin page opens without errors (light smoke test of the real HTTP pages). */
class AdminPagesRenderTest extends AdminTestCase
{
    public function test_all_admin_pages_open(): void
    {
        $exam = Exam::factory()->create();
        $book = Textbook::factory()->create();
        $quiz = Quiz::factory()->create();
        $student = User::factory()->student()->create();

        foreach ([
            '/admin', '/admin/grades', '/admin/grades/create', "/admin/grades/{$exam->subject->grade_id}/edit",
            '/admin/subjects', '/admin/subjects/create',
            '/admin/exams', '/admin/exams/create', "/admin/exams/{$exam->id}/edit",
            '/admin/textbooks', '/admin/textbooks/create', "/admin/textbooks/{$book->id}/edit",
            '/admin/quizzes', '/admin/reports', "/admin/quizzes/{$quiz->id}/edit",
            '/admin/users', "/admin/users/{$student->id}/edit",
            '/admin/bulk-upload', '/admin/app-settings', '/admin/send-notification', '/admin/features', '/admin/invite-friends', '/admin/update',
        ] as $url) {
            $this->get($url)->assertOk();
        }
    }

    public function test_admin_cannot_open_the_admin_account_as_a_student(): void
    {
        $this->get("/admin/users/{$this->admin->id}/edit")->assertNotFound();
    }
}
