<?php

namespace Tests\Feature\Admin;

use App\Filament\Resources\UsageLogResource;
use App\Filament\Resources\UsageLogResource\Pages\ListUsageLogs;
use App\Models\UsageLog;
use Filament\Tables\Actions\DeleteAction;
use Filament\Tables\Actions\DeleteBulkAction;
use Livewire\Livewire;
use Tests\Support\CleansJelasData;
use Tests\TestCase;

class UsageLogResourceTest extends TestCase
{
    use CleansJelasData;

    public function test_LG01_daftar_menampilkan_log(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('a');
        $a = $this->createLog($u->id_user, 'history_created');
        $b = $this->createLog($u->id_user, 'error');

        Livewire::test(ListUsageLogs::class)->assertSuccessful()->assertCanSeeTableRecords([$a, $b]);
    }

    public function test_LG02_filter_jenis_aktivitas(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('a');
        $err = $this->createLog($u->id_user, 'error');
        $ok = $this->createLog($u->id_user, 'history_created');

        Livewire::test(ListUsageLogs::class)->filterTable('jenis_aktivitas', 'error')
            ->assertCanSeeTableRecords([$err])->assertCanNotSeeTableRecords([$ok]);
    }

    public function test_LG03_urutan_default_terbaru_dulu(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('a');
        $lama = UsageLog::create(['id_user' => $u->id_user, 'jenis_aktivitas' => 'error', 'waktu' => now()->subDay()]);
        $baru = UsageLog::create(['id_user' => $u->id_user, 'jenis_aktivitas' => 'error', 'waktu' => now()]);

        Livewire::test(ListUsageLogs::class)->filterTable('jenis_aktivitas', 'error')
            ->assertCanSeeTableRecords([$baru, $lama], inOrder: true);
    }

    public function test_LG04_hapus_satu_log(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('a');
        $log = $this->createLog($u->id_user, 'error');

        Livewire::test(ListUsageLogs::class)->callTableAction(DeleteAction::class, $log);

        $this->assertNull(UsageLog::find($log->id_usage));
    }

    public function test_LG05_hapus_massal_log(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('a');
        $a = $this->createLog($u->id_user, 'error');
        $b = $this->createLog($u->id_user, 'error');
        $c = $this->createLog($u->id_user, 'error');

        Livewire::test(ListUsageLogs::class)->callTableBulkAction(DeleteBulkAction::class, [$a, $b]);

        $this->assertNull(UsageLog::find($a->id_usage));
        $this->assertNull(UsageLog::find($b->id_usage));
        $this->assertNotNull(UsageLog::find($c->id_usage));
    }

    public function test_LG06_log_hanya_dapat_dilihat_dan_dihapus(): void
    {
        $this->actingAsAdmin();
        $log = $this->createLog(null, 'error');

        $this->assertFalse(UsageLogResource::canCreate());
        $this->assertFalse(UsageLogResource::canEdit($log));
        $this->get('/admin/log-aktivitas/create')->assertNotFound();
    }

    public function test_LG07_log_tanpa_pemilik_tetap_tampil(): void
    {
        $this->actingAsAdmin();
        $log = $this->createLog(null, 'access_denied');

        Livewire::test(ListUsageLogs::class)->filterTable('jenis_aktivitas', 'access_denied')
            ->assertCanSeeTableRecords([$log]);
    }
}
