<?php

namespace App\Models\Concerns;

use Illuminate\Support\Facades\Storage;

/**
 * For models with a PDF on the private "content" disk.
 * Keeps size and checksum in step with the file, and removes the file on delete.
 */
trait HasContentFile
{
    public static function bootHasContentFile(): void
    {
        static::saving(function ($model) {
            if ($model->isDirty('file_path') && $model->file_path) {
                $disk = Storage::disk('content');
                if ($disk->exists($model->file_path)) {
                    $model->file_size = $disk->size($model->file_path);
                    $model->file_sha256 = hash_file('sha256', $disk->path($model->file_path));
                }
                $old = $model->getOriginal('file_path');
                if ($old && $old !== $model->file_path) {
                    $model->is_demo = false; // the admin put a real file in a demo item: keep it
                    $model->afterCommitDelete = $old;
                }
            }
        });

        static::saved(function ($model) {
            if (! empty($model->afterCommitDelete)) {
                Storage::disk('content')->delete($model->afterCommitDelete);
                $model->afterCommitDelete = null;
            }
        });

        static::deleted(function ($model) {
            if ($model->file_path) {
                Storage::disk('content')->delete($model->file_path);
            }
        });
    }

    public ?string $afterCommitDelete = null;

    /** "New" tag shows for 7 days after upload. */
    public function isNew(): bool
    {
        return $this->created_at !== null && $this->created_at->gt(now()->subDays(7));
    }
}
