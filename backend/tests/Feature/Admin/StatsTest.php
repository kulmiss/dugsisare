<?php

namespace Tests\Feature\Admin;

use App\Filament\Pages\Dashboard;
use App\Models\Exam;
use App\Models\Subject;
use App\Models\Textbook;
use App\Models\User;
use App\Support\Stats;
use Livewire\Livewire;

class StatsTest extends AdminTestCase
{
    public function test_top_downloads_mixes_exams_and_books_and_keeps_ten(): void
    {
        $s = Subject::factory()->create(['name' => 'Physics']);
        foreach (range(1, 8) as $i) {
            Exam::factory()->for($s)->create(['year' => 2010 + $i, 'paper' => 1, 'download_count' => $i * 10]);
        }
        foreach (range(1, 5) as $i) {
            Textbook::factory()->for($s)->create(['title' => "Book $i", 'download_count' => $i * 15]);
        }

        $top = app(Stats::class)->topDownloads();

        $this->assertCount(10, $top);
        $this->assertSame(80, $top[0]['downloads']);
        $this->assertSame('Physics 2018 Paper 1 · Grade 12', $top[0]['title']);
        $this->assertSame(75, $top[1]['downloads']);
        $this->assertSame('Book 5 · Grade 12', $top[1]['title']);
    }

    public function test_dashboard_loads_with_counts(): void
    {
        User::factory()->count(3)->create();
        Livewire::test(Dashboard::class)->assertOk();
        $this->assertSame(3, app(Stats::class)->summary()['students']);
    }
}
