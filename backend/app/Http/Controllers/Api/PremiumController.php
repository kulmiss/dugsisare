<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\Premium\PremiumService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class PremiumController extends Controller
{
    public function show(Request $request, PremiumService $premium): JsonResponse
    {
        return response()->json($premium->signedStatus($request->user()));
    }
}
