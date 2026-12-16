<?php

namespace Tests\Feature\Admin;

use App\Filament\Resources\AdminResource\Pages\CreateAdmin;
use App\Filament\Resources\AdminResource\Pages\EditAdmin;
use App\Filament\Resources\AdminResource\Pages\ListAdmins;
use App\Models\Admin;
use Filament\Tables\Actions\DeleteAction;
use Illuminate\Support\Facades\Hash;
use Livewire\Livewire;
use Tests\Support\CleansJelasData;
use Tests\TestCase;

class AdminResourceTest extends TestCase
{
    use CleansJelasData;

    public function test_AD01_daftar_menampilkan_admin(): void
    {
        $me = $this->actingAsAdmin();
        $lain = $this->createAdmin('lain');

        Livewire::test(ListAdmins::class)->assertSuccessful()->assertCanSeeTableRecords([$me, $lain]);
    }

    public function test_AD02_pencarian_username(): void
    {
        $me = $this->actingAsAdmin();
        $lain = $this->createAdmin('cari');

        Livewire::test(ListAdmins::class)
            ->searchTable($lain->username)
            ->assertCanSeeTableRecords([$lain])
            ->assertCanNotSeeTableRecords([$me]);
    }

    public function test_AD03_tambah_admin_menyimpan_password_ter_hash(): void
    {
        $this->actingAsAdmin();
        $nama = $this->tag.'_baru';

        Livewire::test(CreateAdmin::class)
            ->fillForm(['username' => $nama, 'password' => 'password123'])
            ->call('create')
            ->assertHasNoFormErrors();

        $admin = Admin::where('username', $nama)->firstOrFail();
        $this->assertNotSame('password123', $admin->password);
        $this->assertTrue(Hash::check('password123', $admin->password));
    }

    public function test_AD04_password_minimal_8_karakter(): void
    {
        $this->actingAsAdmin();

        Livewire::test(CreateAdmin::class)
            ->fillForm(['username' => $this->tag.'_p', 'password' => 'pendek'])
            ->call('create')
            ->assertHasFormErrors(['password' => 'min']);
    }

    public function test_AD05_username_harus_unik(): void
    {
        $me = $this->actingAsAdmin();

        Livewire::test(CreateAdmin::class)
            ->fillForm(['username' => $me->username, 'password' => 'password123'])
            ->call('create')
            ->assertHasFormErrors(['username' => 'unique']);
    }

    public function test_AD06_form_kosong_ditolak(): void
    {
        $this->actingAsAdmin();

        Livewire::test(CreateAdmin::class)
            ->fillForm(['username' => '', 'password' => ''])
            ->call('create')
            ->assertHasFormErrors(['username' => 'required', 'password' => 'required']);
    }

    public function test_AD07_ubah_username_tanpa_mengganti_password(): void
    {
        $this->actingAsAdmin();
        $a = $this->createAdmin('ubah', 'password123');
        $baru = $this->tag.'_diubah';

        Livewire::test(EditAdmin::class, ['record' => $a->getRouteKey()])
            ->fillForm(['username' => $baru, 'password' => ''])
            ->call('save')
            ->assertHasNoFormErrors();

        $a->refresh();
        $this->assertSame($baru, $a->username);
        $this->assertTrue(Hash::check('password123', $a->password)); // tidak berubah
    }

    public function test_AD08_ganti_password_admin(): void
    {
        $this->actingAsAdmin();
        $a = $this->createAdmin('pw', 'password123');

        Livewire::test(EditAdmin::class, ['record' => $a->getRouteKey()])
            ->fillForm(['password' => 'passwordbaru99'])
            ->call('save')
            ->assertHasNoFormErrors();

        $this->assertTrue(Hash::check('passwordbaru99', $a->refresh()->password));
    }

    public function test_AD09_form_ubah_tidak_menampilkan_password(): void
    {
        $this->actingAsAdmin();
        $a = $this->createAdmin('lihat');

        Livewire::test(EditAdmin::class, ['record' => $a->getRouteKey()])
            ->assertFormSet(['username' => $a->username, 'password' => null]);
    }

    public function test_AD10_hapus_admin_lain_berhasil(): void
    {
        $this->actingAsAdmin();
        $lain = $this->createAdmin('hapus');

        Livewire::test(ListAdmins::class)->callTableAction(DeleteAction::class, $lain);

        $this->assertModelMissing($lain);
    }

    public function test_AD11_menghapus_akun_sendiri_membuat_logout(): void
    {
        $me = $this->actingAsAdmin();
        $this->createAdmin('cadangan'); // supaya bukan admin terakhir

        Livewire::test(ListAdmins::class)->callTableAction(DeleteAction::class, $me);

        $this->assertModelMissing($me);
        $this->assertGuest('admin');
    }

    public function test_AD12_password_tidak_pernah_ada_di_serialisasi_model(): void
    {
        $a = $this->createAdmin('hidden');

        $this->assertArrayNotHasKey('password', $a->toArray());
    }

    public function test_AD13_mass_assignment_hanya_username_dan_password(): void
    {
        $a = new Admin(['username' => 'x', 'password' => 'y', 'id_admin' => 99, 'bukan_kolom' => 'z']);

        $this->assertNull($a->id_admin);
        $this->assertNull($a->bukan_kolom);
    }
}
