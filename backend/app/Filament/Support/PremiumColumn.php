<?php

namespace App\Filament\Support;

use App\Models\Exam;
use App\Support\Access;
use Closure;
use Filament\Notifications\Notification;
use Filament\Tables\Columns\SelectColumn;
use Illuminate\Database\Eloquent\Model;

/**
 * Free or Premium, changed right in the table. A row that does not have the thing (an exam without a quiz) says "None",
 * and when the Features page decides for all of them it says what that is, because a choice here would do nothing.
 */
class PremiumColumn extends SelectColumn
{
    public const OPTIONS = ['free' => 'Free', 'premium' => 'Premium'];

    private string $section;

    private string $attribute = 'is_premium';

    private ?Closure $target = null;

    private ?Closure $note = null;

    /** @param string $section the name of this on the Features page (see Access) */
    public static function for(string $name, string $section, string $attribute = 'is_premium'): static
    {
        $column = static::make($name);
        $column->section = $section;
        $column->attribute = $attribute;

        // Each closure gets the column it runs for, so a copy that Filament makes works too.
        return $column->options(self::OPTIONS)->selectablePlaceholder(false)->rules(['required', 'in:free,premium'])
            ->disabled(fn (self $column) => $column->target() === null || $column->forAll() !== null)
            ->getStateUsing(fn (self $column) => ($t = $column->target()) ? ($t->{$column->attribute} ? 'premium' : 'free') : null)
            // The colour follows the choice at once, before the server answers.
            ->extraAttributes(['class' => 'dugsi-access', 'x-bind:data-access' => 'state'])
            ->updateStateUsing(function (string $state, self $column) {
                $column->target()->update([$column->attribute => $state === 'premium']);
                $record = $column->getRecord();
                $name = $record instanceof Exam ? $record->title().', '.$column->getLabel() : $record->title;
                Notification::make()->success()->title(e("$name: now ".self::OPTIONS[$state]))->send();

                return $state;
            });
    }

    /** @param Closure(Model): ?Model $target what is Free or Premium, when it is not the row itself. Null: the row has none. */
    public function target(?Closure $target = null): static|Model|null
    {
        if ($target) {
            $this->target = $target;

            return $this;
        }

        return $this->target ? ($this->target)($this->getRecord()) : $this->getRecord();
    }

    /** @param Closure(Model): ?string $note a small line under it */
    public function note(Closure $note): static
    {
        $this->note = $note;

        return $this;
    }

    /** What the Features page says for all of them, or null when each has its own. */
    private function forAll(): ?string
    {
        $all = app(Access::class)->all()[$this->section];

        return $all === Access::CHOOSE ? null : $all;
    }

    public function toEmbeddedHtml(): string
    {
        $target = $this->target();
        if ($target === null) {
            return '<div class="dugsi-access-cell"><span class="dugsi-access-note">None</span></div>';
        }
        $all = $this->forAll();
        $html = $all === null ? parent::toEmbeddedHtml()
            : '<span class="dugsi-access-fixed" data-access="'.$all.'">'.self::OPTIONS[$all].'</span><span class="dugsi-access-note">for all, see Features</span>';
        $note = $this->note ? ($this->note)($this->getRecord()) : null;

        return '<div class="dugsi-access-cell">'.$html.($note ? '<span class="dugsi-access-note">'.e($note).'</span>' : '').'</div>';
    }
}
