<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Safe browser defaults on every answer: no framing of the admin panel by other sites
 * (clickjacking), no guessing of file types, no full URLs leaked to other sites,
 * and HTTPS only once the site is on HTTPS.
 */
class SecurityHeaders
{
    public function handle(Request $request, Closure $next): Response
    {
        $response = $next($request);
        $h = $response->headers;
        $h->set('X-Content-Type-Options', 'nosniff', false);
        $h->set('X-Frame-Options', 'SAMEORIGIN', false);
        $h->set('Referrer-Policy', 'strict-origin-when-cross-origin', false);
        $h->set('Permissions-Policy', 'camera=(), microphone=(), geolocation=()', false);
        if ($request->isSecure()) {
            $h->set('Strict-Transport-Security', 'max-age=31536000', false);
        }

        return $response;
    }
}
