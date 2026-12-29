<?php

namespace App\Filament\Resources\Textbooks\Tables;

use App\Filament\Resources\Subjects\RelationManagers\TextbooksRelationManager;
use App\Filament\Support\BulkPremium;
use App\Filament\Support\DateRangeFilter;
use App\Filament\Support\SubjectFields;
use Filament\Actions\BulkActionGroup;
use Filament\Actions\DeleteAction;
use Filament\Actions\DeleteBulkAction;
use Filament\Actions\EditAction;
use Filament\Tables\Columns\IconColumn;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\TernaryFilter;
use Filament\Tables\Table;
use Illuminate\Support\Number;

class TextbooksTable
{
    public static function configure(Table $table): Table
    {
        return $table
            ->defaultSort('sort_order')
            ->striped()
            ->paginated([25, 50, 100])
            ->persistFiltersInSession()
            ->modifyQueryUsing(fn ($query) => $query->with('subject.grade'))
            ->columns([
                TextColumn::make('title')->searchable()->sortable()->wrap(),
                SubjectFields::gradeColumn()->hiddenOn(TextbooksRelationManager::class),
                TextColumn::make('subject.name')->sortable()->searchable()->hiddenOn(TextbooksRelationManager::class),
                IconColumn::make('is_premium')->label('Premium')->boolean()
                    ->trueIcon('heroicon-o-lock-closed')->falseIcon('heroicon-o-lock-open'),
                TextColumn::make('file_size')->label('Size')->sortable()->formatStateUsing(fn ($state) => Number::fileSize((int) $state, 1)),
                TextColumn::make('source_url')->label('Source')->limit(30)->url(fn ($record) => $record->source_url, true)->toggleable(),
                TextColumn::make('download_count')->label('Downloads')->sortable()->numeric(),
                TextColumn::make('created_at')->label('Uploaded')->since()->sortable(),
            ])
            ->filters([
                ...SubjectFields::filters(hiddenOn: TextbooksRelationManager::class),
                TernaryFilter::make('is_premium')->label('Premium'),
                DateRangeFilter::make('created_at', 'Uploaded'),
            ])
            ->recordActions([EditAction::make(), DeleteAction::make()])
            ->toolbarActions([BulkActionGroup::make([...BulkPremium::actions(), DeleteBulkAction::make()])]);
    }
}
