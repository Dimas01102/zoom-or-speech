<?php

namespace Tests\Feature\AdminApi;

use App\Models\Admin;
use App\Models\Konten;
use App\Models\ServiceCredential;
use App\Models\UsageLog;
use App\Models\User;
use Illuminate\Support\Facades\Hash;
use Tests\Support\CleansJelasData;
use Tests\Support\ChecksPrivileges;
use Tests\TestCase;

/**
 * Endpoint /admin-api/* (guard admin, session). Catatan: DELETE /admin-api/usage-log (purge) SENGAJA
 * tidak dipanggil karena menghapus SEMUA log di database.
 */
class AdminApiTest extends TestCase
{
    use CleansJelasData, ChecksPrivileges;

    public static function endpointAdmin(): array
    {
        return [
            ['GET', '/admin-api/dashboard'], ['GET', '/admin-api/tutorial'], ['POST', '/admin-api/tutorial'],
            ['PUT', '/admin-api/tutorial/1'], ['DELETE', '/admin-api/tutorial/1'],
            ['GET', '/admin-api/user-setting'], ['GET', '/admin-api/user-setting/1'], ['PUT', '/admin-api/user-setting/1'],
            ['GET', '/admin-api/user'], ['GET', '/admin-api/user/1'], ['PUT', '/admin-api/user/1'], ['DELETE', '/admin-api/user/1'],
            ['GET', '/admin-api/history'], ['GET', '/admin-api/history/user/1'],
            ['GET', '/admin-api/usage-log'], ['GET', '/admin-api/usage-log/errors'], ['DELETE', '/admin-api/usage-log/1'],
            ['DELETE', '/admin-api/usage-log'],
            ['GET', '/admin-api/service-credential'], ['POST', '/admin-api/service-credential'],
            ['GET', '/admin-api/admin-account'], ['POST', '/admin-api/admin-account'],
        ];
    }

    /** @dataProvider endpointAdmin */
    public function test_AA01_semua_endpoint_admin_menolak_tamu(string $method, string $uri): void
    {
        $this->json($method, $uri)->assertStatus(401);
    }

    public function test_AA02_pengguna_mobile_tidak_bisa_memakai_endpoint_admin(): void
    {
        $user = $this->createUser('mobile');

        $this->actingAs($user, 'user')->getJson('/admin-api/user')->assertStatus(401);
    }

    // ---------------------------------------------------------------- dashboard
    public function test_AA03_dashboard_memuat_statistik(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('a');
        $this->createHistory($u, 'zoom');
        $this->createHistory($u, 'tts');

        $this->getJson('/admin-api/dashboard')->assertOk()
            ->assertJsonStructure(['scan_by_type' => ['zoom', 'tts'], 'total_errors', 'total_activity'])
            ->assertJsonPath('scan_by_type.zoom', \App\Models\History::where('type', 'zoom')->count())
            ->assertJsonPath('scan_by_type.tts', \App\Models\History::where('type', 'tts')->count());
    }

    // ---------------------------------------------------------------- tutorial
    public function test_AA04_tutorial_index_memuat_konten(): void
    {
        $this->actingAsAdmin();
        $k = $this->createKonten('api-index');

        $this->getJson('/admin-api/tutorial')->assertOk()->assertJsonFragment(['judul' => $k->judul]);
    }

    public function test_AA05_tutorial_tambah_berhasil_dan_tercatat(): void
    {
        $admin = $this->actingAsAdmin();
        $sebelum = UsageLog::where('jenis_aktivitas', 'konten_created')->count();

        $this->postJson('/admin-api/tutorial', ['judul' => $this->tag.' api', 'deskripsi' => 'isi', 'video' => 'https://youtu.be/abc'])
            ->assertStatus(201)->assertJsonFragment(['diperbarui_oleh' => $admin->username]);

        $this->assertSame($sebelum + 1, UsageLog::where('jenis_aktivitas', 'konten_created')->count());
    }

    public function test_AA06_tutorial_validasi(): void
    {
        $this->actingAsAdmin();

        $this->postJson('/admin-api/tutorial', [])->assertStatus(422)
            ->assertJsonValidationErrors(['judul', 'deskripsi', 'video']);
        $this->postJson('/admin-api/tutorial', ['judul' => 'x', 'deskripsi' => 'y', 'video' => 'bukan-url'])
            ->assertStatus(422)->assertJsonValidationErrors('video');
    }

    public function test_AA07_tutorial_ubah_sebagian_field(): void
    {
        $this->actingAsAdmin();
        $k = $this->createKonten('api-ubah');

        $this->putJson('/admin-api/tutorial/'.$k->id_konten, ['judul' => $this->tag.' diubah'])
            ->assertOk()->assertJson(['success' => true]);

        $k->refresh();
        $this->assertSame($this->tag.' diubah', $k->judul);
        $this->assertSame('deskripsi uji', $k->deskripsi);
    }

