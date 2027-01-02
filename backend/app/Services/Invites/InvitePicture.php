<?php

namespace App\Services\Invites;

use App\Models\Exam;
use Illuminate\Support\Facades\Storage;

/**
 * Pictures for a link (WhatsApp, Facebook) and for a Status, with the right number of days or the
 * name of the exam written on them. Without GD on the server: the same picture without the number.
 */
class InvitePicture
{
    /** Changes when a picture changes, because phones and WhatsApp keep the old one. */
    public static function version(array $terms): string
    {
        return "{$terms['days']}-{$terms['friend_days']}-".(@filemtime(self::base('link-base')) ?: 0);
    }

    /** @return string path of a PNG file */
    public function link(array $terms): string
    {
        $days = Invites::count($terms['friend_days'], 'free Premium day');
        $text = $terms['days'] === $terms['friend_days'] ? "$days for both of you" : "$days for you";

        return $this->draw('link', 'link-base', [[$text, 72, 342, 504, 50, '#F3D48A', 'SemiBold']]);
    }

    public function study(array $terms): string
    {
        $days = Invites::count($terms['friend_days'], 'free Premium day');
        $text = $terms['days'] === $terms['friend_days'] ? "We both get $days" : "You get $days";

        return $this->draw('study', 'study-base', [[$text, 86, 760, 842, 64, '#F3D48A', 'SemiBold']]);
    }

    public function exam(Exam $exam): string
    {
        $n = $exam->quiz?->questions()->count() ?? 0;
        $base = $exam->subject->name === 'Biology' ? 'exam-biology-base' : 'exam-base';

        return $this->draw('exam', $base, [
            [$exam->title(), 72, 66, 560, 84, '#0E2B28', 'Bold'],
            [$n ? "$n exam questions, with the steps to every answer" : 'The questions, with the steps to every answer', 72, null, 470, 42, '#0E2B28', 'SemiBold'],
        ]);
    }

    private static function base(string $name): string
    {
        return public_path("images/invite/$name.png");
    }

    /** @param list<array{string,int,?int,int,int,string,string}> $lines text, left, top (null: under the one before), width, size, colour, font */
    private function draw(string $plain, string $base, array $lines): string
    {
        // Arabic letters have to be joined, and GD does not do that.
        $latin = collect($lines)->every(fn ($l) => ! preg_match('/[^\x{20}-\x{24F}\x{2010}-\x{2026}]/u', $l[0]));
        if (! function_exists('imagettftext') || ! $latin) {
            return self::base($plain);
        }
        $disk = Storage::disk('content');
        $file = 'invite/made/'.md5(json_encode([$base, $lines, filemtime(self::base($base))])).'.png';
        if (! $disk->exists($file)) {
            $im = imagecreatefrompng(self::base($base));
            imagepalettetotruecolor($im);
            $y = 0;
            foreach ($lines as [$text, $left, $top, $width, $px, $colour, $font]) {
                $ttf = public_path("fonts/PlusJakartaSans-$font.ttf");
                $y = $top ?? $y + 24;
                [$rows, $px] = self::wrap($text, $ttf, $px, $width);
                [$r, $g, $b] = sscanf($colour, '#%02x%02x%02x');
                foreach ($rows as $row) {
                    imagettftext($im, $px * 0.75, 0, $left, (int) round($y + $px), imagecolorallocate($im, $r, $g, $b), $ttf, $row);
                    $y += $px * 1.2;
                }
            }
            ob_start();
            imagepng($im, null, 9);
            $disk->put($file, ob_get_clean());
        }

        return $disk->path($file);
    }

    /** At most three rows; a word that is too long makes all of them smaller. @return array{list<string>,int} */
    private static function wrap(string $text, string $ttf, int $px, int $width): array
    {
        $wide = function (string $s) use ($ttf, &$px) {
            $box = imagettfbbox($px * 0.75, 0, $ttf, $s);

            return $box[2] - $box[0];
        };
        while (true) {
            $rows = [''];
            foreach (explode(' ', $text) as $word) {
                $next = trim(end($rows).' '.$word);
                if (end($rows) === '' || $wide($next) <= $width) {
                    $rows[array_key_last($rows)] = $next;
                } else {
                    $rows[] = $word;
                }
            }
            if ($px <= 24 || (count($rows) <= 3 && max(array_map($wide, $rows)) <= $width)) {
                return [$rows, $px];
            }
            $px -= 4;
        }
    }
}
