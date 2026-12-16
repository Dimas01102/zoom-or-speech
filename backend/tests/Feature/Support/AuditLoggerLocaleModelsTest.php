<?php

namespace Tests\Feature\Support;

use App\Models\History;
use App\Models\UsageLog;
use App\Models\User;
use App\Models\UserSetting;
use App\Support\AuditLogger;
use Illuminate\Support\Carbon;
use Tests\Support\CleansJelasData;
use Tests\TestCase;

class AuditLoggerLocaleModelsTest extends TestCase
{
    use CleansJelasData;

    // ---------------------------------------------------------------- AuditLogger
    public function test_AL01_catat_aktivitas_dengan_pemilik(): void
    {
        $u = $this->createUser('a');

        AuditLogger::log($u->id_user, 'history_created');

        $this->assertDatabaseHas('usage_logs', ['id_user' => $u->id_user, 'jenis_aktivitas' => 'history_created'], 'pgsql_lansia');
    }

    public function test_AL02_catat_aktivitas_tanpa_pemilik(): void
    {
        AuditLogger::log(null, 'konten_created');

        $this->assertTrue(UsageLog::whereNull('id_user')->where('jenis_aktivitas', 'konten_created')
            ->where('waktu', '>=', $this->startedAt)->exists());
    }

    public function test_AL03_waktu_diisi_otomatis_saat_ini(): void
    {
        $u = $this->createUser('a');
        AuditLogger::log($u->id_user, 'error');

        $log = UsageLog::where('id_user', $u->id_user)->firstOrFail();

        $this->assertInstanceOf(Carbon::class, $log->waktu);
        $this->assertTrue($log->waktu->diffInSeconds(now()) < 30);
    }

    // ---------------------------------------------------------------- Pengalih bahasa panel
    public function test_LC01_ganti_ke_english_menyimpan_session_dan_cookie(): void
    {
        $this->get('/admin/locale/en')->assertRedirect()
            ->assertSessionHas('locale', 'en')->assertCookie('app_locale');
    }

    public function test_LC02_ganti_ke_indonesia(): void
    {
        $this->get('/admin/locale/id')->assertRedirect()->assertSessionHas('locale', 'id');
    }

    public function test_LC03_kode_bahasa_tidak_dikenal_404(): void
    {
        $this->get('/admin/locale/fr')->assertNotFound();
        $this->get('/admin/locale/%3Cscript%3E')->assertNotFound();
    }

    public function test_LC04_cookie_dipakai_saat_session_kosong(): void
    {
        $this->disableCookieEncryption();

        $this->withCookie('app_locale', 'en')->get('/admin/login')->assertSee('lang="en"', false);
    }

    public function test_LC05_session_didahulukan_dari_cookie(): void
    {
        $this->disableCookieEncryption();

        $this->withCookie('app_locale', 'en')->withSession(['locale' => 'id'])
            ->get('/admin/login')->assertSee('lang="id"', false);
    }

    public function test_LC06_halaman_login_berbahasa_inggris(): void
    {
        $this->withSession(['locale' => 'en'])->get('/admin/login')->assertSee('Enter your username');
    }

    public function test_LC07_halaman_login_berbahasa_indonesia(): void
    {
        $this->withSession(['locale' => 'id'])->get('/admin/login')->assertSee('Masukkan username Anda');
    }

    // ---------------------------------------------------------------- Model & relasi
    public function test_MD01_history_punya_relasi_ke_user(): void
    {
        $u = $this->createUser('a', 'Budi Model');
        $h = $this->createHistory($u);

        $this->assertSame('Budi Model', $h->user->username);
    }

    public function test_MD02_user_setting_punya_relasi_ke_user(): void
    {
        $u = $this->createUser('a', 'Ani Model');
        $s = $this->createSetting($u);

        $this->assertSame('Ani Model', $s->user->username);
    }

    public function test_MD03_cast_tipe_data(): void
    {
        $u = $this->createUser('a');
        $h = $this->createHistory($u);
        $s = $this->createSetting($u, 'id', 0.5);
        $l = $this->createLog($u->id_user, 'error');

        $this->assertInstanceOf(Carbon::class, $h->fresh()->waktu_scan);
        $this->assertIsFloat($s->fresh()->kecepatan_suara);
        $this->assertInstanceOf(Carbon::class, $l->fresh()->waktu);
    }

    public function test_MD04_firebase_uid_harus_unik(): void
    {
        $this->createUser('dup');

        $this->expectException(\Illuminate\Database\UniqueConstraintViolationException::class);
        $this->createUser('dup');
    }

    public function test_MD05_type_history_hanya_zoom_atau_tts(): void
    {
        $u = $this->createUser('a');

        $this->expectException(\Illuminate\Database\QueryException::class);
        History::create(['id_user' => $u->id_user, 'waktu_scan' => now(), 'type' => 'video', 'teks_hasil' => 'x']);
    }

    public function test_MD06_mass_assignment_user_melindungi_id(): void
    {
        $u = new User(['username' => 'x', 'id_user' => 99]);

        $this->assertNull($u->id_user);
    }

    public function test_MD07_setting_default_bahasa_dan_kecepatan(): void
    {
        $u = $this->createUser('a');
        $s = UserSetting::firstOrCreate(['id_setting' => $u->id_user], ['kecepatan_suara' => 0.5, 'bahasa' => 'id']);

        $this->assertSame('id', $s->bahasa);
        $this->assertEqualsWithDelta(0.5, (float) $s->kecepatan_suara, 0.0001);
    }
}
