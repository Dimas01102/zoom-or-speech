<?php

namespace Tests\Feature\Support;

use App\Support\ServiceCredentialChecker;
use Kreait\Firebase\Contract\Auth as FirebaseAuth;
use Mockery;
use Tests\Support\CleansJelasData;
use Tests\TestCase;

class ServiceCredentialCheckerTest extends TestCase
{
    use CleansJelasData;

    private function firebase(bool $sehat): void
    {
        $auth = Mockery::mock(FirebaseAuth::class);
        $sehat
            ? $auth->shouldReceive('listUsers')->andReturn(new \ArrayIterator([]))
            : $auth->shouldReceive('listUsers')->andThrow(new \RuntimeException('mati'));
        $this->app->instance(FirebaseAuth::class, $auth);
    }

    public function test_CK01_firebase_aktif_bila_sdk_merespons(): void
    {
        $this->firebase(true);

        $this->assertSame('aktif', ServiceCredentialChecker::check('Firebase Authentication'));
    }

    public function test_CK02_firebase_nonaktif_bila_sdk_error(): void
    {
        $this->firebase(false);

        $this->assertSame('nonaktif', ServiceCredentialChecker::check('Firebase Authentication'));
    }

    public function test_CK03_backend_aktif_bila_database_dan_storage_sehat(): void
    {
        $this->assertSame('aktif', ServiceCredentialChecker::check('Backend API (Laravel)'));
    }

    public function test_CK04_nama_layanan_tidak_dikenal_nonaktif(): void
    {
        $this->assertSame('nonaktif', ServiceCredentialChecker::check('Layanan Asing'));
    }

    public function test_CK05_pencocokan_nama_tidak_peka_huruf_besar_kecil(): void
    {
        $this->firebase(true);

        $this->assertSame('aktif', ServiceCredentialChecker::check('FIREBASE auth'));
        $this->assertSame('aktif', ServiceCredentialChecker::check('BACKEND'));
    }

    public function test_CK06_ocr_aktif_bila_ada_aktivitas_scan_baru(): void
    {
        $this->createLog($this->createUser('a')->id_user, 'scan');

        $this->assertSame('aktif', ServiceCredentialChecker::check('Google ML Kit (OCR)'));
    }

    public function test_CK07_tts_aktif_bila_ada_aktivitas_tts_baru(): void
    {
        $this->createLog($this->createUser('a')->id_user, 'tts');

        $this->assertSame('aktif', ServiceCredentialChecker::check('flutter_tts'));
    }

    public function test_CK08_ambang_aktivitas_30_hari(): void
    {
        $this->assertSame(30, ServiceCredentialChecker::RECENT_DAYS);
    }

    public function test_CK09_check_all_memperbarui_status_dan_waktu(): void
    {
        $this->firebase(true);
        $k = \App\Models\ServiceCredential::first() ?? $this->markTestSkipped('ServiceCredentialSeeder belum dijalankan.');

        ServiceCredentialChecker::checkAll();

        $k->refresh();
        $this->assertContains($k->status, ['aktif', 'nonaktif']);
        $this->assertNotNull($k->tanggal_diperbarui);
    }
}
