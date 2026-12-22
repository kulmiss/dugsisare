<?php

namespace App\Filament\Support;

use Carbon\CarbonImmutable;
use Closure;
use Filament\Actions\Action;
use Filament\Tables\Contracts\HasTable;
use Symfony\Component\HttpFoundation\StreamedResponse;

/**
 * "Export CSV" button for a table. Exports what the table shows now:
 * the same search, filters and sort, every page.
 */
class CsvExport
{
    /** @param array<string, Closure(mixed): mixed> $columns heading => value for one row */
    public static function action(string $name, array $columns): Action
    {
        return Action::make('exportCsv')
            ->label('Export CSV')
            ->icon('heroicon-o-arrow-down-tray')
            ->color('gray')
            ->action(function (HasTable $livewire) use ($name, $columns): StreamedResponse {
                $query = $livewire->getFilteredSortedTableQuery();
                $file = $name.'-'.now()->format('Y-m-d-His').'.csv';

                return response()->streamDownload(function () use ($query, $columns) {
                    $out = fopen('php://output', 'w');
                    fwrite($out, "\xEF\xBB\xBF"); // so Excel reads names in any language correctly
                    fputcsv($out, array_keys($columns), escape: '');
                    foreach ($query->lazy(500) as $record) {
                        fputcsv($out, array_map(fn (Closure $get) => self::cell($get($record)), array_values($columns)), escape: '');
                    }
                    fclose($out);
                }, $file, ['Content-Type' => 'text/csv; charset=UTF-8']);
            });
    }

    /** Text that a spreadsheet would run as a formula is kept as plain text. */
    public static function cell(mixed $value): string
    {
        if ($value instanceof \DateTimeInterface) {
            return CarbonImmutable::instance($value)->setTimezone(config('dugsi.timezone'))->format('Y-m-d H:i');
        }
        if (is_bool($value)) {
            return $value ? 'yes' : 'no';
        }
        $s = (string) ($value ?? '');

        return preg_match('/^[=+\-@\t\r]/', $s) ? "'".$s : $s;
    }
}
