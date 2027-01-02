<?php

namespace Tests\Feature\Invites;

use App\Filament\Pages\InviteFriends;
use App\Models\Exam;
use App\Models\Invite;
use App\Models\InviteLink;
use App\Models\User;
use App\Support\Settings;
use Livewire\Livewire;
use Tests\Feature\Admin\AdminTestCase;

class InvitePagesTest extends AdminTestCase
{
    private const ANDROID = 'Mozilla/5.0 (Linux; Android 14; SM-A155F) AppleWebKit/537.36 Chrome/130 Mobile Safari/537.36';

    private const IPHONE = 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 Mobile Safari/604.1';

    private const PLAY = 'https://play.google.com/store/apps/details?id=com.kulmis.dugsisare';

    private InviteLink $link;

    protected function setUp(): void
    {
        parent::setUp();
        app(Settings::class)->set(['invite_on' => '1']);
        $this->link = InviteLink::create(['user_id' => User::factory()->student()->create(['name' => 'Amina Hassan'])->id, 'code' => 'k7m2pqr']);
    }

    private function visit(string $agent, string $path = '/i/k7m2pqr')
    {
        return $this->withHeader('User-Agent', $agent)->get($path);
    }

    public function test_android_goes_to_google_play_and_play_tells_the_app_who_invited(): void
    {
        app(Settings::class)->set(['play_url' => self::PLAY]);
        $this->visit(self::ANDROID)->assertRedirect(self::PLAY.'&referrer=invite%3Dk7m2pqr');
        // WhatsApp makes its preview from the page.
        $this->visit('WhatsApp/2.24.1 A')->assertOk()->assertSee('og:image', false)->assertSee('You are invited to Dugsi Sare');
        $this->assertSame(1, $this->link->refresh()->opens);
    }

    public function test_without_google_play_the_page_has_two_steps(): void
    {
        app(Settings::class)->set(['apk_url' => 'https://example.com/app.apk']);
        $this->visit(self::ANDROID)->assertOk()->assertSee('https://example.com/app.apk')
            ->assertSee('intent://open/i/k7m2pqr#Intent;scheme=dugsisare;package=com.kulmis.dugsisare', false)
            ->assertSee('Sign in and get 3 days of Premium free.')->assertDontSee('Amina');
        $this->visit(self::IPHONE)->assertSee('Coming soon for iPhone.')->assertSee('dugsisare://open/i/k7m2pqr', false);
    }

    public function test_unknown_links_and_invites_that_are_off_go_to_the_front_page(): void
    {
        $this->visit(self::ANDROID, '/i/nothere')->assertRedirect('/');
        app(Settings::class)->set(['invite_on' => '0']);
        $this->visit(self::ANDROID)->assertRedirect('/');
    }

    public function test_exam_link(): void
    {
        $exam = Exam::factory()->create();
        $path = "/e/{$exam->subject_id}/{$exam->id}";
        $this->visit(self::ANDROID, "$path/k7m2pqr")->assertOk()->assertSee($exam->title())->assertSee("intent://open$path/k7m2pqr#", false);
        $this->visit(self::ANDROID, "$path/nothere")->assertOk()->assertSee("intent://open$path#", false);
        $this->get('/e/999/999')->assertRedirect('/');
    }

    public function test_pictures(): void
    {
        $exam = Exam::factory()->create();
        foreach (['link', 'study', "exam-{$exam->id}"] as $name) {
            $res = $this->get("/invite-picture/$name.png")->assertOk();
            $this->assertSame('image/png', $res->headers->get('Content-Type'));
        }
        $this->get('/invite-picture/exam-999.png')->assertNotFound();
        $this->get('/invite-upload/secret.png')->assertNotFound();
    }

    public function test_android_gets_the_signing_keys(): void
    {
        $this->getJson('/.well-known/assetlinks.json')->assertOk()->assertExactJson([]);
        $key = implode(':', array_fill(0, 32, 'AB'));
        Livewire::test(InviteFriends::class)->fillForm(['android_sha256' => 'AB:CD'])->call('save')->assertHasFormErrors(['android_sha256'])
            ->fillForm(['android_sha256' => strtolower($key)])->call('save')->assertHasNoFormErrors();
        $this->getJson('/.well-known/assetlinks.json')->assertJsonPath('0.target.sha256_cert_fingerprints', [$key])
            ->assertJsonPath('0.target.package_name', 'com.kulmis.dugsisare');
    }

    public function test_admin_page_saves_and_lists_who_invited_whom(): void
    {
        $friend = User::factory()->student()->create();
        $invite = Invite::create(['inviter_id' => $this->link->user_id, 'friend_id' => $friend->id, 'friend_hash' => 'h', 'source' => 'apk', 'status' => Invite::REWARDED, 'inviter_days' => 3, 'friend_days' => 3]);
        $this->get('/admin/invite-friends')->assertOk()->assertSee('Who invited whom');
        Livewire::test(InviteFriends::class)->assertCanSeeTableRecords([$invite])->assertSee('Amina Hassan')
            ->fillForm(['invite_on' => false, 'invite_days_friend' => 5, 'play_url' => 'https://example.com'])->call('save')->assertHasFormErrors(['play_url'])
            ->fillForm(['play_url' => self::PLAY])->call('save')->assertHasNoFormErrors();
        $s = app(Settings::class)->fresh();
        $this->assertSame(['0', '5', self::PLAY, '30'], [$s->get('invite_on'), $s->get('invite_days_friend'), $s->get('play_url'), $s->get('invite_max_days')]);
    }
}
