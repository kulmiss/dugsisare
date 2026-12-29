<?php

namespace App\Models;

use App\Models\Concerns\HasContentFile;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable(['subject_id', 'title', 'source_url', 'file_path', 'is_premium', 'sort_order'])]
class Textbook extends Model
{
    use HasContentFile, HasFactory;

    protected function casts(): array
    {
        return ['is_demo' => 'boolean', 'is_premium' => 'boolean', 'file_size' => 'integer', 'download_count' => 'integer'];
    }

    public function subject(): BelongsTo
    {
        return $this->belongsTo(Subject::class);
    }
}
