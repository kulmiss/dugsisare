<?php

namespace App\Models\Concerns;

use Illuminate\Support\Facades\Storage;

/**
 * For models with one or more PDFs on the private "content" disk.
 * Keeps size and checksum in step with each file, and removes the files on delete.
 */
trait HasContentFile
{
    public static function bootHasContentFile(): void
    {
        static::saving(function ($model) {
            $disk = Storage::disk('content');
            foreach ($model->contentFiles() as $path => [$size, $sha256]) {
                if (! $model->isDirty($path)) {
                    continue;
                }
                $new = $model->getAttribute($path);
                if (! $new) {
                    $model->setAttribute($size, 0);
                    $model->setAttribute($sha256, null);
                } elseif ($disk->exists($new)) {
                    $model->setAttribute($size, $disk->size($new));
                    $model->setAttribute($sha256, hash_file('sha256', $disk->path($new)));
                }
                if ($old = $model->getOriginal($path)) {
                    $model->is_demo = false; // the admin put a real file in a demo item: keep it
                    $model->afterCommitDelete[] = $old;
                }
            }
        });

        static::saved(function ($model) {
            if ($model->afterCommitDelete) {
                Storage::disk('content')->delete($model->afterCommitDelete);
                $model->afterCommitDelete = [];
            }
        });

        static::deleted(function ($model) {
            $paths = array_filter(array_map(fn ($path) => $model->getAttribute($path), array_keys($model->contentFiles())));
            Storage::disk('content')->delete(array_values($paths));
        });
    }

    /** @var list<string> */
    public array $afterCommitDelete = [];

    /** @return array<string,array{string,string}> path column => [size column, checksum column] */
    protected function contentFiles(): array
    {
        return ['file_path' => ['file_size', 'file_sha256']];
    }

    /** "New" tag shows for 7 days after upload. */
    public function isNew(): bool
    {
        return $this->created_at !== null && $this->created_at->gt(now()->subDays(7));
    }
}
