<?php

namespace Tests\Feature\Security;

use Tests\Support\ChecksPrivileges;
use Tests\TestCase;

/**
 * Prinsip LEAST PRIVILEGE di PostgreSQL. Dua file grants berbeda ada di repo
 * (database/sql/grants.sql dan docker_grants_mirror_lokal.sql), jadi test ini hanya memeriksa
 * larangan yang HARUS berlaku di KEDUANYA (inti keamanan). Pemeriksaan memakai has_table_privilege(),
 * tidak ada data yang diubah.
 */
class DatabasePrivilegeTest extends TestCase
{
    use ChecksPrivileges;

    public static function wajibDitolak(): array
    {
        return [
            // svc_lansia = akun API mobile
            'lansia tidak boleh baca admin' => ['svc_lansia', 'admin', 'SELECT'],
            'lansia tidak boleh ubah admin' => ['svc_lansia', 'admin', 'UPDATE'],
            'lansia tidak boleh hapus admin' => ['svc_lansia', 'admin', 'DELETE'],
            'lansia tidak boleh baca service_credentials' => ['svc_lansia', 'service_credentials', 'SELECT'],
            'lansia tidak boleh tambah konten' => ['svc_lansia', 'konten', 'INSERT'],
            'lansia tidak boleh ubah konten' => ['svc_lansia', 'konten', 'UPDATE'],
            'lansia tidak boleh hapus konten' => ['svc_lansia', 'konten', 'DELETE'],
            'lansia tidak boleh ubah riwayat' => ['svc_lansia', 'history', 'UPDATE'],
            'lansia tidak boleh hapus user' => ['svc_lansia', 'user', 'DELETE'],
            'lansia tidak boleh ubah log' => ['svc_lansia', 'usage_logs', 'UPDATE'],
            // svc_admin = akun panel admin
            'admin tidak boleh ubah log' => ['svc_admin', 'usage_logs', 'UPDATE'],
        ];
    }

    /** @dataProvider wajibDitolak */
    public function test_DB01_hak_akses_terlarang_harus_ditolak(string $role, string $tabel, string $hak): void
    {
        $this->assertFalse($this->hasPrivilege($role, $tabel, $hak), "$role seharusnya TIDAK punya $hak pada $tabel");
    }

    public static function tabelPublik(): array
    {
        return [['admin'], ['user'], ['history'], ['konten'], ['user_setting'], ['usage_logs'], ['service_credentials']];
    }

    /** @dataProvider tabelPublik */
    public function test_DB02_tidak_ada_hak_ddl_untuk_akun_aplikasi(string $tabel): void
    {
        foreach (['svc_lansia', 'svc_admin'] as $role) {
            $this->assertFalse($this->hasPrivilege($role, $tabel, 'TRUNCATE'), "$role bisa TRUNCATE $tabel");
            $this->assertFalse($this->hasPrivilege($role, $tabel, 'TRIGGER'), "$role bisa membuat TRIGGER pada $tabel");
            $this->assertFalse($this->hasPrivilege($role, $tabel, 'REFERENCES'), "$role bisa REFERENCES $tabel");
        }
    }

    public function test_DB03_akun_aplikasi_tidak_boleh_membuat_objek_di_schema_public(): void
    {
        $db = \Illuminate\Support\Facades\DB::connection('pgsql_admin');
        foreach (['svc_lansia', 'svc_admin'] as $role) {
            $row = $db->selectOne("select has_schema_privilege(?, 'public', 'CREATE') as ok", [$role]);
            $this->assertFalse((bool) $row->ok, "$role boleh CREATE di schema public");
        }
    }

    public function test_DB04_password_admin_tersimpan_sebagai_hash_bcrypt(): void
    {
        $hashes = \Illuminate\Support\Facades\DB::connection('pgsql_admin')->table('admin')->pluck('password');

        foreach ($hashes as $hash) {
            $this->assertMatchesRegularExpression('/^\$2y\$\d{2}\$/', $hash, 'Password admin tidak boleh plaintext.');
        }
        $this->addToAssertionCount(1);
    }

    public function test_DB05_kunci_asing_menghapus_riwayat_dan_pengaturan_bersama_user(): void
    {
        $db = \Illuminate\Support\Facades\DB::connection('pgsql_admin');
        $rows = $db->select("
            select conrelid::regclass::text as tabel, confdeltype as aksi
            from pg_constraint
            where contype = 'f' and confrelid = '\"user\"'::regclass");
        $aksi = collect($rows)->pluck('aksi', 'tabel');

        $this->assertSame('c', $aksi['history'] ?? null, 'history harus ON DELETE CASCADE');
        $this->assertSame('c', $aksi['user_setting'] ?? null, 'user_setting harus ON DELETE CASCADE');
        $this->assertSame('n', $aksi['usage_logs'] ?? null, 'usage_logs harus ON DELETE SET NULL');
    }
}
