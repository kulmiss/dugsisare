<?php

namespace Tests\Feature\Admin;

use App\Filament\Resources\Exams\Pages\CreateExam;
use App\Filament\Resources\Exams\Pages\ListExams;
use App\Filament\Resources\Grades\Pages\CreateGrade;
use App\Filament\Resources\Grades\Pages\EditGrade;
use App\Filament\Resources\Grades\Pages\ListGrades;
use App\Filament\Resources\Subjects\Pages\ListSubjects;
use App\Filament\Resources\Users\Pages\EditUser;
use App\Filament\Resources\Users\Pages\ListUsers;
use App\Filament\Support\SubjectFields;
use App\Models\Exam;
use App\Models\Grade;
use App\Models\Subject;
use App\Models\User;
use Database\Seeders\DatabaseSeeder;
use Livewire\Livewire;

class GradeAdminTest extends AdminTestCase
{
    public function test_admin_adds_a_grade_and_sets_its_exam_date(): void
    {
        Livewire::test(CreateGrade::class)->fillForm(['name' => 'Grade 7', 'sort_order' => 7])->call('create')->assertHasNoFormErrors();
        $grade = Grade::where('name', 'Grade 7')->sole();
        $this->assertTrue($grade->is_active);
        $this->assertNull($grade->exam_date);
        Livewire::test(CreateGrade::class)->fillForm(['name' => 'Grade 7'])->call('create')->assertHasFormErrors(['name']);

        Livewire::test(EditGrade::class, ['record' => $grade->id])->fillForm(['exam_date' => '2027-05-20'])->call('save')->assertHasNoFormErrors();
        $this->assertSame('2027-05-20', $grade->fresh()->exam_date->toDateString());
        Livewire::test(EditGrade::class, ['record' => $grade->id])->fillForm(['exam_date' => null])->call('save');
        $this->assertNull($grade->fresh()->exam_date);
    }

    public function test_a_grade_with_files_cannot_be_deleted_and_an_empty_one_can(): void
    {
        $full = Exam::factory()->create()->subject->grade;
        $empty = Subject::factory()->create(['grade_id' => Grade::factory()->create(['name' => 'Grade 8'])->id])->grade;

        Livewire::test(ListGrades::class)->assertTableActionHidden('delete', $full)->callTableAction('delete', $empty);
        Livewire::test(EditGrade::class, ['record' => $full->id])->assertActionHidden('delete');
        $this->assertSame([$full->id], Grade::pluck('id')->all());
        $this->assertSame(1, Subject::count());
    }

    public function test_the_list_says_which_grades_students_see(): void
    {
        $shown = Exam::factory()->create()->subject->grade;
        $empty = Grade::factory()->create(['name' => 'Grade 8']);
        $off = Grade::factory()->create(['name' => 'Grade 9', 'is_active' => false]);
        Livewire::test(ListGrades::class)
            ->assertCanSeeTableRecords([$shown, $empty, $off])
            ->assertTableColumnStateSet('students', 'Yes', $shown)
            ->assertTableColumnStateSet('students', 'No, it is empty', $empty)
            ->assertTableColumnStateSet('students', 'No, switched off', $off);
    }

    public function test_subjects_are_listed_under_their_grade_in_order(): void
    {
        $this->seed(DatabaseSeeder::class);
        $this->assertSame(['Grade 8', 'Grade 9', 'Grade 10', 'Grade 11', 'Grade 12'], array_keys(SubjectFields::options()));
        // Once picked, only this text is shown.
        $this->assertContains('Mathematics (Grade 8)', SubjectFields::options()['Grade 8']);
        $this->get('/admin/exams/create')->assertOk();

        $eight = Grade::where('name', 'Grade 8')->sole();
        $twelve = Grade::where('name', 'Grade 12')->sole();
        Livewire::test(CreateExam::class)->fillForm(['subject_id' => 999999])->call('create')->assertHasFormErrors(['subject_id']);
        Livewire::test(ListSubjects::class)
            ->assertCanSeeTableRecords($eight->subjects, inOrder: true)
            ->filterTable('grade', $twelve->id)
            ->assertCanSeeTableRecords($twelve->subjects, inOrder: true)->assertCanNotSeeTableRecords($eight->subjects);
    }

    public function test_exams_and_students_can_be_filtered_by_grade(): void
    {
        [$a, $b] = [Grade::factory()->create(['name' => 'Grade 8']), Grade::factory()->create()];
        [$ea, $eb] = array_map(fn ($g) => Exam::factory()->create(['subject_id' => Subject::factory()->create(['grade_id' => $g->id])->id]), [$a, $b]);
        Livewire::test(ListExams::class)->resetTableFilters()->filterTable('grade', $a->id)
            ->assertCanSeeTableRecords([$ea])->assertCanNotSeeTableRecords([$eb]);
        Livewire::test(ListExams::class)->resetTableFilters()->filterTable('subject', $eb->subject_id)
            ->assertCanSeeTableRecords([$eb])->assertCanNotSeeTableRecords([$ea]);

        [$ua, $ub] = array_map(fn ($g) => User::factory()->student()->create(['grade_id' => $g->id]), [$a, $b]);
        Livewire::test(ListUsers::class)->resetTableFilters()->filterTable('grade', $a->id)
            ->assertCanSeeTableRecords([$ua])->assertCanNotSeeTableRecords([$ub]);
    }

    public function test_students_show_their_region_and_can_be_filtered_by_it(): void
    {
        [$a, $b] = array_map(fn ($r) => User::factory()->student()->create(['region' => $r]), ['lower_juba', null]);
        Livewire::test(ListUsers::class)->resetTableFilters()
            ->assertTableColumnFormattedStateSet('region', 'Lower Juba', $a)
            ->filterTable('region', ['lower_juba'])
            ->assertCanSeeTableRecords([$a])->assertCanNotSeeTableRecords([$b]);
        Livewire::test(EditUser::class, ['record' => $a->id])->assertSchemaStateSet(['region' => 'Lower Juba']);
    }
}
