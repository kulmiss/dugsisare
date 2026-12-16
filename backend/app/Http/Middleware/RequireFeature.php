<?php

namespace App\Http\Middleware;

use App\Exceptions\ApiError;
use App\Support\Features;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Refuses a request when the admin has switched its feature off.
 * Usage: RequireFeature::class.':quizzes'. "a|b" passes when either is on.
 */
class RequireFeature
{
    public function handle(Request $request, Closure $next, string ...$features): Response
    {
        $switches = app(Features::class);
        foreach ($features as $f) {
            $anyOn = collect(explode('|', $f))->contains(fn (string $k) => $switches->on($k));
            if (! $anyOn) {
                throw new ApiError('feature_off', 'This is turned off for now.', 403);
            }
        }

        return $next($request);
    }
}