    public function test_AA08_tutorial_hapus(): void
    {
        $this->actingAsAdmin();
        $k = $this->createKonten('api-hapus');

        $this->deleteJson('/admin-api/tutorial/'.$k->id_konten)->assertOk();

        $this->assertModelMissing($k);
        $this->deleteJson('/admin-api/tutorial/'.$k->id_konten)->assertStatus(404);
    }

    // ---------------------------------------------------------------- user
    public function test_AA09_user_index_show(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('a', 'Budi API');

        $this->getJson('/admin-api/user')->assertOk()->assertJsonFragment(['username' => 'Budi API']);
        $this->getJson('/admin-api/user/'.$u->id_user)->assertOk()->assertJsonFragment(['firebase_uid' => $u->firebase_uid]);
        $this->getJson('/admin-api/user/99999999')->assertStatus(404);
    }

    public function test_AA10_user_ubah_dan_validasi(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('a', 'Lama');

        $this->putJson('/admin-api/user/'.$u->id_user, ['username' => 'Baru', 'email' => 'baru@example.com'])->assertOk();
        $this->assertSame('Baru', $u->refresh()->username);

        $this->putJson('/admin-api/user/'.$u->id_user, ['email' => 'bukan-email'])
            ->assertStatus(422)->assertJsonValidationErrors('email');
        $this->assertDatabaseHas('usage_logs', ['id_user' => $u->id_user, 'jenis_aktivitas' => 'user_updated'], 'pgsql_lansia');
    }

    public function test_AA11_user_hapus_tercatat(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('a');
        $id = $u->id_user;

        $this->deleteJson('/admin-api/user/'.$id)->assertOk();

        $this->assertModelMissing($u);
        $this->assertDatabaseHas('usage_logs', ['jenis_aktivitas' => 'user_deleted'], 'pgsql_lansia');
    }

    public function test_AA12_user_tidak_bisa_dibuat_lewat_admin_api(): void
    {
        $this->actingAsAdmin();

        $this->assertContains($this->postJson('/admin-api/user', ['username' => 'x'])->status(), [404, 405]);
    }

    // ---------------------------------------------------------------- user-setting
    public function test_AA13_user_setting_lihat_dan_ubah(): void
    {
        $this->actingAsAdmin();
        $s = $this->createSetting($this->createUser('a'), 'id', 0.5);

        $this->getJson('/admin-api/user-setting')->assertOk();
        $this->getJson('/admin-api/user-setting/'.$s->id_setting)->assertOk()->assertJsonFragment(['bahasa' => 'id']);

        $this->putJson('/admin-api/user-setting/'.$s->id_setting, ['bahasa' => 'en', 'kecepatan_suara' => 0.75])->assertOk();
        $this->assertSame('en', $s->refresh()->bahasa);
    }

    public function test_AA14_user_setting_validasi(): void
    {
        $this->actingAsAdmin();
        $s = $this->createSetting($this->createUser('a'));

        $this->putJson('/admin-api/user-setting/'.$s->id_setting, ['bahasa' => 'fr'])->assertStatus(422);
        $this->putJson('/admin-api/user-setting/'.$s->id_setting, ['kecepatan_suara' => 2])->assertStatus(422);
        $this->putJson('/admin-api/user-setting/'.$s->id_setting, ['kecepatan_suara' => 0.01])->assertStatus(422);
    }

    // ---------------------------------------------------------------- history & usage-log
    public function test_AA15_history_semua_dan_per_user(): void
    {
        $this->actingAsAdmin();
        $a = $this->createUser('a');
        $b = $this->createUser('b');
        $this->createHistory($a, 'zoom', 'milik-a-api');
        $this->createHistory($b, 'zoom', 'milik-b-api');

        $this->getJson('/admin-api/history')->assertOk()->assertJsonFragment(['teks_hasil' => 'milik-a-api']);
        $res = $this->getJson('/admin-api/history/user/'.$a->id_user)->assertOk();
        $res->assertJsonFragment(['teks_hasil' => 'milik-a-api']);
        $this->assertStringNotContainsString('milik-b-api', $res->getContent());
    }

    public function test_AA16_usage_log_index_dan_errors(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('a');
        $this->createLog($u->id_user, 'error');
        $this->createLog($u->id_user, 'history_created');

        $this->getJson('/admin-api/usage-log')->assertOk();
        $errors = $this->getJson('/admin-api/usage-log/errors')->assertOk()->json();
        $this->assertNotEmpty($errors);
        foreach ($errors as $row) {
            $this->assertSame('error', $row['jenis_aktivitas']);
        }
    }

