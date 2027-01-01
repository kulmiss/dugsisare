<?php

namespace Tests\Feature\Admin;

use App\Filament\Pages\AppSettings;
use App\Support\Settings;
use Livewire\Livewire;

class SettingsTest extends AdminTestCase
{
    public function test_defaults(): void
    {
        $s = app(Settings::class);
        $this->assertSame('1.00', $s->priceMonthly());
        $this->assertSame('8.00', $s->priceYearly());
        $this->assertFalse($s->maintenance());
        $this->assertNull($s->announcement());
        $this->assertSame('1.0.0', $s->minAppVersion());
    }

    public function test_admin_changes_prices_and_app_switches(): void
    {
        Livewire::test(AppSettings::class)
            ->fillForm([
                'price_monthly' => '1.50',
                'price_season' => '3',
                'price_yearly' => '10',
                'maintenance' => true,
                'announcement' => 'Exam timetable is out.',
                'min_app_version' => '1.2.0',
                'support_whatsapp' => '+252610000000',
                'support_email' => 'help@example.com',
            ])
            ->call('save')
            ->assertHasNoFormErrors();

        $s = app(Settings::class)->fresh();
        $this->assertSame('1.50', $s->priceMonthly());
        $this->assertSame('3.00', $s->priceSeason());
        $this->assertSame('10.00', $s->priceYearly());
        $this->assertTrue($s->maintenance());
        $this->assertSame('Exam timetable is out.', $s->announcement());
        $this->assertSame('1.2.0', $s->minAppVersion());
    }

    public function test_prices_must_be_positive_and_version_must_be_semver(): void
    {
        Livewire::test(AppSettings::class)
            ->fillForm(['price_monthly' => '0', 'price_yearly' => '-1', 'min_app_version' => 'one'])
            ->call('save')
            ->assertHasFormErrors(['price_monthly', 'price_yearly', 'min_app_version']);
    }

    /** The app opens https://wa.me/<number>, which only works with the country code. */
    public function test_a_whatsapp_number_is_saved_with_its_country_code(): void
    {
        $save = fn (string $number) => Livewire::test(AppSettings::class)->fillForm(['support_whatsapp' => $number])->call('save');
        foreach (['061 234 5678' => '+252612345678', '61 2345678' => '+252612345678', '+252 61 234 5678' => '+252612345678', '00447911 123456' => '+447911123456', '+44 7911 123456' => '+447911123456', '' => null] as $typed => $saved) {
            $save((string) $typed)->assertHasNoFormErrors();
            $this->assertSame($saved, app(Settings::class)->fresh()->get('support_whatsapp'), (string) $typed);
        }
        $save('123 456')->assertHasFormErrors(['support_whatsapp'])->assertSee('The WhatsApp number');
    }
}
