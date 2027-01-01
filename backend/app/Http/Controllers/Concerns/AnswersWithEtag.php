<?php

namespace App\Http\Controllers\Concerns;

use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

trait AnswersWithEtag
{
    /**
     * JSON with an ETag. The app sends back the ETag it has; when nothing changed the answer
     * is an empty 304, so a background check costs almost no mobile data.
     */
    private function etagged(Request $request, array $data): Response
    {
        $response = response()->json($data);
        $response->setEtag(sha1($response->getContent()));
        $response->headers->set('Cache-Control', 'no-cache, private');
        // Apache's mod_deflate (public/.htaccess) renames "abc" to "abc-gzip" when it compresses.
        // Read both names as the same, or a phone would never get its 304.
        if ($sent = $request->headers->get('If-None-Match')) {
            $request->headers->set('If-None-Match', str_replace('-gzip"', '"', $sent));
        }
        $response->isNotModified($request);

        return $response;
    }
}
