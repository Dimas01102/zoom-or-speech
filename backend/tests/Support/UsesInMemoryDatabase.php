<?php

namespace Tests\Support;

use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;

/**
 * Menjalankan test di atas SQLite in-memory sehingga PostgreSQL tidak perlu
 * hidup saat test.
 *
 * Aplikasi memakai dua koneksi PostgreSQL (pgsql_admin = svc_admin dan
 * pgsql_lansia = svc_lansia) yang sebenarnya menunjuk ke SATU database yang
 * sama. Di sini keduanya diarahkan ke SQLite in-memory yang berbagi satu PDO,
 * jadi data yang ditulis lewat satu koneksi langsung terlihat di koneksi lain
 * (persis seperti di PostgreSQL asli) dan foreign key tetap ditegakkan.
 *
 * Laravel otomatis memanggil setUpUsesInMemoryDatabase() setelah aplikasi
 * dibuat (konvensi setUp{NamaTrait}). Database dibuat baru untuk setiap test,
 * jadi tidak perlu DatabaseTransactions / RefreshDatabase.
 */
trait UsesInMemoryDatabase
{
    protected function setUpUsesInMemoryDatabase(): void
    {
        config([
            'session.driver' => 'array',
            'cache.default' => 'array',
            'queue.default' => 'sync',
            'mail.default' => 'array',
            'hashing.bcrypt.rounds' => 4,
        ]);

        // Cookie & session dienkripsi; pastikan test tetap jalan walau .env.testing kosong.
        if (empty(config('app.key'))) {
            config(['app.key' => 'base64:'.base64_encode(str_repeat('k', 32))]);
        }

        foreach (['pgsql_admin', 'pgsql_lansia'] as $name) {
            config(["database.connections.{$name}" => [
                'driver' => 'sqlite',
                'database' => ':memory:',
                'prefix' => '',
                'foreign_key_constraints' => true,
            ]]);
            DB::purge($name);
        }
        config(['database.default' => 'pgsql_admin']);

        // Satu PDO untuk kedua koneksi.
        $pdo = DB::connection('pgsql_admin')->getPdo();
        DB::connection('pgsql_lansia')->setPdo($pdo)->setReadPdo($pdo);

        // Migrasi yang mengubah kolom (make_user_email_nullable) membangun ulang
        // tabel di SQLite, jadi FK dimatikan selama migrate lalu dinyalakan lagi.
        $pdo->exec('PRAGMA foreign_keys = OFF');
        Artisan::call('migrate', ['--database' => 'pgsql_admin', '--force' => true]);
        $pdo->exec('PRAGMA foreign_keys = ON');
    }
}