    public function test_AA17_usage_log_hapus_satu(): void
    {
        $this->actingAsAdmin();
        $log = $this->createLog($this->createUser('a')->id_user, 'error');

        $this->deleteJson('/admin-api/usage-log/'.$log->id_usage)->assertOk();

        $this->assertNull(UsageLog::find($log->id_usage));
    }

    // ---------------------------------------------------------------- service-credential
    public function test_AA18_service_credential_index_dan_ubah(): void
    {
        $this->actingAsAdmin();
        $k = ServiceCredential::first() ?? $this->markTestSkipped('ServiceCredentialSeeder belum dijalankan.');
        $asli = $k->nama_layanan;

        $this->getJson('/admin-api/service-credential')->assertOk()->assertJsonFragment(['nama_layanan' => $asli]);
        try {
            $this->putJson('/admin-api/service-credential/'.$k->getKey(), ['nama_layanan' => $asli.' (uji)'])->assertOk();
            $this->assertSame($asli.' (uji)', $k->refresh()->nama_layanan);
        } finally {
            ServiceCredential::where($k->getKeyName(), $k->getKey())->update(['nama_layanan' => $asli]);
        }
    }

    public function test_AA19_service_credential_tambah_dan_hapus_butuh_hak_insert_delete(): void
    {
        $this->actingAsAdmin();
        foreach (['INSERT', 'DELETE'] as $p) {
            if (! $this->hasPrivilege('svc_admin', 'service_credentials', $p)) {
                $this->markTestSkipped("svc_admin tidak punya $p pada service_credentials (lihat AppRequiredPrivilegesTest).");
            }
        }

        $res = $this->postJson('/admin-api/service-credential', ['nama_layanan' => $this->tag.' layanan', 'status' => 'aktif'])
            ->assertStatus(201);
        $this->deleteJson('/admin-api/service-credential/'.$res->json((new ServiceCredential)->getKeyName()))->assertOk();
    }

    public function test_AA20_service_credential_validasi(): void
    {
        $this->actingAsAdmin();

        $this->postJson('/admin-api/service-credential', [])->assertStatus(422)
            ->assertJsonValidationErrors(['nama_layanan', 'status']);
    }

    // ---------------------------------------------------------------- admin-account
    public function test_AA21_admin_account_index_tanpa_password(): void
    {
        $me = $this->actingAsAdmin();

        $res = $this->getJson('/admin-api/admin-account')->assertOk();
        $res->assertJsonFragment(['username' => $me->username]);
        $this->assertStringNotContainsString('password', $res->getContent());
    }

    public function test_AA22_admin_account_tambah_validasi_dan_hash(): void
    {
        $me = $this->actingAsAdmin();

        $this->postJson('/admin-api/admin-account', [])->assertStatus(422)->assertJsonValidationErrors(['username', 'password']);
        $this->postJson('/admin-api/admin-account', ['username' => $me->username, 'password' => 'password123'])
            ->assertStatus(422)->assertJsonValidationErrors('username');
        $this->postJson('/admin-api/admin-account', ['username' => $this->tag.'_x', 'password' => 'pendek'])
            ->assertStatus(422)->assertJsonValidationErrors('password');

        $id = $this->postJson('/admin-api/admin-account', ['username' => $this->tag.'_ok', 'password' => 'password123'])
            ->assertStatus(201)->json('id_admin');
        $this->assertTrue(Hash::check('password123', Admin::find($id)->password));
    }

    public function test_AA23_admin_account_ubah(): void
    {
        $this->actingAsAdmin();
        $a = $this->createAdmin('ubah');

        $this->putJson('/admin-api/admin-account/'.$a->id_admin, ['username' => $this->tag.'_baru', 'password' => 'passwordbaru1'])->assertOk();

        $a->refresh();
        $this->assertSame($this->tag.'_baru', $a->username);
        $this->assertTrue(Hash::check('passwordbaru1', $a->password));
    }

    public function test_AA24_admin_account_hapus_admin_lain_tanpa_logout(): void
    {
        $this->actingAsAdmin();
        $lain = $this->createAdmin('hapus');

        $this->deleteJson('/admin-api/admin-account/'.$lain->id_admin)->assertOk()->assertJson(['force_logout' => false]);

        $this->assertModelMissing($lain);
    }

    public function test_AA25_admin_account_hapus_diri_sendiri_memaksa_logout(): void
    {
        $me = $this->actingAsAdmin();
        $this->createAdmin('cadangan');

        $this->deleteJson('/admin-api/admin-account/'.$me->id_admin)->assertOk()->assertJson(['force_logout' => true]);

        $this->assertModelMissing($me);
    }
}
