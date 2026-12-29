<?php

namespace App\Support;

/**
 * The regions a student can pick: Somalia's 18 regions, then "Outside Somalia".
 * The app has the same list in app/lib/features/region/region_controller.dart (a test compares them).
 */
class Regions
{
    public const ALL = [
        'awdal' => 'Awdal',
        'bakool' => 'Bakool',
        'banaadir' => 'Banaadir',
        'bari' => 'Bari',
        'bay' => 'Bay',
        'galguduud' => 'Galguduud',
        'gedo' => 'Gedo',
        'hiiraan' => 'Hiiraan',
        'lower_juba' => 'Lower Juba',
        'lower_shabelle' => 'Lower Shabelle',
        'middle_juba' => 'Middle Juba',
        'middle_shabelle' => 'Middle Shabelle',
        'mudug' => 'Mudug',
        'nugaal' => 'Nugaal',
        'sanaag' => 'Sanaag',
        'sool' => 'Sool',
        'togdheer' => 'Togdheer',
        'woqooyi_galbeed' => 'Woqooyi Galbeed',
        'outside_somalia' => 'Outside Somalia',
    ];

    /** The name to show for a saved key. */
    public static function name(?string $key): ?string
    {
        return $key === null ? null : (self::ALL[$key] ?? $key);
    }
}
