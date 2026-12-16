<?php

namespace Tests\Unit\Support;

use App\Models\ServiceCredential;
use App\Support\ServiceCredentialChecker;
use ArrayIterator;
use Carbon\Carbon;
use Illuminate\Support\Facades\DB;
use PHPUnit\Framework\Attributes\DataProvider;
use RuntimeException;
use Tests\Support\CreatesRecords;
use Tests\Support\FakesFirebase;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

class ServiceCredentialCheckerTest extends TestCase
{
    use CreatesRecords;
    use FakesFirebase;
    use UsesInMemoryDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        // Waktu dibekukan supaya batas "30 hari" bisa diuji tepat.
        $this->travelTo(Carbon::parse('2026-12-15 12:00:00'));
    }

    private function firebaseIsUp(): void
    {
        $this->firebase()->shouldReceive('listUsers')->with(1, 1)->andReturn(new ArrayIterator([]));
    }

    private function firebaseIsDown(): void
    {
        $this->firebase()->shouldReceive('listUsers')->andThrow(new RuntimeException('Firebase tidak terjangkau.'));
    }

    // ---------------------------------------------------------------- Firebase

    public function test_firebase_is_active_when_the_admin_sdk_responds(): void
    {
        $this->firebaseIsUp();

        $this->assertSame('aktif', ServiceCredentialChecker::check('Firebase Authentication'));
    }

    public function test_firebase_is_inactive_when_the_admin_sdk_throws(): void
    {
        $this->firebaseIsDown();

        $this->assertSame('nonaktif', ServiceCredentialChecker::check('Firebase Authentication'));
    }

    public function test_service_name_matching_is_case_insensitive(): void
    {
        $this->firebaseIsUp();

        $this->assertSame('aktif', ServiceCredentialChecker::check('FIREBASE auth'));
    }

    // ------------------------------------------------- OCR & TTS (dari usage_logs)

    /** @return array<string, array{string, string}> */
    public static function onDeviceServices(): array
    {
        return [
            'ML Kit' => ['Google ML Kit (OCR)', 'scan'],
            'OCR saja' => ['Layanan OCR', 'scan'],
            'flutter_tts' => ['flutter_tts', 'tts'],
        ];
    }

    #[DataProvider('onDeviceServices')]
    public function test_on_device_service_is_inactive_without_any_activity(string $nama, string $jenis): void
    {
        $this->assertSame('nonaktif', ServiceCredentialChecker::check($nama));
    }

    #[DataProvider('onDeviceServices')]
    public function test_on_device_service_is_active_with_recent_activity(string $nama, string $jenis): void
    {
        $this->makeUsageLog(null, $jenis, now()->subDays(3));

        $this->assertSame('aktif', ServiceCredentialChecker::check($nama));
    }

    #[DataProvider('onDeviceServices')]
    public function test_on_device_service_is_still_active_exactly_30_days_ago(string $nama, string $jenis): void
    {
        $this->makeUsageLog(null, $jenis, now()->subDays(ServiceCredentialChecker::RECENT_DAYS));

        $this->assertSame('aktif', ServiceCredentialChecker::check($nama));
    }

    #[DataProvider('onDeviceServices')]
    public function test_on_device_service_is_inactive_after_30_days_of_silence(string $nama, string $jenis): void
    {
        $this->makeUsageLog(null, $jenis, now()->subDays(ServiceCredentialChecker::RECENT_DAYS + 1));

        $this->assertSame('nonaktif', ServiceCredentialChecker::check($nama));
    }

    public function test_the_most_recent_activity_decides_not_the_oldest(): void
    {
        $this->makeUsageLog(null, 'scan', now()->subDays(90));
        $this->makeUsageLog(null, 'scan', now()->subDays(1));

        $this->assertSame('aktif', ServiceCredentialChecker::check('Google ML Kit (OCR)'));
    }

    public function test_activity_of_another_kind_does_not_count(): void
    {
        // Hanya ada aktivitas 'tts': OCR tidak boleh ikut dianggap aktif.
        $this->makeUsageLog(null, 'tts', now());

        $this->assertSame('nonaktif', ServiceCredentialChecker::check('Google ML Kit (OCR)'));
        $this->assertSame('aktif', ServiceCredentialChecker::check('flutter_tts'));
    }

    // ----------------------------------------------------------------- Backend

    public function test_backend_is_active_when_database_and_storage_are_healthy(): void
    {
        $this->assertSame('aktif', ServiceCredentialChecker::check('Backend API (Laravel)'));
    }

    public function test_laravel_in_the_name_is_enough_to_be_checked_as_backend(): void
    {
        $this->assertSame('aktif', ServiceCredentialChecker::check('Laravel Queue'));
    }

    public function test_backend_is_inactive_when_the_database_is_unreachable(): void
    {
        config(['database.connections.pgsql_admin' => [
            'driver' => 'sqlite',
            'database' => '/path/yang/tidak/ada/db.sqlite',
            'prefix' => '',
        ]]);
        DB::purge('pgsql_admin');

        $this->assertSame('nonaktif', ServiceCredentialChecker::check('Backend API (Laravel)'));
    }

    // ------------------------------------------------------------------ Lainnya

    public function test_unknown_service_is_inactive(): void
    {
        $this->assertSame('nonaktif', ServiceCredentialChecker::check('Layanan Tak Dikenal'));
    }

    public function test_check_all_updates_every_credential_row(): void
    {
        $this->firebaseIsUp();
        $this->makeUsageLog(null, 'scan', now()->subDay());

        $this->makeCredential(['nama_layanan' => 'Google ML Kit (OCR)', 'status' => 'nonaktif', 'tanggal_diperbarui' => now()->subYear()]);
        $this->makeCredential(['nama_layanan' => 'Firebase Authentication', 'status' => 'nonaktif', 'tanggal_diperbarui' => now()->subYear()]);
        $this->makeCredential(['nama_layanan' => 'flutter_tts', 'status' => 'aktif', 'tanggal_diperbarui' => now()->subYear()]);
        $this->makeCredential(['nama_layanan' => 'Backend API (Laravel)', 'status' => 'nonaktif', 'tanggal_diperbarui' => now()->subYear()]);

        ServiceCredentialChecker::checkAll();

        $status = ServiceCredential::pluck('status', 'nama_layanan')->all();
        $this->assertSame('aktif', $status['Google ML Kit (OCR)']);
        $this->assertSame('aktif', $status['Firebase Authentication']);
        $this->assertSame('nonaktif', $status['flutter_tts']);
        $this->assertSame('aktif', $status['Backend API (Laravel)']);

        foreach (ServiceCredential::all() as $credential) {
            $this->assertSame('2026-12-15 12:00:00', Carbon::parse($credential->tanggal_diperbarui)->format('Y-m-d H:i:s'));
        }
    }

    public function test_check_all_with_no_rows_does_nothing(): void
    {
        ServiceCredentialChecker::checkAll();

        $this->assertSame(0, ServiceCredential::count());
    }
}
