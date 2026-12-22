<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiError;
use App\Http\Controllers\Controller;
use App\Models\Exam;
use App\Models\Textbook;
use App\Support\Features;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\HttpFoundation\StreamedResponse;

/**
 * Streams a PDF to a signed-in student. Premium files need active premium (checked here,
 * on the server). Supports "Range" so a broken download can resume.
 */
class FileController extends Controller
{
    private const CHUNK = 1024 * 256;

    public function show(Request $request, string $type, int $id): Response
    {
        if (in_array($type, ['exam', 'textbook'], true) && ! app(Features::class)->on($type.'s')) {
            throw new ApiError('feature_off', 'This is turned off for now.', 403);
        }
        $model = match ($type) {
            'exam' => Exam::findOrFail($id),
            'textbook' => Textbook::findOrFail($id),
            default => abort(404),
        };

        if ($model->is_premium && ! $request->user()->hasPremium()) {
            throw new ApiError('premium_required', 'This file is for Premium members.', 402);
        }

        $disk = Storage::disk('content');
        abort_unless($disk->exists($model->file_path), 404);
        $path = $disk->path($model->file_path);
        $size = filesize($path);

        [$start, $end] = [0, $size - 1];
        $status = 200;
        if ($range = $request->header('Range')) {
            if (! preg_match('/^bytes=(\d+)-(\d*)$/', trim($range), $m) || (int) $m[1] >= $size) {
                return response('', 416, ['Content-Range' => "bytes */$size"]);
            }
            $start = (int) $m[1];
            $end = $m[2] === '' ? $size - 1 : min((int) $m[2], $size - 1);
            if ($end < $start) {
                return response('', 416, ['Content-Range' => "bytes */$size"]);
            }
            $status = 206;
        }

        if ($start === 0) {
            // Keep updated_at: the lists carry it, so changing it here would make every phone
            // load the whole subject again after each download anyone makes.
            $model::withoutTimestamps(fn () => $model->increment('download_count'));
        }

        $headers = [
            'Content-Type' => 'application/pdf',
            'Content-Length' => (string) ($end - $start + 1),
            'Accept-Ranges' => 'bytes',
            'Cache-Control' => 'private, no-store',
            'X-Content-SHA256' => $model->file_sha256 ?? hash_file('sha256', $path),
            'X-Total-Size' => (string) $size,
        ];
        if ($status === 206) {
            $headers['Content-Range'] = "bytes $start-$end/$size";
        }

        return new StreamedResponse(function () use ($path, $start, $end) {
            $h = fopen($path, 'rb');
            fseek($h, $start);
            $left = $end - $start + 1;
            // Stop reading when the phone hangs up, so a dropped download does not keep the server busy.
            while ($left > 0 && ! feof($h) && ! connection_aborted()) {
                $buf = fread($h, min(self::CHUNK, $left));
                $left -= strlen($buf);
                echo $buf;
                flush();
            }
            fclose($h);
        }, $status, $headers);
    }
}
