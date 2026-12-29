<?php

namespace Tests\Feature\Admin;

use App\Filament\Resources\Subjects\Pages\EditSubject;
use App\Filament\Resources\Textbooks\Pages\EditTextbook;
use App\Models\Subject;
use App\Models\Textbook;
use Illuminate\Support\Facades\Storage;
use Livewire\Livewire;

/** The "Order" box of subjects and textbooks. */
class ListOrderTest extends AdminTestCase
{
    public function test_an_empty_order_is_saved_as_zero(): void
    {
        $subject = Subject::factory()->create(['sort_order' => 3]);
        Livewire::test(EditSubject::class, ['record' => $subject->getRouteKey()])
            ->fillForm(['sort_order' => null])->call('save')->assertHasNoFormErrors();
        $this->assertSame(0, (int) $subject->refresh()->sort_order);

        Storage::disk('content')->put('textbooks/b.pdf', '%PDF-1.4');
        $book = Textbook::factory()->create(['file_path' => 'textbooks/b.pdf', 'sort_order' => 3]);
        Livewire::test(EditTextbook::class, ['record' => $book->getRouteKey()])
            ->fillForm(['sort_order' => null])->call('save')->assertHasNoFormErrors();
        $this->assertSame(0, (int) $book->refresh()->sort_order);
    }

    public function test_an_order_the_database_cannot_hold_is_refused_with_a_message(): void
    {
        $subject = Subject::factory()->create();
        foreach ([-1, 70000, 1.5] as $bad) {
            Livewire::test(EditSubject::class, ['record' => $subject->getRouteKey()])
                ->fillForm(['sort_order' => $bad])->call('save')->assertHasFormErrors(['sort_order']);
        }
    }
}
