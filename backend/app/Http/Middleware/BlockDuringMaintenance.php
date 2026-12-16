<?php

namespace App\Http\Middleware;

use App\Exceptions\ApiError;
use App\Support\Settings;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/** When the admin turns on maintenance, new downloads and quizzes pause. Lists still load. */
class BlockDuringMaintenance
{
    public function handle(Request $request, Closure $next): Response
    {
        if (app(Settings::class)->maintenance()) {
            throw new ApiError('maintenance', 'Dugsi Sare is being updated. Please try again soon.', 503);
        }

        return $next($request);
    }
}
