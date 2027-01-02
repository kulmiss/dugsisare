<?php

namespace Tests\Feature\Admin;

use App\Models\User;
use Filament\Facades\Filament;
use Filament\FontProviders\LocalFontProvider;
use Filament\Support\Colors\Color;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AdminLookTest extends TestCase
{
    use RefreshDatabase;

    public function test_buttons_use_the_deep_teal_not_a_bright_cyan(): void
    {
        $panel = Filament::getPanel('admin');
        $shade600 = Color::convertToHex($panel->getColors()['primary'][600]);
        $shade500 = Color::convertToHex($panel->getColors()['primary'][500]);

        // The brand teal #0B5F59 (colour conversion may round by 1).
        foreach ([[0x0B, 0x5F, 0x59], sscanf($shade500, '#%02x%02x%02x')] as $i => $c) {
            $rgb[$i] = $c;
        }
        foreach ([0, 1, 2] as $k) {
            $this->assertEqualsWithDelta($rgb[0][$k], $rgb[1][$k], 2);
        }
        // 600 (buttons) is a little darker than the brand teal, never lighter.
        [$r, $g, $b] = sscanf($shade600, '#%02x%02x%02x');
        $this->assertLessThanOrEqual(0x5F, $g);
    }

    public function test_no_outside_services_for_fonts_or_avatars(): void
    {
        $panel = Filament::getPanel('admin');
        $this->assertSame(LocalFontProvider::class, $panel->getFontProvider());

        $user = User::factory()->admin()->create(['name' => 'Owner Person']);
        $avatar = app($panel->getDefaultAvatarProvider())->get($user);
        $this->assertStringStartsWith('data:image/svg+xml', $avatar);
        $this->assertStringNotContainsString('ui-avatars.com', $avatar);
    }

    public function test_a_server_error_says_what_to_do(): void
    {
        $this->assertStringContainsString('App > Update', Filament::getPanel('admin')->getErrorNotifications()[500]['body']);
    }

    public function test_font_does_not_turn_2x_into_a_times_sign(): void
    {
        // Plus Jakarta Sans swaps an "x" between digits for "×", which changes maths.
        $css = file_get_contents(public_path('css/admin-font.css'));
        $this->assertMatchesRegularExpression('/font-feature-settings:\s*"calt"\s+0/', $css);
    }
}
