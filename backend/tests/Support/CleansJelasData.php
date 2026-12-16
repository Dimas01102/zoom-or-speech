<?php

namespace Tests\Support;

use App\Models\Admin;
use App\Models\History;
use App\Models\Konten;
use App\Models\UsageLog;
use App\Models\User;
use App\Models\UserSetting;
use Illuminate\Support\Facades\DB;

/**
 * Data uji yang DI-COMMIT lalu dibersihkan di tearDown (bukan DatabaseTransactions).
 *
 * Kenapa bukan transaksi? Aplikasi memakai dua koneksi PostgreSQL berbeda (pgsql_admin & pgsql_lansia).
 * Baris yang belum di-commit di satu koneksi tidak terlihat oleh koneksi lain, sehingga FK
 * (history/usage_logs -> user) gagal. Semua data uji diberi awalan unik $this->tag supaya aman dibersihkan.
 *
 * Laravel memanggil setUpCleansJelasData()/tearDownCleansJelasData() otomatis (konvensi setUp<NamaTrait>).
 * SARAN: jalankan test pada database terpisah (db_jelas_test), bukan database yang berisi data asli.
 */
trait CleansJelasData
{
    protected string $tag = '';

    protected \Illuminate\Support\Carbon $startedAt;

    protected function setUpCleansJelasData(): void
    {
        $this->tag = 'phpunit_'.bin2hex(random_bytes(4));
        $this->startedAt = now()->subSeconds(5);
    }

    protected function tearDownCleansJelasData(): void
    {
        $admin = DB::connection('pgsql_admin');
        $langkah = [
            function () use ($admin) {
                $ids = $admin->table('user')->where('firebase_uid', 'like', $this->tag.'%')->pluck('id_user');
                $admin->table('usage_logs')->whereIn('id_user', $ids)->delete();
                $admin->table('user')->whereIn('id_user', $ids)->delete(); // history & user_setting ikut (cascade)
            },
            fn () => $admin->table('konten')->where('judul', 'like', $this->tag.'%')->delete(),
            fn () => $admin->table('admin')->where('username', 'like', $this->tag.'%')->delete(),
            // log tanpa pemilik yang tercipta selama test ini (login_failed, konten_created, dll.)
            fn () => $admin->table('usage_logs')->whereNull('id_user')->where('waktu', '>=', $this->startedAt)->delete(),
        ];
        foreach ($langkah as $f) {
            try {
                $f();
            } catch (\Throwable) {
                // pembersihan tidak boleh menggagalkan test
            }
        }
    }

    /** firebase_uid unik untuk test ini. */
    protected function uid(string $suffix = ''): string
    {
        return $this->tag.'-'.$suffix;
    }

    protected function createUser(string $suffix = 'u', string $name = 'Pengguna Uji', ?string $email = null): User
    {
        $row = User::on('pgsql_lansia')->create([
            'username' => $name,
            'email' => $email,
            'firebase_uid' => $this->uid($suffix),
            'tanggal_dibuat' => now(),
        ]);

        return User::findOrFail($row->id_user); // model dengan koneksi bawaan (pgsql_admin)
    }

    protected function createHistory(User $user, string $type = 'zoom', string $teks = 'teks uji', ?string $gambar = null): History
    {
        return History::create([
            'id_user' => $user->id_user, 'waktu_scan' => now(), 'type' => $type,
            'teks_hasil' => $teks, 'gambar' => $gambar,
        ]);
    }

    protected function createSetting(User $user, string $bahasa = 'id', float $kecepatan = 0.5): UserSetting
    {
        return UserSetting::create(['id_setting' => $user->id_user, 'bahasa' => $bahasa, 'kecepatan_suara' => $kecepatan]);
    }

    protected function createLog(?int $userId, string $jenis): UsageLog
    {
        return UsageLog::create(['id_user' => $userId, 'jenis_aktivitas' => $jenis, 'waktu' => now()]);
    }

    protected function createKonten(string $judul = 'konten'): Konten
    {
        return Konten::create([
            'judul' => $this->tag.' '.$judul, 'deskripsi' => 'deskripsi uji',
            'video' => 'https://youtu.be/uji', 'diperbarui_oleh' => 'phpunit',
        ]);
    }

    protected function createAdmin(string $suffix = 'adm', string $password = 'password123'): Admin
    {
        return Admin::create(['username' => $this->tag.'_'.$suffix, 'password' => $password]); // cast 'hashed'
    }

    /** Login sebagai admin baru untuk test Filament/Livewire. */
    protected function actingAsAdmin(): Admin
    {
        $admin = $this->createAdmin('login');
        $this->actingAs($admin, 'admin');

        return $admin;
    }
}
