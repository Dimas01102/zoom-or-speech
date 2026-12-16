<?php

namespace Tests\Feature\Admin;

use App\Filament\Resources\KontenResource;
use App\Filament\Resources\KontenResource\Pages\CreateKonten;
use App\Filament\Resources\KontenResource\Pages\EditKonten;
use App\Filament\Resources\KontenResource\Pages\ListKonten;
use App\Models\Konten;
use App\Models\UsageLog;
use Filament\Tables\Actions\DeleteAction;
use Livewire\Livewire;
use Tests\Support\CleansJelasData;
use Tests\TestCase;

class KontenResourceTest extends TestCase
{
    use CleansJelasData;

    private function logCount(string $jenis): int
    {
        return UsageLog::where('jenis_aktivitas', $jenis)->count();
    }

    public function test_KN01_daftar_menampilkan_konten(): void
    {
        $this->actingAsAdmin();
        $a = $this->createKonten('satu');
        $b = $this->createKonten('dua');

        Livewire::test(ListKonten::class)->assertSuccessful()->assertCanSeeTableRecords([$a, $b]);
    }

    public function test_KN02_pencarian_berdasarkan_judul(): void
    {
        $this->actingAsAdmin();
        $a = $this->createKonten('kucing');
        $b = $this->createKonten('anjing');

        Livewire::test(ListKonten::class)
            ->searchTable($a->judul)
            ->assertCanSeeTableRecords([$a])
            ->assertCanNotSeeTableRecords([$b]);
    }

    public function test_KN03_tambah_konten_berhasil_dan_mengisi_diperbarui_oleh(): void
    {
        $admin = $this->actingAsAdmin();
        $judul = $this->tag.' baru';

        Livewire::test(CreateKonten::class)
            ->fillForm(['judul' => $judul, 'video' => 'https://youtu.be/abc', 'deskripsi' => 'tags: A\n\nisi'])
            ->call('create')
            ->assertHasNoFormErrors();

        $this->assertDatabaseHas('konten', ['judul' => $judul, 'diperbarui_oleh' => $admin->username]);
    }

    public function test_KN04_tambah_konten_tercatat_di_log(): void
    {
        $this->actingAsAdmin();
        $sebelum = $this->logCount('konten_created');

        Livewire::test(CreateKonten::class)
            ->fillForm(['judul' => $this->tag.' log', 'video' => 'https://youtu.be/abc', 'deskripsi' => 'isi'])
            ->call('create');

        $this->assertSame($sebelum + 1, $this->logCount('konten_created'));
    }

    public function test_KN05_validasi_form_kosong(): void
    {
        $this->actingAsAdmin();

        Livewire::test(CreateKonten::class)
            ->fillForm(['judul' => '', 'video' => '', 'deskripsi' => ''])
            ->call('create')
            ->assertHasFormErrors(['judul' => 'required', 'video' => 'required', 'deskripsi' => 'required']);
    }

    public function test_KN06_link_video_harus_url(): void
    {
        $this->actingAsAdmin();

        Livewire::test(CreateKonten::class)
            ->fillForm(['judul' => $this->tag.' x', 'video' => 'bukan-url', 'deskripsi' => 'isi'])
            ->call('create')
            ->assertHasFormErrors(['video' => 'url']);
    }

    public function test_KN07_judul_maksimal_255_karakter(): void
    {
        $this->actingAsAdmin();

        Livewire::test(CreateKonten::class)
            ->fillForm(['judul' => str_repeat('x', 256), 'video' => 'https://youtu.be/abc', 'deskripsi' => 'isi'])
            ->call('create')
            ->assertHasFormErrors(['judul' => 'max']);
    }

    public function test_KN08_form_ubah_terisi_data_lama(): void
    {
        $this->actingAsAdmin();
        $k = $this->createKonten('lama');

        Livewire::test(EditKonten::class, ['record' => $k->getRouteKey()])
            ->assertFormSet(['judul' => $k->judul, 'video' => $k->video, 'deskripsi' => $k->deskripsi]);
    }

    public function test_KN09_ubah_konten_berhasil_dan_tercatat(): void
    {
        $admin = $this->actingAsAdmin();
        $k = $this->createKonten('ubah');
        $sebelum = $this->logCount('konten_updated');

        Livewire::test(EditKonten::class, ['record' => $k->getRouteKey()])
            ->fillForm(['judul' => $this->tag.' sudah diubah'])
            ->call('save')
            ->assertHasNoFormErrors();

        $this->assertDatabaseHas('konten', ['id_konten' => $k->id_konten, 'judul' => $this->tag.' sudah diubah', 'diperbarui_oleh' => $admin->username]);
        $this->assertSame($sebelum + 1, $this->logCount('konten_updated'));
    }

    public function test_KN10_hapus_dari_tabel_berhasil_dan_tercatat(): void
    {
        $this->actingAsAdmin();
        $k = $this->createKonten('hapus');
        $sebelum = $this->logCount('konten_deleted');

        Livewire::test(ListKonten::class)->callTableAction(DeleteAction::class, $k);

        $this->assertModelMissing($k);
        $this->assertSame($sebelum + 1, $this->logCount('konten_deleted'));
    }

    public function test_KN11_hapus_dari_halaman_ubah_berhasil_dan_tercatat(): void
    {
        $this->actingAsAdmin();
        $k = $this->createKonten('hapus2');
        $sebelum = $this->logCount('konten_deleted');

        Livewire::test(EditKonten::class, ['record' => $k->getRouteKey()])
            ->callAction(\Filament\Actions\DeleteAction::class);

        $this->assertModelMissing($k);
        $this->assertSame($sebelum + 1, $this->logCount('konten_deleted'));
    }

    public function test_KN12_urutan_default_terbaru_diperbarui_dulu(): void
    {
        $this->actingAsAdmin();
        $lama = $this->createKonten('lama2');
        $baru = $this->createKonten('baru2');
        \Illuminate\Support\Facades\DB::connection('pgsql_admin')->table('konten')
            ->where('id_konten', $lama->id_konten)->update(['updated_at' => now()->subDays(2)]);

        Livewire::test(ListKonten::class)->assertCanSeeTableRecords([$baru, $lama], inOrder: true);
    }

    public function test_KN13_resource_mempunyai_halaman_tambah_dan_ubah(): void
    {
        $this->assertArrayHasKey('create', KontenResource::getPages());
        $this->assertArrayHasKey('edit', KontenResource::getPages());
        $this->assertSame('konten', (new \ReflectionClass(KontenResource::class))->getProperty('slug')->getValue());
    }

    public function test_KN14_model_konten_menolak_mass_assignment_kolom_lain(): void
    {
        $k = new Konten(['judul' => 'a', 'id_konten' => 999, 'bukan_kolom' => 'x']);

        $this->assertNull($k->id_konten);
        $this->assertNull($k->bukan_kolom);
    }
}
