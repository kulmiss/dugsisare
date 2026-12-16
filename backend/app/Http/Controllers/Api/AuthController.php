<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiError;
use App\Http\Controllers\Controller;
use App\Http\Resources\UserResource;
use App\Models\Device;
use App\Models\User;
use App\Services\Google\GoogleIdTokenVerifier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;

class AuthController extends Controller
{
    /** Phones one account can be signed in on at the same time. */
    public const MAX_PHONES = 5;

    /** Google sign-in: verify the ID token, then give this phone its own API token. */
    public function google(Request $request, GoogleIdTokenVerifier $verifier): JsonResponse
    {
        $data = $request->validate([
            'id_token' => ['required', 'string', 'max:4096'],
            'device_id' => ['required', 'string', 'max:64'],
            'device_model' => ['nullable', 'string', 'max:120'],
        ]);

        $google = $verifier->verify($data['id_token']);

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
            $user->fill([
                'google_id' => $google['sub'],
                'email' => $google['email'],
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

            // At most MAX_PHONES signed in at once: the phone unused the longest is signed out.
            $user->devices()->where('id', '!=', $device->id)
                ->orderByDesc('last_seen_at')->orderByDesc('id')
                ->get()->slice(self::MAX_PHONES - 1)
                ->each(function (Device $old) use ($user) {
                    if ($old->token_id) {
                        $user->tokens()->whereKey($old->token_id)->delete();
                    }
                    $old->delete();
                });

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

    /** Signs out this phone only. */
    public function logout(Request $request): Response
    {
        $token = $request->user()->currentAccessToken();
        Device::where('token_id', $token->id)->delete();
        $token->delete();

        return response()->noContent();
    }
}
