<?php

namespace Tests\Feature\Admin;

use App\Filament\Resources\HistoryResource;
use App\Filament\Resources\HistoryResource\Pages\ListHistories;
use Filament\Tables\Actions\ViewAction;
use Livewire\Livewire;
use Tests\Support\CleansJelasData;
use Tests\TestCase;

class HistoryResourceTest extends TestCase
{
    use CleansJelasData;

    public function test_RW01_daftar_menampilkan_riwayat(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('a', 'Budi RW');
        $a = $this->createHistory($u, 'zoom', 'teks zoom');
        $b = $this->createHistory($u, 'tts', 'teks suara');

        Livewire::test(ListHistories::class)->assertSuccessful()->assertCanSeeTableRecords([$a, $b]);
    }

    public function test_RW02_pencarian_berdasarkan_nama_pengguna(): void
    {
        $this->actingAsAdmin();
        $a = $this->createHistory($this->createUser('a', 'Budi RW Unik'), 'zoom', 'x1');
        $b = $this->createHistory($this->createUser('b', 'Ani RW Lain'), 'zoom', 'x2');

        Livewire::test(ListHistories::class)->searchTable('Budi RW Unik')
            ->assertCanSeeTableRecords([$a])->assertCanNotSeeTableRecords([$b]);
    }

    public function test_RW03_pencarian_berdasarkan_teks_hasil(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('a');
        $a = $this->createHistory($u, 'zoom', 'kalimat-yang-unik-rw-123');
        $b = $this->createHistory($u, 'zoom', 'kalimat lain');

        Livewire::test(ListHistories::class)->searchTable('kalimat-yang-unik-rw-123')
            ->assertCanSeeTableRecords([$a])->assertCanNotSeeTableRecords([$b]);
    }

    public function test_RW04_filter_tipe(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('a');
        $zoom = $this->createHistory($u, 'zoom', 'z');
        $tts = $this->createHistory($u, 'tts', 't');

        Livewire::test(ListHistories::class)->filterTable('type', 'zoom')
            ->assertCanSeeTableRecords([$zoom])->assertCanNotSeeTableRecords([$tts]);
        Livewire::test(ListHistories::class)->filterTable('type', 'tts')
            ->assertCanSeeTableRecords([$tts])->assertCanNotSeeTableRecords([$zoom]);
    }

    public function test_RW05_filter_pengguna(): void
    {
        $this->actingAsAdmin();
        $a = $this->createUser('a');
        $b = $this->createUser('b');
        $ha = $this->createHistory($a, 'zoom', 'milik a');
        $hb = $this->createHistory($b, 'zoom', 'milik b');

        Livewire::test(ListHistories::class)->filterTable('id_user', $a->id_user)
            ->assertCanSeeTableRecords([$ha])->assertCanNotSeeTableRecords([$hb]);
    }

    public function test_RW06_urutan_default_terbaru_dulu(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('a');
        $lama = \App\Models\History::create(['id_user' => $u->id_user, 'waktu_scan' => now()->subDay(), 'type' => 'zoom', 'teks_hasil' => 'lama']);
        $baru = \App\Models\History::create(['id_user' => $u->id_user, 'waktu_scan' => now(), 'type' => 'zoom', 'teks_hasil' => 'baru']);

        Livewire::test(ListHistories::class)->assertCanSeeTableRecords([$baru, $lama], inOrder: true);
    }

    public function test_RW07_aksi_lihat_menampilkan_detail(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('a', 'Budi Detail', 'detail@example.com');
        $h = $this->createHistory($u, 'zoom', 'isi hasil ocr rw');

        Livewire::test(ListHistories::class)
            ->mountTableAction(ViewAction::class, $h)
            ->assertSee('Budi Detail')
            ->assertSee('isi hasil ocr rw');
    }

    public function test_RW08_riwayat_hanya_dapat_dilihat(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('a');
        $h = $this->createHistory($u);

        $this->assertFalse(HistoryResource::canCreate());
        $this->assertFalse(HistoryResource::canEdit($h));
        $this->assertFalse(HistoryResource::canDelete($h));
        $this->get('/admin/riwayat/create')->assertNotFound();
    }

    public function test_RW09_halaman_riwayat_butuh_login_admin(): void
    {
        $this->get('/admin/riwayat')->assertRedirect('/admin/login');
    }
}
