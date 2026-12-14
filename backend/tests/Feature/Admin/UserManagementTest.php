<?php

namespace Tests\Feature\Admin;

use App\Filament\Resources\Users\Pages\EditUser;
use App\Filament\Resources\Users\Pages\ListUsers;
use App\Filament\Resources\Users\RelationManagers\DevicesRelationManager;
use App\Models\Device;
use App\Models\User;
use Livewire\Livewire;

class UserManagementTest extends AdminTestCase
{
    private function studentWithDevices(int $n = 2): User
    {
        $u = User::factory()->create();
        for ($i = 0; $i < $n; $i++) {
            $t = $u->createToken("device:$i");
            Device::create(['user_id' => $u->id, 'device_uuid' => "d$i", 'model' => "Phone $i", 'token_id' => $t->accessToken->id, 'last_seen_at' => now()]);
        }

        return $u;
    }

    public function test_users_list_shows_students_not_the_admin(): void
    {
        $s = User::factory()->create();
        Livewire::test(ListUsers::class)
            ->assertCanSeeTableRecords([$s])
            ->assertCanNotSeeTableRecords([$this->admin]);
    }

    public function test_ban_signs_the_student_out_everywhere(): void
    {
        $s = $this->studentWithDevices();
        Livewire::test(ListUsers::class)->callTableAction('ban', $s);

        $s->refresh();
        $this->assertTrue($s->isBanned());
        $this->assertSame(0, $s->tokens()->count());
        $this->assertSame(0, $s->devices()->count());
    }

    public function test_unban(): void
    {
        $s = User::factory()->create(['banned_at' => now()]);
        Livewire::test(ListUsers::class)->callTableAction('unban', $s);
        $this->assertFalse($s->refresh()->isBanned());
    }

    public function test_admin_sees_devices_and_signs_out_one(): void
    {
        $s = $this->studentWithDevices(2);
        $device = $s->devices()->first();

        Livewire::test(DevicesRelationManager::class, ['ownerRecord' => $s, 'pageClass' => EditUser::class])
            ->assertCanSeeTableRecords($s->devices)
            ->callTableAction('signOut', $device);

        $this->assertSame(1, $s->devices()->count());
        $this->assertSame(1, $s->tokens()->count());
    }

    public function test_admin_signs_out_all_devices(): void
    {
        $s = $this->studentWithDevices(3);
        Livewire::test(EditUser::class, ['record' => $s->getRouteKey()])->callAction('signOutAll');
        $this->assertSame(0, $s->devices()->count());
        $this->assertSame(0, $s->tokens()->count());
        $this->assertFalse($s->refresh()->isBanned());
    }
}
