<?php

namespace App\Http\Middleware;

use App\Exceptions\ApiError;
use App\Models\Device;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/** Blocks banned users and keeps "last seen" fresh for the admin. */
class EnsureActiveUser
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();
        if ($user?->isBanned()) {
            throw new ApiError('banned', 'This account is blocked.', 403);
        }

        $token = $user?->currentAccessToken();
        if ($token && isset($token->id)) {
            // Write at most every 5 minutes to keep shared hosting light.
            $cutoff = now()->subMinutes(5);
            Device::where('token_id', $token->id)
                ->where(fn ($q) => $q->whereNull('last_seen_at')->orWhere('last_seen_at', '<', $cutoff))
                ->update(['last_seen_at' => now()]);
            if (! $user->last_seen_at || $user->last_seen_at->lt($cutoff)) {
                $user->forceFill(['last_seen_at' => now()])->saveQuietly();
            }
        }

        return $next($request);
    }
}
