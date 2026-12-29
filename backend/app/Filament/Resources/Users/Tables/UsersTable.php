<?php

namespace App\Filament\Resources\Users\Tables;

use App\Filament\Resources\Grades\RelationManagers\StudentsRelationManager;
use App\Filament\Resources\Users\UserResource;
use App\Filament\Support\CsvExport;
use App\Filament\Support\DateRangeFilter;
use App\Models\Grade;
use App\Models\User;
use App\Support\Regions;
use Filament\Actions\BulkAction;
use Filament\Actions\BulkActionGroup;
use Filament\Actions\EditAction;
use Filament\Notifications\Notification;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Filters\TernaryFilter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Collection;

class UsersTable
{
    public static function configure(Table $table): Table
    {
        return $table
            ->defaultSort('created_at', 'desc')
            ->striped()
            ->paginated([25, 50, 100])
            ->persistFiltersInSession()
            ->modifyQueryUsing(fn ($query) => $query->with('grade')->withSum('quizAttempts', 'correct')->withSum('quizAttempts', 'total'))
            ->columns([
                TextColumn::make('name')->searchable()->sortable(),
                TextColumn::make('email')->searchable()->copyable(),
                TextColumn::make('grade.name')->label('Grade')->placeholder('-')->hiddenOn(StudentsRelationManager::class),
                TextColumn::make('region')->formatStateUsing(fn (string $state) => Regions::name($state))->placeholder('-')->sortable(),
                TextColumn::make('devices_count')->counts('devices')->label('Phones')->sortable()->toggleable(isToggledHiddenByDefault: true),
                TextColumn::make('quiz_attempts_count')->counts('quizAttempts')->label('Quizzes')->sortable(),
                TextColumn::make('average_score')->label('Avg score')
                    ->getStateUsing(fn ($record) => self::averageScore($record))
                    ->placeholder('-'),
                TextColumn::make('premium_until')->label('Premium until')->dateTime('d M Y')->placeholder('Free')->sortable(),
                TextColumn::make('last_seen_at')->label('Last seen')->since()->sortable(),
                TextColumn::make('status')->badge()
                    ->getStateUsing(fn ($record) => $record->isBanned() ? 'Banned' : 'Active')
                    ->color(fn (string $state) => $state === 'Banned' ? 'danger' : 'success'),
                TextColumn::make('created_at')->label('Joined')->dateTime('d M Y')->sortable(),
            ])
            ->filters([
                SelectFilter::make('grade')->attribute('grade_id')->options(fn () => Grade::orderBy('sort_order')->pluck('name', 'id')->all())
                    ->hiddenOn(StudentsRelationManager::class),
                SelectFilter::make('region')->options(Regions::ALL)->multiple(),
                TernaryFilter::make('premium')->label('Premium')
                    ->trueLabel('Premium now')->falseLabel('Free')
                    ->queries(
                        true: fn (Builder $query) => $query->where('premium_until', '>', now()),
                        false: fn (Builder $query) => $query->where(fn (Builder $w) => $w->whereNull('premium_until')->orWhere('premium_until', '<=', now())),
                    ),
                TernaryFilter::make('banned_at')->label('Banned')->nullable(),
                TernaryFilter::make('active')->label('Active in the last 7 days')
                    ->queries(
                        true: fn (Builder $query) => $query->where('last_seen_at', '>=', now()->subDays(7)),
                        false: fn (Builder $query) => $query->where(fn (Builder $w) => $w->whereNull('last_seen_at')->orWhere('last_seen_at', '<', now()->subDays(7))),
                    ),
                TernaryFilter::make('quizzes')->label('Has done a quiz')
                    ->queries(
                        true: fn (Builder $query) => $query->has('quizAttempts'),
                        false: fn (Builder $query) => $query->doesntHave('quizAttempts'),
                    ),
                DateRangeFilter::make('created_at', 'Joined'),
            ])
            ->headerActions([
                CsvExport::action('students', [
                    'Name' => fn (User $u) => $u->name,
                    'Email' => fn (User $u) => $u->email,
                    'Joined' => fn (User $u) => $u->created_at,
                    'Last seen' => fn (User $u) => $u->last_seen_at,
                    'Premium until' => fn (User $u) => $u->premium_until,
                    'Quizzes' => fn (User $u) => $u->quiz_attempts_count ?? $u->quizAttempts()->count(),
                    'Avg score %' => fn (User $u) => self::averageScore($u, withSign: false),
                    'Banned' => fn (User $u) => $u->isBanned(),
                    'Grade' => fn (User $u) => $u->grade?->name,
                    'Region' => fn (User $u) => Regions::name($u->region),
                ]),
            ])
            ->recordActions([EditAction::make()->label('Open'), ...UserResource::banActions()])
            ->toolbarActions([
                BulkActionGroup::make([
                    BulkAction::make('banSelected')->label('Ban')->icon('heroicon-o-no-symbol')->color('danger')
                        ->requiresConfirmation()
                        ->modalDescription('These students are signed out on every phone and cannot sign in again.')
                        ->action(function (Collection $records) {
                            $n = 0;
                            foreach ($records as $u) {
                                if (! $u->isBanned() && ! $u->is_admin) {
                                    $u->forceFill(['banned_at' => now()])->save();
                                    $u->signOutEverywhere();
                                    $n++;
                                }
                            }
                            Notification::make()->success()->title($n.' banned')->send();
                        })
                        ->deselectRecordsAfterCompletion(),
                    BulkAction::make('unbanSelected')->label('Unban')->icon('heroicon-o-check-circle')->color('gray')
                        ->requiresConfirmation()
                        ->action(function (Collection $records) {
                            $n = 0;
                            foreach ($records as $u) {
                                if ($u->isBanned()) {
                                    $u->forceFill(['banned_at' => null])->save();
                                    $n++;
                                }
                            }
                            Notification::make()->success()->title($n.' unbanned')->send();
                        })
                        ->deselectRecordsAfterCompletion(),
                ]),
            ]);
    }

    /** Correct answers out of all answers, from the sums the table query loads. */
    public static function averageScore(User $u, bool $withSign = true): ?string
    {
        if (! ($u->quiz_attempts_sum_total > 0)) {
            return null;
        }
        $pct = (string) round($u->quiz_attempts_sum_correct * 100 / $u->quiz_attempts_sum_total);

        return $withSign ? $pct.'%' : $pct;
    }
}
