<?php

namespace Tests\Feature\Admin;

use App\Filament\Resources\UserSettingResource\Pages\EditUserSetting;
use App\Filament\Resources\UserSettingResource\Pages\ListUserSettings;
use App\Models\UserSetting;
use Filament\Tables\Actions\DeleteAction;
use Filament\Tables\Actions\DeleteBulkAction;
use Livewire\Livewire;
use Tests\Support\CleansJelasData;
use Tests\TestCase;

class UserSettingResourceTest extends TestCase
{
    use CleansJelasData;

    public function test_PU01_daftar_menampilkan_pengaturan(): void
    {
        $this->actingAsAdmin();
        $a = $this->createSetting($this->createUser('a', 'Budi PU'), 'id', 0.5);
        $b = $this->createSetting($this->createUser('b', 'Ani PU'), 'en', 1.0);

        Livewire::test(ListUserSettings::class)->assertSuccessful()->assertCanSeeTableRecords([$a, $b]);
    }

    public function test_PU02_pencarian_berdasarkan_nama_pengguna(): void
    {
        $this->actingAsAdmin();
        $a = $this->createSetting($this->createUser('a', 'Budi Cari PU'));
        $b = $this->createSetting($this->createUser('b', 'Ani Lain PU'));

        Livewire::test(ListUserSettings::class)->searchTable('Budi Cari PU')
            ->assertCanSeeTableRecords([$a])->assertCanNotSeeTableRecords([$b]);
    }

    public function test_PU03_filter_bahasa(): void
    {
        $this->actingAsAdmin();
        $id = $this->createSetting($this->createUser('a'), 'id');
        $en = $this->createSetting($this->createUser('b'), 'en');

        Livewire::test(ListUserSettings::class)->filterTable('bahasa', 'en')
            ->assertCanSeeTableRecords([$en])->assertCanNotSeeTableRecords([$id]);
        Livewire::test(ListUserSettings::class)->filterTable('bahasa', 'id')
            ->assertCanSeeTableRecords([$id])->assertCanNotSeeTableRecords([$en]);
    }

    public function test_PU04_form_ubah_terisi_nilai_saat_ini(): void
    {
        $this->actingAsAdmin();
        $s = $this->createSetting($this->createUser('a'), 'en', 1.0);

        Livewire::test(EditUserSetting::class, ['record' => $s->getRouteKey()])
            ->assertFormSet(['bahasa' => 'en']);
    }

    public function test_PU05_ubah_bahasa_dan_kecepatan_suara(): void
    {
        $this->actingAsAdmin();
        $s = $this->createSetting($this->createUser('a'), 'id', 0.5);

        Livewire::test(EditUserSetting::class, ['record' => $s->getRouteKey()])
            ->fillForm(['bahasa' => 'en', 'kecepatan_suara' => '0.75'])
            ->call('save')
            ->assertHasNoFormErrors();

        $s->refresh();
        $this->assertSame('en', $s->bahasa);
        $this->assertEqualsWithDelta(0.75, (float) $s->kecepatan_suara, 0.0001); // pilihan "1.5x" di panel = 0.75 di database
    }

    public function test_PU06_pengaturan_tidak_bisa_ditambah_dari_panel(): void
    {
        $this->actingAsAdmin();

        $this->get('/admin/pengaturan-user/create')->assertNotFound();
    }

    public function test_PU07_hapus_pengaturan(): void
    {
        $this->actingAsAdmin();
        $s = $this->createSetting($this->createUser('a'));

        Livewire::test(ListUserSettings::class)->callTableAction(DeleteAction::class, $s);

        $this->assertNull(UserSetting::find($s->id_setting));
    }

    public function test_PU08_hapus_massal_pengaturan(): void
    {
        $this->actingAsAdmin();
        $a = $this->createSetting($this->createUser('a'));
        $b = $this->createSetting($this->createUser('b'));
        $c = $this->createSetting($this->createUser('c'));

        Livewire::test(ListUserSettings::class)->callTableBulkAction(DeleteBulkAction::class, [$a, $b]);

        $this->assertNull(UserSetting::find($a->id_setting));
        $this->assertNull(UserSetting::find($b->id_setting));
        $this->assertNotNull(UserSetting::find($c->id_setting));
    }

    public function test_PU09_hapus_pengguna_menghapus_pengaturannya_lewat_cascade(): void
    {
        $u = $this->createUser('a');
        $s = $this->createSetting($u);

        \Illuminate\Support\Facades\DB::connection('pgsql_admin')->table('user')->where('id_user', $u->id_user)->delete();

        $this->assertNull(UserSetting::find($s->id_setting));
    }
}
