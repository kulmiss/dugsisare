<?php

namespace App\Filament\Resources\Users\Schemas;

use App\Models\User;
use App\Services\Progress\ProgressService;
use App\Support\Regions;
use Carbon\CarbonImmutable;
use Filament\Forms\Components\TextInput;
use Filament\Infolists\Components\TextEntry;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Schema;

class UserForm
{
    public static function configure(Schema $schema): Schema
    {
        return $schema->components([
            Section::make('Student')->columns(2)->schema([
                TextInput::make('name')->disabled()->dehydrated(false),
                TextInput::make('email')->disabled()->dehydrated(false),
                TextInput::make('grade')->formatStateUsing(fn (?User $record) => $record?->grade?->name)->disabled()->dehydrated(false)->placeholder('Not picked yet'),
                TextInput::make('region')->formatStateUsing(fn (?User $record) => Regions::name($record?->region))->disabled()->dehydrated(false)->placeholder('Not picked yet'),
                TextInput::make('last_seen_at')->label('Last seen')->formatStateUsing(fn (?User $record) => self::when($record?->last_seen_at))->disabled()->dehydrated(false),
                TextInput::make('premium_until')->label('Premium until')->formatStateUsing(fn (?User $record) => self::when($record?->premium_until))->disabled()->dehydrated(false)->placeholder('Free'),
                TextInput::make('banned_at')->label('Banned')->formatStateUsing(fn (?User $record) => self::when($record?->banned_at))->disabled()->dehydrated(false)->placeholder('No'),
            ]),
            Section::make('Progress')->columns(4)->schema([
                TextEntry::make('progress_average')->label('Average score')
                    ->state(fn (?User $record) => self::summary($record)['average']),
                TextEntry::make('progress_quizzes')->label('Quizzes done')
                    ->state(fn (?User $record) => self::summary($record)['quizzes']),
                TextEntry::make('progress_streak')->label('Weekly streak')
                    ->state(fn (?User $record) => self::summary($record)['streak']),
                TextEntry::make('progress_weak')->label('Weak subjects')
                    ->state(fn (?User $record) => self::summary($record)['weak']),
            ]),
        ]);
    }

    /** "14 Dec 2026 13:00", Somalia time. */
    private static function when(?\DateTimeInterface $t): ?string
    {
        return $t ? CarbonImmutable::instance($t)->setTimezone(config('dugsi.timezone'))->format('d M Y H:i') : null;
    }

    /** One summary per loaded record (the four fields share it). */
    private static ?\WeakMap $cache = null;

    /** @return array{average:string,quizzes:string,streak:string,weak:string} */
    public static function summary(?User $user): array
    {
        if (! $user) {
            return ['average' => '-', 'quizzes' => '0', 'streak' => '-', 'weak' => '-'];
        }

        self::$cache ??= new \WeakMap;

        return self::$cache[$user] ??= (function () use ($user) {
            $p = app(ProgressService::class);
            $totals = $user->quizAttempts()->selectRaw('count(*) as n, coalesce(sum(correct),0) as c, coalesce(sum(total),0) as t')->first();
            $streak = $p->streak($user);
            $weak = collect($p->subjects($user))->filter(fn ($s) => $s['average_percent'] < ProgressService::WEAK_BELOW || $s['weak_count'] > 0)
                ->pluck('name')->filter()->implode(', ');

            return [
                'average' => $totals->t > 0 ? round($totals->c * 100 / $totals->t).'%' : '-',
                'quizzes' => (string) $totals->n,
                'streak' => $streak['current'].' wk (best '.$streak['best'].')',
                'weak' => $weak !== '' ? $weak : 'None',
            ];
        })();
    }
}
