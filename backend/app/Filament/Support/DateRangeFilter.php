<?php

namespace App\Filament\Support;

use Carbon\CarbonImmutable;
use Filament\Forms\Components\DatePicker;
use Filament\Tables\Filters\Filter;
use Illuminate\Database\Eloquent\Builder;

/** "From" and "to" dates for one date column. Days follow Mogadishu time. */
class DateRangeFilter
{
    public static function make(string $column, string $label): Filter
    {
        $tz = config('dugsi.timezone', 'Africa/Mogadishu');

        return Filter::make($column)
            ->label($label)
            ->schema([
                DatePicker::make('from')->label("$label from")->native(false)->closeOnDateSelection(),
                DatePicker::make('until')->label("$label to")->native(false)->closeOnDateSelection(),
            ])
            ->columns(2)
            // Filament passes these by name: they must be called $query and $data.
            ->query(fn (Builder $query, array $data) => $query
                ->when($data['from'] ?? null, fn (Builder $q, $d) => $q->where($column, '>=', CarbonImmutable::parse($d, $tz)->startOfDay()->utc()))
                ->when($data['until'] ?? null, fn (Builder $q, $d) => $q->where($column, '<=', CarbonImmutable::parse($d, $tz)->endOfDay()->utc())))
            ->indicateUsing(function (array $data) use ($label): array {
                $out = [];
                if ($data['from'] ?? null) {
                    $out[] = "$label from ".CarbonImmutable::parse($data['from'])->format('d M Y');
                }
                if ($data['until'] ?? null) {
                    $out[] = "$label to ".CarbonImmutable::parse($data['until'])->format('d M Y');
                }

                return $out;
            });
    }
}
