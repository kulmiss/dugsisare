<?php

namespace App\Filament\Resources\Payments\Tables;

use App\Filament\Resources\Users\RelationManagers\PaymentsRelationManager;
use App\Filament\Resources\Users\UserResource;
use App\Filament\Support\CsvExport;
use App\Filament\Support\DateRangeFilter;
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
    private const STATUSES = [
        Payment::APPROVED => 'Approved', Payment::FAILED => 'Failed', Payment::EXPIRED => 'No answer',
        Payment::MANUAL => 'Given by admin', Payment::PENDING => 'In progress',
    ];

    public static function configure(Table $table): Table
    {
        return $table
            ->defaultSort('id', 'desc')
            ->striped()
            ->paginated([25, 50, 100])
            ->persistFiltersInSession()
            ->columns([
                TextColumn::make('created_at')->label('Date')->dateTime('d M Y H:i')->sortable(),
                TextColumn::make('user.email')->label('Student')->searchable()
                    ->url(fn (Payment $record) => UserResource::studentUrl($record->user))
                    ->hiddenOn(PaymentsRelationManager::class),
                TextColumn::make('plan')->badge(),
                TextColumn::make('amount')->money('USD')->sortable(),
                TextColumn::make('status')->badge()->color(fn (string $state) => match ($state) {
                    Payment::APPROVED, Payment::MANUAL => 'success',
                    Payment::PENDING => 'gray',
                    Payment::EXPIRED => 'warning',
                    default => 'danger',
                })
                    ->formatStateUsing(fn (string $state) => self::STATUSES[$state] ?? $state)
                    ->tooltip(fn (Payment $record) => $record->status === Payment::EXPIRED
                        ? 'WaafiPay did not answer, so the money may have been taken. Look for it in your WaafiPay account. If it is there, use "Confirm by hand".'
                        : null),
                TextColumn::make('phone')->formatStateUsing(fn ($state, Payment $record) => $record->maskedPhone()),
                TextColumn::make('transaction_id')->label('WaafiPay ID')->searchable()->copyable(),
                TextColumn::make('reference_id')->label('Our ref')->searchable()->toggleable(isToggledHiddenByDefault: true),
                TextColumn::make('response_msg')->label('Message')->limit(40)->toggleable(),
                TextColumn::make('paid_at')->label('Paid')->dateTime('d M Y H:i')->placeholder('-')->sortable()->toggleable(),
                TextColumn::make('period_end')->label('Premium until')->dateTime('d M Y'),
            ])
            ->filters([
                SelectFilter::make('status')->options(self::STATUSES)->multiple(),
                SelectFilter::make('plan')->options(['monthly' => 'Monthly', 'season' => 'Exam season', 'yearly' => 'Yearly', 'manual' => 'Given by admin']),
                DateRangeFilter::make('created_at', 'Date'),
            ])
            ->headerActions([
                CsvExport::action('payments', [
                    'Date' => fn (Payment $p) => $p->created_at,
                    'Student' => fn (Payment $p) => $p->user?->email,
                    'Plan' => fn (Payment $p) => $p->plan,
                    'Amount' => fn (Payment $p) => $p->amount,
                    'Currency' => fn (Payment $p) => $p->currency,
                    'Status' => fn (Payment $p) => self::STATUSES[$p->status] ?? $p->status,
                    'Phone' => fn (Payment $p) => $p->maskedPhone(),
                    'WaafiPay ID' => fn (Payment $p) => $p->transaction_id,
                    'Our ref' => fn (Payment $p) => $p->reference_id,
                    'Paid' => fn (Payment $p) => $p->paid_at,
                    'Premium until' => fn (Payment $p) => $p->period_end,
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
