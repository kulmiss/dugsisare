<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiError;
use App\Http\Controllers\Controller;
use App\Models\Invite;
use App\Services\Invites\Invites;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class InviteController extends Controller
{
    public function __construct(private Invites $invites) {}

    public function show(Request $request): JsonResponse
    {
        $this->mustBeOn();
        $phone = (string) $request->header('X-Phone');
        $this->invites->rememberPhone($request->user(), preg_match('/^[a-f0-9]{64}$/', $phone) ? $phone : null);

        return response()->json($this->invites->status($request->user()));
    }

    /** The student came with a link. */
    public function claim(Request $request): JsonResponse
    {
        $this->mustBeOn();
        $data = $request->validate([
            'code' => ['required', 'string', 'max:16'],
            'phone' => ['required', 'string', 'regex:/^[a-f0-9]{64}$/'],
            'device_id' => ['nullable', 'string', 'max:64'],
            'source' => ['required', Rule::in(array_keys(Invite::SOURCES))],
        ]);

        return response()->json($this->invites->claim($request->user(), $data['code'], $data['phone'], $data['device_id'] ?? null, $data['source']));
    }

    public function answers(Request $request): JsonResponse
    {
        $this->mustBeOn();
        $data = $request->validate([
            'question_ids' => ['required', 'array', 'max:200'],
            'question_ids.*' => ['integer'],
        ]);
        $this->invites->answered($request->user(), $data['question_ids']);

        return response()->json($this->invites->status($request->user()));
    }

    private function mustBeOn(): void
    {
        if (! $this->invites->on()) {
            throw new ApiError('feature_off', 'This is turned off for now.', 403);
        }
    }
}
