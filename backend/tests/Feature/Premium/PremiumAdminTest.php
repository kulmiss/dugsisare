<?php

namespace Tests\Feature\Premium;

use App\Filament\Resources\Payments\Pages\ListPayments;
use App\Filament\Resources\Payments\PaymentResource;
use App\Filament\Resources\Users\Pages\EditUser;
use App\Mail\DailySales;
use App\Models\Payment;
use App\Models\User;
use Illuminate\Console\Scheduling\Schedule;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Mail;
use Livewire\Livewire;
use Tests\Feature\Admin\AdminTestCase;

class PremiumAdminTest extends AdminTestCase
{
    protected function setUp(): void
    {
        parent::setUp();
        Carbon::setTestNow('2026-12-14 10:00:00');
    }

    public function test_admin_grants_premium_by_hand(): void
    {
        $s = User::factory()->student()->create();
        Livewire::test(EditUser::class, ['record' => $s->getRouteKey()])
            ->callAction('grantPremium', ['until' => '2027-06-30']);
        $this->assertSame('2027-06-30', $s->refresh()->premium_until->toDateString());
        $this->assertSame(1, Payment::where('status', Payment::MANUAL)->count());
    }

    public function test_giving_premium_never_takes_away_paid_time(): void
    {
        $s = User::factory()->student()->create(['premium_until' => '2027-12-14 10:00:00']);
        Livewire::test(EditUser::class, ['record' => $s->getRouteKey()])
            ->callAction('grantPremium', ['until' => '2027-01-31']);
        $this->assertSame('2027-12-14 10:00:00', $s->refresh()->premium_until->toDateTimeString());
    }

    public function test_admin_confirms_a_stuck_payment_by_hand(): void
    {
        $p = Payment::factory()->create(['status' => Payment::PENDING, 'plan' => 'yearly', 'amount' => '8.00', 'user_id' => User::factory()->student()]);
        Livewire::test(ListPayments::class)->callTableAction('confirm', $p, ['transaction_id' => 'TX-55']);
        $p->refresh();
        $this->assertSame(Payment::APPROVED, $p->status);
        $this->assertSame('TX-55', $p->transaction_id);
        $this->assertSame('2027-12-14 10:00:00', $p->user->premium_until->toDateTimeString());
    }

    public function test_payments_cut_off_by_a_server_stop_are_closed_within_minutes(): void
    {
        $old = Payment::factory()->create(['status' => Payment::PENDING, 'created_at' => now()->subMinutes(4), 'user_id' => User::factory()->student()]);
        $running = Payment::factory()->create(['status' => Payment::PENDING, 'created_at' => now()->subMinutes(2), 'user_id' => User::factory()->student()]);
        $this->artisan('dugsi:payments-check')->assertSuccessful();
        $this->assertSame(Payment::EXPIRED, $old->refresh()->status);
        $this->assertSame(Payment::PENDING, $running->refresh()->status);
    }

    public function test_admin_sees_payments_with_no_answer_and_can_confirm_them(): void
    {
        $p = Payment::factory()->create(['status' => Payment::EXPIRED, 'user_id' => User::factory()->student()]);
        Payment::factory()->create(['status' => Payment::FAILED, 'user_id' => User::factory()->student()]);
        $this->assertSame('1', PaymentResource::getNavigationBadge());
        Livewire::test(ListPayments::class)->assertSee('No answer')
            ->callTableAction('confirm', $p, ['transaction_id' => 'TX-56']);
        $this->assertSame(Payment::APPROVED, $p->refresh()->status);
        $this->assertTrue($p->user->hasPremium());
        $this->assertNull(PaymentResource::getNavigationBadge());
    }

    public function test_daily_sales_email_only_when_there_were_sales(): void
    {
        Mail::fake();
        config(['dugsi.sales_email' => 'owner@example.com']);
        $this->artisan('dugsi:daily-sales')->assertSuccessful();
        Mail::assertNothingSent();

        Payment::factory()->create(['status' => Payment::APPROVED, 'amount' => '8.00', 'paid_at' => now()->subHours(3), 'user_id' => User::factory()->student()]);
        Payment::factory()->create(['status' => Payment::APPROVED, 'amount' => '1.00', 'paid_at' => now()->subHours(5), 'user_id' => User::factory()->student()]);
        $this->artisan('dugsi:daily-sales')->assertSuccessful();
        Mail::assertSent(DailySales::class, fn (DailySales $m) => $m->hasTo('owner@example.com') && $m->total === '9.00' && $m->count === 2);
    }

    public function test_schedule_has_sales_at_8am_somalia_and_backup(): void
    {
        $events = collect(app(Schedule::class)->events());
        $sales = $events->first(fn ($e) => str_contains($e->command ?? '', 'dugsi:daily-sales'));
        $this->assertNotNull($sales);
        $this->assertSame('0 8 * * *', $sales->expression);
        $this->assertSame('Africa/Mogadishu', $sales->timezone);
        $this->assertNotNull($events->first(fn ($e) => str_contains($e->command ?? '', 'dugsi:backup')));
        $this->assertNotNull($events->first(fn ($e) => str_contains($e->command ?? '', 'dugsi:payments-check')));
    }

    public function test_payments_page_opens(): void
    {
        $this->get('/admin/payments')->assertOk();
    }

    public function test_given_premium_ends_at_midnight_in_somalia(): void
    {
        $s = User::factory()->student()->create();
        Livewire::test(EditUser::class, ['record' => $s->getRouteKey()])
            ->callAction('grantPremium', ['until' => '2026-12-20']);
        // 23:59 in Mogadishu. It used to be 02:59 on 21 Dec, so the app said "ends 21 Dec".
        $this->assertSame('2026-12-20 20:59:59', $s->refresh()->premium_until->toDateTimeString());
    }

    public function test_payment_times_are_shown_in_somalia_time(): void
    {
        Payment::factory()->create(['status' => Payment::APPROVED, 'user_id' => User::factory()->student(),
            'paid_at' => '2026-12-14 22:30:00', 'period_end' => '2027-01-14 22:30:00']);
        Livewire::test(ListPayments::class)->assertSee('15 Dec 2026 01:30')->assertSee('15 Jan 2027');
    }

    public function test_premium_cannot_be_given_past_the_last_date_mysql_can_store(): void
    {
        $s = User::factory()->student()->create();
        Livewire::test(EditUser::class, ['record' => $s->getRouteKey()])
            ->callAction('grantPremium', ['until' => '2040-01-01'])
            ->assertHasActionErrors(['until']);
        $this->assertNull($s->refresh()->premium_until);
    }
}
