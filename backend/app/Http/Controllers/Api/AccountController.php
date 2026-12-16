<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiError;
use App\Http\Controllers\Controller;
use App\Models\Payment;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;

class AccountController extends Controller
{
    /**
     * Deletes the student's account: profile, sign-ins and devices.
     * Payment records stay (needed for the books) but lose the name and the full number.
     */
    public function destroy(Request $request): Response
    {
        $user = $request->user();
        if ($user->is_admin) {
            throw new ApiError('admin_account', 'The admin account cannot be deleted from the app.', 403);
        }

        DB::transaction(function () use ($user) {
            Payment::where('user_id', $user->id)->get()->each(function (Payment $p) {
                $p->forceFill(['user_id' => null, 'phone' => $p->maskedPhone()])->save();
            });
            $user->tokens()->delete();
            $user->devices()->delete();
            $user->delete();
        });

        return response()->noContent();
    }
}
