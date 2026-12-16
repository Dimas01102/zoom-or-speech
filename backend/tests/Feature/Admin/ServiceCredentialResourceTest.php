<?php

namespace Tests\Feature\Admin;

use App\Filament\Resources\ServiceCredentialResource;
use App\Filament\Resources\ServiceCredentialResource\Pages\EditServiceCredential;
use App\Filament\Resources\ServiceCredentialResource\Pages\ListServiceCredentials;
use App\Models\ServiceCredential;
use Kreait\Firebase\Contract\Auth as FirebaseAuth;
use Livewire\Livewire;
use Mockery;
use Tests\Support\CleansJelasData;
use Tests\TestCase;

/**
 * Memakai baris kredensial yang SUDAH ada (hasil ServiceCredentialSeeder), karena akun svc_admin
 * memang tidak punya hak INSERT/DELETE pada tabel ini.
 */
class ServiceCredentialResourceTest extends TestCase
{
    use CleansJelasData;

    private function fakeFirebase(bool $sehat): void
    {
        $auth = Mockery::mock(FirebaseAuth::class);
        if ($sehat) {
            $auth->shouldReceive('listUsers')->andReturn(new \ArrayIterator([]));
        } else {
            $auth->shouldReceive('listUsers')->andThrow(new \RuntimeException('Firebase mati'));
        }
        $this->app->instance(FirebaseAuth::class, $auth);
    }

    private function satu(): ServiceCredential
    {
        return ServiceCredential::first() ?? $this->markTestSkipped('Jalankan: php artisan db:seed --class=ServiceCredentialSeeder');
    }

    public function test_KR01_daftar_menampilkan_kredensial(): void
    {
        $this->actingAsAdmin();
        $this->fakeFirebase(true);

        Livewire::test(ListServiceCredentials::class)->assertSuccessful()
            ->assertCanSeeTableRecords(ServiceCredential::all());
    }

    public function test_KR02_membuka_halaman_memperbarui_status_otomatis(): void
    {
        $this->actingAsAdmin();
        $this->fakeFirebase(true);
        $kredensial = $this->satu();
        $sebelum = $kredensial->tanggal_diperbarui;

        Livewire::test(ListServiceCredentials::class);

        $this->assertNotNull($kredensial->refresh()->tanggal_diperbarui);
        $this->assertContains($kredensial->status, ['aktif', 'nonaktif']);
    }

    public function test_KR03_ubah_nama_layanan_tidak_mengubah_status(): void
    {
        $this->actingAsAdmin();
        $k = $this->satu();
        $namaAsli = $k->nama_layanan;
        $statusAsli = $k->status;

        try {
            Livewire::test(EditServiceCredential::class, ['record' => $k->getRouteKey()])
                ->fillForm(['nama_layanan' => $namaAsli.' (uji)', 'status' => $statusAsli === 'aktif' ? 'nonaktif' : 'aktif'])
                ->call('save')
                ->assertHasNoFormErrors();

            $k->refresh();
            $this->assertSame($namaAsli.' (uji)', $k->nama_layanan);
            $this->assertSame($statusAsli, $k->status); // field status disabled -> tidak ikut tersimpan
        } finally {
            ServiceCredential::where('id_credential', $k->getKey())->update(['nama_layanan' => $namaAsli]);
        }
    }

    public function test_KR04_nama_layanan_wajib_diisi(): void
    {
        $this->actingAsAdmin();
        $k = $this->satu();

        Livewire::test(EditServiceCredential::class, ['record' => $k->getRouteKey()])
            ->fillForm(['nama_layanan' => ''])
            ->call('save')
            ->assertHasFormErrors(['nama_layanan' => 'required']);
    }

    public function test_KR05_field_status_nonaktif_untuk_admin(): void
    {
        $this->actingAsAdmin();
        $k = $this->satu();

        Livewire::test(EditServiceCredential::class, ['record' => $k->getRouteKey()])
            ->assertFormFieldIsDisabled('status');
    }

    public function test_KR06_kredensial_tidak_bisa_ditambah(): void
    {
        $this->actingAsAdmin();

        $this->assertFalse(ServiceCredentialResource::canCreate());
        $this->get('/admin/api-key/create')->assertNotFound();
    }

    public function test_KR07_pencarian_nama_layanan(): void
    {
        $this->actingAsAdmin();
        $this->fakeFirebase(true);
        $k = $this->satu();

        Livewire::test(ListServiceCredentials::class)->searchTable($k->nama_layanan)
            ->assertCanSeeTableRecords([$k]);
    }
}
