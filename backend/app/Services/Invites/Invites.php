<?php

namespace App\Services\Invites;

use App\Models\Device;
use App\Models\Invite;
use App\Models\InviteLink;
use App\Models\Quiz;
use App\Models\QuizQuestion;
use App\Models\User;
use App\Services\Premium\PremiumService;
use App\Services\Push\Push;
use App\Support\PublicFile;
use App\Support\Settings;
use Illuminate\Support\Facades\DB;

/**
 * Invite friends: a new student opens the link of another one and signs in, and both get free
 * days of Premium. Everything is checked here, never on the phone.
 */
class Invites
{
    /** A new account can say who invited it for this long: the link may be tapped again after signing in. */
    public const NEW_HOURS = 24;

    /** No letters and numbers that look the same. */
    private const LETTERS = 'abcdefghjkmnpqrstuvwxyz23456789';

    public function __construct(private Settings $settings, private PremiumService $premium, private Push $push) {}

    public function on(): bool
    {
        return (bool) $this->settings->get('invite_on');
    }

    /** What both get and what it takes, for the app. "max_days" null: no limit. */
    public function terms(): array
    {
        return [
            'days' => $this->number('invite_days_inviter', 1),
            'friend_days' => $this->number('invite_days_friend', 1),
            'questions' => $this->number('invite_questions', 0),
            'max_days' => $this->maxDays(),
        ];
    }

    private function number(string $key, int $least): int
    {
        return max($least, (int) $this->settings->get($key));
    }

    private function maxDays(): ?int
    {
        return $this->settings->get('invite_limit_on') ? $this->number('invite_max_days', 1) : null;
    }

    public function linkOf(User $user): InviteLink
    {
        // Two first requests at once: the second finds the link of the first.
        return InviteLink::firstOrCreate(['user_id' => $user->id], ['code' => self::newCode()]);
    }

    private static function newCode(): string
    {
        do {
            $code = '';
            for ($i = 0; $i < 7; $i++) {
                $code .= self::LETTERS[random_int(0, strlen(self::LETTERS) - 1)];
            }
        } while (InviteLink::where('code', $code)->exists());

        return $code;
    }

    /** Everything the Invite friends page shows. Only numbers, never who came. */
    public function status(User $user): array
    {
        $this->settle($user);
        $mine = Invite::where('inviter_id', $user->id);
        $waiting = Invite::where('friend_id', $user->id)->where('status', Invite::WAITING)->first();

        return $this->terms() + [
            'link' => url('/i/'.$this->linkOf($user)->code),
            'message' => $this->message(),
            'earned_days' => (int) (clone $mine)->sum('inviter_days'),
            'joined' => (clone $mine)->whereIn('status', Invite::JOINED)->count(),
            'finished' => (clone $mine)->where('status', Invite::REWARDED)->count(),
            'pictures' => $this->pictures(),
            // This student was invited, and has questions left to answer.
            'answered' => $waiting?->answered,
            'can_claim' => $this->isNew($user) && ! Invite::where('friend_id', $user->id)->exists(),
        ];
    }

    /** The words that are shared. The app adds the link at the end. */
    public function message(): string
    {
        return $this->settings->get('invite_message') ?: $this->defaultMessage();
    }

    public function defaultMessage(): string
    {
        $t = $this->terms();
        $do = $t['questions'] ? 'answer '.self::count($t['questions'], 'question') : 'sign in';
        $get = $t['days'] === $t['friend_days']
            ? 'we both get '.self::count($t['friend_days'], 'free Premium day')
            : 'you get '.self::count($t['friend_days'], 'free Premium day');

        return "I study past exams with Dugsi Sare. Open my link and $do, and $get:";
    }

    public static function count(int $n, string $what): string
    {
        return "$n $what".($n === 1 ? '' : 's');
    }

    /** @return list<string> addresses of pictures for a Status or Story: ours, then those of the admin */
    private function pictures(): array
    {
        $ours = [url('/invite-picture/study.png?v='.InvitePicture::version($this->terms()))];
        // The question and the list on these two are from the real 2025 exams: only while those are in the app.
        $exams2025 = Quiz::visible()->whereHas('exam', fn ($q) => $q->where('year', 2025));
        if ((clone $exams2025)->whereHas('exam.subject', fn ($q) => $q->where('name', 'Biology'))->exists()) {
            $ours[] = PublicFile::url('images/invite/question.png');
        }
        if ((clone $exams2025)->count() >= 9) {
            $ours[] = PublicFile::url('images/invite/all-exams.png');
        }

        return [...$ours, ...array_map(fn (string $f) => url('/invite-upload/'.basename($f)), $this->uploads())];
    }

    /** @return list<string> files on the content disk */
    public function uploads(): array
    {
        $list = json_decode((string) $this->settings->get('invite_pictures'), true);

        return is_array($list) ? array_values(array_filter($list, 'is_string')) : [];
    }

    /** Remembers which student a phone belongs to. Only a hash, so the phone cannot be found from it. */
    public function rememberPhone(User $user, ?string $phone): void
    {
        if ($phone) {
            DB::table('invite_phones')->insertOrIgnore(['phone_hash' => self::hash('phone:'.$phone), 'user_id' => $user->id, 'created_at' => now()]);
        }
    }

    private static function hash(string $what): string
    {
        return hash_hmac('sha256', $what, (string) config('app.key'));
    }

    private function isNew(User $user): bool
    {
        return $user->created_at !== null && $user->created_at->gt(now()->subHours(self::NEW_HOURS));
    }

