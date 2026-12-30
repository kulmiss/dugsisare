<?php

namespace App\Services\Premium;

/** Somali mobile wallet numbers: 9 digits starting with 6, 7 or 9, sent as 252XXXXXXXXX. */
class PhoneNumber
{
    public static function normalize(string $input): ?string
    {
        $d = preg_replace('/\D+/', '', $input);
        if (str_starts_with($d, '00252')) {
            $d = substr($d, 5);
        } elseif (str_starts_with($d, '252') && strlen($d) >= 12) {
            $d = substr($d, 3);
        }
        if (str_starts_with($d, '0') && strlen($d) === 10) {
            $d = substr($d, 1);
        }

        return preg_match('/^[679]\d{8}$/', $d) ? '252'.$d : null;
    }
}
