<?php

namespace App\Filament\Widgets;

use App\Models\Invite;
use App\Models\InviteLink;
use Filament\Widgets\StatsOverviewWidget;
use Filament\Widgets\StatsOverviewWidget\Stat;

/** On the Invite friends page. */
class InviteStats extends StatsOverviewWidget
{
    protected ?string $pollingInterval = null;

    protected static bool $isLazy = false;

    protected int|array|null $columns = 4;

    protected function getStats(): array
    {
        $rewarded = Invite::where('status', Invite::REWARDED);

        return [
            Stat::make('Opened a link', number_format((int) InviteLink::sum('opens'))),
            Stat::make('New students', number_format(Invite::whereIn('status', Invite::JOINED)->count())),
            Stat::make('Rewards given', number_format((clone $rewarded)->count())),
            Stat::make('Free days given', number_format((int) (clone $rewarded)->sum('inviter_days') + (int) (clone $rewarded)->sum('friend_days'))),
        ];
    }
}
