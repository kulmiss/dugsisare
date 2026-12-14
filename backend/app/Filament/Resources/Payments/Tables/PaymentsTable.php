<?php

namespace App\Filament\Resources\Payments\Tables;

use App\Models\Payment;
use App\Services\Premium\PremiumService;
use Filament\Actions\Action;
use Filament\Forms\Components\TextInput;
use Filament\Notifications\Notification;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;

class PaymentsTable
{
    public static function configure(Table $table): Table
    {
        return $table
            ->defaultSort('id', 'desc')
            ->columns([
                TextColumn::make('created_at')->label('Date')->dateTime('d M Y H:i')->sortable(),
                TextColumn::make('user.email')->label('Student')->searchable(),
                TextColumn::make('plan')->badge(),
                TextColumn::make('amount')->money('USD'),
                TextColumn::make('status')->badge()->color(fn (string $state) => match ($state) {
                    Payment::APPROVED, Payment::MANUAL => 'success',
                    Payment::PENDING => 'warning',
                    default => 'danger',
                }),
                TextColumn::make('phone')->formatStateUsing(fn ($state, Payment $record) => $record->maskedPhone()),
                TextColumn::make('transaction_id')->label('WaafiPay ID')->searchable()->copyable(),
                TextColumn::make('reference_id')->label('Our ref')->searchable()->toggleable(isToggledHiddenByDefault: true),
                TextColumn::make('response_msg')->label('Message')->limit(40)->toggleable(),
                TextColumn::make('period_end')->label('Premium until')->date('d M Y'),
            ])
            ->filters([
                SelectFilter::make('status')->options([
                    Payment::PENDING => 'Pending', Payment::APPROVED => 'Approved', Payment::FAILED => 'Failed',
                    Payment::EXPIRED => 'Expired', Payment::MANUAL => 'Given by admin',
                ]),
            ])
            ->recordActions([
                Action::make('confirm')->label('Confirm by hand')->icon('heroicon-o-check-badge')
                    ->visible(fn (Payment $r) => in_array($r->status, [Payment::PENDING, Payment::FAILED, Payment::EXPIRED], true))
                    ->modalDescription('Only do this after you see the money in your WaafiPay merchant account.')
                    ->schema([TextInput::make('transaction_id')->label('WaafiPay transaction ID')->required()->maxLength(64)])
                    ->action(function (Payment $record, array $data) {
                        app(PremiumService::class)->approve($record, $data['transaction_id'], 'manual', 'Confirmed by admin');
                        Notification::make()->title('Payment confirmed, Premium given')->success()->send();
                    }),
            ]);
    }
}
