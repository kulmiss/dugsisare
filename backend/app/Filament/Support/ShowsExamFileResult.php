<?php

namespace App\Filament\Support;

use Filament\Actions\Action;

/** For a page with the "Load exam file" button. Filament finds the result window by this method's name. */
trait ShowsExamFileResult
{
    public function examFileResultAction(): Action
    {
        return LoadExamFile::result();
    }
}
