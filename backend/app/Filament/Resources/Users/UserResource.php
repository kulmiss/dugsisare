<?php

namespace App\Filament\Resources\Users;

use App\Filament\Resources\Users\Pages\EditUser;
use App\Filament\Resources\Users\Pages\ListUsers;
use App\Filament\Resources\Users\RelationManagers\DevicesRelationManager;
use App\Filament\Resources\Users\RelationManagers\PaymentsRelationManager;
use App\Filament\Resources\Users\RelationManagers\QuizAttemptsRelationManager;
use App\Filament\Resources\Users\RelationManagers\SentNotificationsRelationManager;
use App\Filament\Resources\Users\Schemas\UserForm;
use App\Filament\Resources\Users\Tables\UsersTable;
use App\Models\User;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Notifications\Notification;
use Filament\Resources\Resource;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;

/** Students who signed in with Google. The admin account is not listed. */
class UserResource extends Resource
{
    protected static ?string $model = User::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedUsers;

    protected static string|\UnitEnum|null $navigationGroup = 'Students';

    protected static ?int $navigationSort = 1;

    protected static ?string $navigationLabel = 'Students';

    protected static ?string $modelLabel = 'student';

    public static function getEloquentQuery(): Builder
    {
        return parent::getEloquentQuery()->where('is_admin', false);
    }

    public static function canCreate(): bool
    {
        return false;
    }

    public static function form(Schema $schema): Schema
    {
        return UserForm::configure($schema);
    }

    public static function table(Table $table): Table
    {
        return UsersTable::configure($table);
    }

    /** Link to the student's page. The admin account has none. */
    public static function studentUrl(?User $user): ?string
    {
        return $user && ! $user->is_admin ? static::getUrl('edit', ['record' => $user]) : null;
    }

    /** @return list<Action> */
    public static function banActions(): array
    {
        return [
            Action::make('ban')->label('Ban')->icon('heroicon-o-no-symbol')->color('danger')
                ->visible(fn (User $record) => ! $record->isBanned())
                ->requiresConfirmation()
                ->modalDescription('The student is signed out on every phone and cannot sign in again.')
                ->action(function (User $record) {
                    $record->forceFill(['banned_at' => now()])->save();
                    $record->signOutEverywhere();
                    Notification::make()->title('Student banned')->success()->send();
                }),
            Action::make('unban')->label('Unban')->icon('heroicon-o-check-circle')->color('gray')
                ->visible(fn (User $record) => $record->isBanned())
                ->requiresConfirmation()
                ->action(fn (User $record) => $record->forceFill(['banned_at' => null])->save()),
        ];
    }

    public static function getRelations(): array
    {
        return [QuizAttemptsRelationManager::class, PaymentsRelationManager::class, DevicesRelationManager::class, SentNotificationsRelationManager::class];
    }

    public static function getPages(): array
    {
        return [
            'index' => ListUsers::route('/'),
            'edit' => EditUser::route('/{record}/edit'),
        ];
    }
}
