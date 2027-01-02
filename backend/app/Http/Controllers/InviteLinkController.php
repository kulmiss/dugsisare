<?php

namespace App\Http\Controllers;

use App\Models\Exam;
use App\Services\Invites\InvitePicture;
use App\Services\Invites\Invites;
use App\Support\Settings;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\BinaryFileResponse;

/** The web side of links from the app. A phone with the app opens them there; the others land here. */
class InviteLinkController extends Controller
{
    public const PACKAGE = 'com.kulmis.dugsisare';

    public function __construct(private Invites $invites, private Settings $settings) {}

    public function invite(Request $request, string $code): Response|RedirectResponse
    {
        $bot = self::isBot($request);
        $link = $this->invites->open($code, ! $bot);
        if (! $link) {
            return redirect('/');
        }
        $terms = $this->invites->terms();
        $play = $this->playUrl("invite=$code");
        if ($play && ! $bot && self::isAndroid($request)) {
            return $this->fresh(redirect()->away($play));
        }
        $days = Invites::count($terms['friend_days'], 'day');

        return $this->page($request, "i/$code", $play, [
            'title' => 'You are invited',
            'body' => $terms['questions']
                ? 'Answer '.Invites::count($terms['questions'], 'exam question')." and get $days of Premium free."
                : "Sign in and get $days of Premium free.",
            'note' => 'This tells the app that a friend invited you.',
            'share' => 'You are invited to Dugsi Sare',
            'shareBody' => 'Past exams, quizzes and solutions',
            'picture' => url('/invite-picture/link.png?v='.InvitePicture::version($terms).'-'.md5((string) $this->settings->get('invite_link_picture'))),
        ]);
    }

    /** One exam. With a code it also counts as an invite. */
    public function exam(Request $request, string $subject, string $exam, ?string $code = null): Response|RedirectResponse
    {
        $exam = Exam::with('subject', 'quiz')->where('subject_id', $subject)->find($exam);
        if (! $exam) {
            return redirect('/');
        }
        $link = $code ? $this->invites->open($code, ! self::isBot($request)) : null;
        $path = "e/$subject/{$exam->id}".($link ? "/$code" : '');
        $n = $exam->quiz?->questions()->count() ?? 0;

        return $this->page($request, $path, $this->playUrl("exam=$subject-{$exam->id}".($link ? "&invite=$code" : '')), [
            'title' => $exam->title(),
            'body' => $n ? "$n questions, with the steps to every answer." : 'The national exam, in the Dugsi Sare app.',
            'note' => 'The exam opens in the app.',
            'share' => $exam->title().', national exam',
            'shareBody' => $n ? "$n questions, with the steps to every answer" : 'Past exams, quizzes and solutions',
            'picture' => url("/invite-picture/exam-{$exam->id}.png?v=$n-".$exam->updated_at?->timestamp),
        ]);
    }

    private function page(Request $request, string $path, ?string $play, array $words): Response
    {
        $phone = self::isAndroid($request) ? 'android' : (preg_match('/iPhone|iPad|iPod/', (string) $request->userAgent()) ? 'iphone' : 'computer');
        $page = url("/$path");
        // "intent" is the way Chrome on Android opens an app, and comes back to this page without one.
        $open = match ($phone) {
            'android' => "intent://open/$path#Intent;scheme=dugsisare;package=".self::PACKAGE.';S.browser_fallback_url='.rawurlencode($page).';end',
            'iphone' => "dugsisare://open/$path",
            default => null,
        };
        $get = $phone === 'iphone' ? $this->settings->get('app_store_url') : ($play ?? $this->settings->get('apk_url'));

        return $this->fresh(response()->view('invite', $words + [
            'page' => $page, 'phone' => $phone, 'open' => $open, 'get' => $get,
            'getLabel' => $phone === 'iphone' ? 'Open the App Store' : ($play ? 'Open Google Play' : 'Download the app'),
        ]));
    }

    public function picture(string $name, InvitePicture $pictures): BinaryFileResponse
    {
        $disk = Storage::disk('content');
        $own = $this->settings->get('invite_link_picture');
        $file = match (true) {
            $name === 'link' => $own && $disk->exists($own) ? $disk->path($own) : $pictures->link($this->invites->terms()),
            $name === 'study' => $pictures->study($this->invites->terms()),
            default => $pictures->exam(Exam::with('subject', 'quiz')->findOrFail(substr($name, 5))),
        };

        return $this->file($file);
    }

    /** A picture the admin uploaded for students to share. */
    public function upload(string $file): BinaryFileResponse
    {
        $disk = Storage::disk('content');
        $path = collect($this->invites->uploads())->first(fn (string $f) => basename($f) === $file);
        abort_unless($path && $disk->exists($path), 404);

        return $this->file($disk->path($path));
    }

    private function file(string $path): BinaryFileResponse
    {
        return response()->file($path, ['Cache-Control' => 'public, max-age=604800']);
    }

    /** Proof for Android that this site and the app belong together. */
    public function assetLinks(): JsonResponse
    {
        $keys = array_values(array_filter(preg_split('/[\s,]+/', (string) $this->settings->get('android_sha256'))));

        return response()->json($keys ? [[
            'relation' => ['delegate_permission/common.handle_all_urls'],
            'target' => ['namespace' => 'android_app', 'package_name' => self::PACKAGE, 'sha256_cert_fingerprints' => $keys],
        ]] : []);
    }

    /** Google Play with a note for the app, which the app reads once after it is installed. */
    private function playUrl(string $note): ?string
    {
        $url = $this->settings->get('play_url');

        return $url ? $url.(str_contains($url, '?') ? '&' : '?').'referrer='.rawurlencode($note) : null;
    }

    private static function isAndroid(Request $request): bool
    {
        return str_contains((string) $request->userAgent(), 'Android');
    }

    /** WhatsApp, Facebook and others read the page for the picture and the title. Real browsers all say Mozilla. */
    private static function isBot(Request $request): bool
    {
        $agent = (string) $request->userAgent();

        // Cubot is a phone.
        return ! str_contains($agent, 'Mozilla') || preg_match('/(?<!cu)bot|crawl|spider|facebookexternalhit|preview|whatsapp\//i', $agent) === 1;
    }

    /** Different for each phone, so nothing in between may keep it. */
    private function fresh(Response|RedirectResponse $response): Response|RedirectResponse
    {
        $response->headers->set('Cache-Control', 'no-store, private');
        $response->headers->set('X-Robots-Tag', 'noindex');

        return $response;
    }
}
