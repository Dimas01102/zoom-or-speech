<?php

namespace Tests\Feature\Admin;

use App\Filament\Resources\UserResource;
use App\Filament\Resources\UserResource\Pages\ListUsers;
use App\Models\History;
use App\Models\UserSetting;
use Filament\Tables\Actions\DeleteAction;
use Filament\Tables\Actions\DeleteBulkAction;
use Livewire\Livewire;
use Tests\Support\CleansJelasData;
use Tests\TestCase;

class UserResourceTest extends TestCase
{
    use CleansJelasData;

    public function test_US01_daftar_menampilkan_pengguna(): void
    {
        $this->actingAsAdmin();
        $a = $this->createUser('a', 'Budi Uji', 'budi@example.com');
        $b = $this->createUser('b', 'Ani Uji', 'ani@example.com');

        Livewire::test(ListUsers::class)->assertSuccessful()->assertCanSeeTableRecords([$a, $b]);
    }

    public function test_US02_pencarian_berdasarkan_nama_dan_email(): void
    {
        $this->actingAsAdmin();
        $a = $this->createUser('a', 'Budi Unik', 'budi.unik@example.com');
        $b = $this->createUser('b', 'Ani Lain', 'ani.lain@example.com');

        Livewire::test(ListUsers::class)->searchTable('Budi Unik')
            ->assertCanSeeTableRecords([$a])->assertCanNotSeeTableRecords([$b]);
        Livewire::test(ListUsers::class)->searchTable('ani.lain@')
            ->assertCanSeeTableRecords([$b])->assertCanNotSeeTableRecords([$a]);
    }

    public function test_US03_kolom_tanggal_daftar_dapat_diurutkan(): void
    {
        $this->actingAsAdmin();
        $lama = $this->createUser('lama');
        \Illuminate\Support\Facades\DB::connection('pgsql_admin')->table('user')
            ->where('id_user', $lama->id_user)->update(['tanggal_dibuat' => now()->subYear()]);
        $baru = $this->createUser('baru');

        Livewire::test(ListUsers::class)
            ->sortTable('tanggal_dibuat')->assertCanSeeTableRecords([$lama, $baru], inOrder: true)
            ->sortTable('tanggal_dibuat', 'desc')->assertCanSeeTableRecords([$baru, $lama], inOrder: true);
    }

    public function test_US04_pengguna_tidak_bisa_ditambah_atau_diubah_dari_panel(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('x');

        $this->assertFalse(UserResource::canCreate());
        $this->assertFalse(UserResource::canEdit($u));
        $this->assertArrayNotHasKey('create', UserResource::getPages());
        $this->assertArrayNotHasKey('edit', UserResource::getPages());
        $this->get('/admin/kelola-user/create')->assertNotFound();
    }

    public function test_US05_hapus_pengguna_ikut_menghapus_riwayat_dan_pengaturan(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('cascade');
        $h = $this->createHistory($u, 'zoom', 'ikut terhapus');
        $s = $this->createSetting($u);

        Livewire::test(ListUsers::class)->callTableAction(DeleteAction::class, $u);

        $this->assertModelMissing($u);
        $this->assertNull(History::find($h->id_history));
        $this->assertNull(UserSetting::find($s->id_setting));
    }

    public function test_US06_hapus_massal_pengguna(): void
    {
        $this->actingAsAdmin();
        $a = $this->createUser('m1');
        $b = $this->createUser('m2');
        $c = $this->createUser('m3');

        Livewire::test(ListUsers::class)->callTableBulkAction(DeleteBulkAction::class, [$a, $b]);

        $this->assertModelMissing($a);
        $this->assertModelMissing($b);
        $this->assertModelExists($c);
    }

    public function test_US07_log_milik_pengguna_yang_dihapus_tetap_ada_tanpa_pemilik(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('log');
        $log = $this->createLog($u->id_user, 'history_created');

        Livewire::test(ListUsers::class)->callTableAction(DeleteAction::class, $u);

        $this->assertDatabaseHas('usage_logs', ['id_usage' => $log->id_usage, 'id_user' => null], 'pgsql_lansia');
    }

    public function test_US08_halaman_pengguna_butuh_login_admin(): void
    {
        $this->get('/admin/kelola-user')->assertRedirect('/admin/login');
    }
}
