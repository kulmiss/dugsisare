<?php

namespace App\Filament\Support;

use App\Support\Access;
use Filament\Forms\Components\Toggle;

/** Free or Premium for one exam, quiz, solution or book. Says so when the Features page decides for all of them. */
class PremiumToggle
{
    public static function make(string $name, string $section): Toggle
    {
        $all = fn () => app(Access::class)->all()[$section];

        return Toggle::make($name)->label('Premium')
            ->helperText(fn () => match ($all()) {
                Access::FREE => 'Not used now: the Features page makes all of these free.',
                Access::PREMIUM => 'Not used now: the Features page makes all of these Premium.',
                default => 'Off = free for everyone.',
            });
    }
}