    /**
     * A student says which link they came with. Safe to send twice.
     *
     * @return array{status:string,friend_days?:int,inviter_days?:int}
     */
    public function claim(User $friend, string $code, string $phone, ?string $deviceId, string $source): array
    {
        $link = InviteLink::where('code', $code)->first();
        $invite = Invite::where('friend_id', $friend->id)->first();
        // The link tapped again some other day. Right after, the first answer may have got lost on a bad connection.
        if ($invite?->rewarded_at?->lt(now()->subDay())) {
            return ['status' => $link?->user_id === $friend->id ? 'own' : Invite::OLD_STUDENT];
        }
        if (! $invite) {
            if (! $link) {
                return ['status' => 'unknown'];
            }
            if ($link->user_id === $friend->id) {
                return ['status' => 'own'];
            }
            $invite = $this->save($friend, $link, $phone, $deviceId, $source);
            if (! $invite) {
                return ['status' => Invite::OLD_STUDENT];
            }
            $this->settle($friend);
            $invite->refresh();
        }

        return ['status' => $invite->status, 'friend_days' => $invite->friend_days, 'inviter_days' => $invite->inviter_days];
    }

    /** Null: this Google account was counted before. */
    private function save(User $friend, InviteLink $link, string $phone, ?string $deviceId, string $source): ?Invite
    {
        return DB::transaction(function () use ($friend, $link, $phone, $deviceId, $source) {
            User::whereKey($friend->id)->lockForUpdate()->first(['id']);
            if ($there = Invite::where('friend_id', $friend->id)->first()) {
                return $there; // sent twice at the same time
            }
            $hash = self::hash('google:'.($friend->google_id ?: 'user-'.$friend->id));
            // The same Google account, deleted and made again.
            if (Invite::where('friend_hash', $hash)->exists()) {
                return null;
            }
            $this->rememberPhone($friend, $phone);
            $owner = DB::table('invite_phones')->where('phone_hash', self::hash('phone:'.$phone))->first();
            $samePhone = $owner->user_id !== $friend->id
                || ($deviceId && Device::where('device_uuid', $deviceId)->where('user_id', '!=', $friend->id)->exists());
            // Whoever invited others was here before them: two new students cannot invite each other.
            $old = ! $this->isNew($friend) || Invite::where('inviter_id', $friend->id)->exists();

            return Invite::create([
                'inviter_id' => $link->user_id,
                'friend_id' => $friend->id,
                'friend_hash' => $hash,
                'source' => $source,
                'status' => $old ? Invite::OLD_STUDENT : ($samePhone ? Invite::SAME_PHONE : Invite::WAITING),
            ]);
        });
    }

    /**
     * Questions the invited student answered, right or wrong, also the free ones of a Premium
     * exam, which are not saved as a quiz.
     *
     * @param  list<int>  $questionIds  every one so far
     */
    public function answered(User $friend, array $questionIds): void
    {
        $n = QuizQuestion::whereIn('id', array_unique($questionIds))->count();
        Invite::where('friend_id', $friend->id)->where('status', Invite::WAITING)->where('answered', '<', $n)->update(['answered' => $n]);
        $this->settle($friend);
    }

    /** Gives both their free days once the friend has done enough. Never twice. */
    private function settle(User $friend): void
    {
        $waiting = Invite::where('friend_id', $friend->id)->where('status', Invite::WAITING)->first();
        $terms = $this->terms();
        if (! $waiting || $waiting->answered < $terms['questions']) {
            return;
        }
        $inviter = DB::transaction(function () use ($waiting, $terms) {
            // Both students in the same order every time, so two invites at once never wait for each other.
            $users = User::whereIn('id', array_filter([$waiting->inviter_id, $waiting->friend_id]))->orderBy('id')->lockForUpdate()->get()->keyBy('id');
            $invite = Invite::whereKey($waiting->id)->lockForUpdate()->first();
            if ($invite?->status !== Invite::WAITING) {
                return null;
            }
            $inviter = $users->get($invite->inviter_id);
            $days = $inviter && ! $inviter->isBanned() ? $terms['days'] : 0;
            if ($days && $terms['max_days'] !== null) {
                $days = max(0, min($days, $terms['max_days'] - (int) Invite::where('inviter_id', $inviter->id)->sum('inviter_days')));
            }
            $this->premium->addDays($users[$invite->friend_id], $terms['friend_days']);
            if ($days) {
                $this->premium->addDays($inviter, $days);
            }
            $invite->update(['status' => Invite::REWARDED, 'friend_days' => $terms['friend_days'], 'inviter_days' => $days, 'rewarded_at' => now()]);

            return $inviter?->setAttribute('free_days', $days);
        });
        if ($inviter && ! $inviter->isBanned()) {
            $days = $inviter->free_days;
            $until = $inviter->premium_until;
            // After the answer: the friend does not wait for Firebase.
            defer(fn () => $this->push->toUser(
                User::findOrFail($inviter->id),
                'A friend joined with your link',
                $days ? 'You got '.self::count($days, 'day').' of Premium free. Premium ends '.$until->copy()->setTimezone(config('dugsi.timezone'))->format('j M Y').'.'
                    : 'You have all your free days already. Your friend got '.self::count($terms['friend_days'], 'day').' of Premium free.',
                ['type' => 'invite'],
                keep: true,
            ));
        }
    }

    /** The link the browser opened. Null: not known, or invites are off. */
    public function open(string $code, bool $count): ?InviteLink
    {
        $link = $this->on() ? InviteLink::where('code', $code)->first() : null;
        if ($link && $count) {
            InviteLink::whereKey($link->id)->increment('opens');
        }

        return $link;
    }
}
