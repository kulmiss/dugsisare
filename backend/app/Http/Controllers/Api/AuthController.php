<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiError;
use App\Http\Controllers\Controller;
use App\Http\Resources\UserResource;
use App\Models\Device;
use App\Models\User;
use App\Services\Google\GoogleIdTokenVerifier;
use App\Services\Progress\ProgressService;
use App\Support\Regions;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;

class AuthController extends Controller
{
    /** Google sign-in: verify the ID token, then give this phone its own API token. */
    public function google(Request $request, GoogleIdTokenVerifier $verifier): JsonResponse
    {
        $data = $request->validate([
            'id_token' => ['required', 'string', 'max:4096'],
            'device_id' => ['required', 'string', 'max:64'],
            'device_model' => ['nullable', 'string', 'max:120'],
        ]);

        $google = $verifier->verify($data['id_token']);

        try {
            return $this->signIn($google, $data);
        } catch (UniqueConstraintViolationException) {
            // The same phone tried twice (slow internet) and the other request saved the
            // student or the device first. It exists now, so this time it is found.
            return $this->signIn($google, $data);
        }
    }

    /**
     * @param  array{sub:string,email:string,name:?string,picture:?string}  $google
     * @param  array{id_token:string,device_id:string,device_model?:?string}  $data
     */
    private function signIn(array $google, array $data): JsonResponse
    {
        $user = User::where('google_id', $google['sub'])->first()
            ?? User::where('email', $google['email'])->first();

        if ($user?->is_admin) {
            // The admin signs in only on the web panel with password + 2FA.
            throw new ApiError('admin_account', 'This account cannot sign in to the app.', 403);
        }
        if ($user && $user->google_id && $user->google_id !== $google['sub']) {
            // Same email, different Google account (for example an address that was deleted and
            // given to someone new): never hand over the old student's account.
            throw new ApiError('account_conflict', 'This email belongs to another account. Contact support.', 409);
        }
        if ($user?->isBanned()) {
            throw new ApiError('banned', 'This account is blocked.', 403);
        }

        return DB::transaction(function () use ($user, $google, $data) {
            $user ??= new User;
            if (! $user->exists) {
                // Joined after today's reminder time: the first reminder comes tomorrow, not a minute from now.
                $user->reminded_on = ProgressService::remindedOnFor($user->reminder_time);
            }
            // A student can change the address of their Google account. If another account here
            // already has that address, keep the one we know: they must still be able to sign in.
            $emailTaken = User::where('email', $google['email'])->whereKeyNot($user->id)->exists();
            $user->fill([
                'google_id' => $google['sub'],
                'email' => $emailTaken ? $user->email : $google['email'],
                'name' => $google['name'] ?: strstr($google['email'], '@', true),
                'avatar_url' => $google['picture'],
                'last_seen_at' => now(),
            ]);
            $user->email_verified_at ??= now();
            $user->save();

            $device = Device::firstOrNew(['user_id' => $user->id, 'device_uuid' => $data['device_id']]);
            if ($device->exists && $device->token_id) {
                $user->tokens()->whereKey($device->token_id)->delete();
            }
            $token = $user->createToken('device:'.$data['device_id']);
            $device->fill([
                'model' => $data['device_model'] ?? null,
                'token_id' => $token->accessToken->id,
                'last_seen_at' => now(),
            ])->save();

            return response()->json([
                'token' => $token->plainTextToken,
                'user' => new UserResource($user),
            ]);
        });
    }

    public function me(Request $request): JsonResponse
    {
        $user = $request->user();

        return response()->json([
            'user' => new UserResource($user),
            'premium' => ['active' => $user->hasPremium(), 'until' => $user->premium_until?->utc()->format('Y-m-d\TH:i:s\Z')],
        ]);
    }

    /** The grade the student picked, so the study plan and the admin know it too. */
    public function updateGrade(Request $request): JsonResponse
    {
        $data = $request->validate([
            'grade_id' => ['required', 'integer', Rule::exists('grades', 'id')->where('is_active', true)],
        ]);
        $user = $request->user();
        $user->update(['grade_id' => $data['grade_id']]);

        return response()->json(['user' => new UserResource($user)]);
    }

    /** The region the student is from, for the admin. */
    public function updateRegion(Request $request): JsonResponse
    {
        $data = $request->validate([
            'region' => ['required', 'string', Rule::in(array_keys(Regions::ALL))],
        ]);
        $user = $request->user();
        $user->update(['region' => $data['region']]);

        return response()->json(['user' => new UserResource($user)]);
    }

    /** Signs out this phone only. */
    public function logout(Request $request): Response
    {
        $token = $request->user()->currentAccessToken();
        Device::where('token_id', $token->id)->delete();
        $token->delete();

        return response()->noContent();
    }
}
