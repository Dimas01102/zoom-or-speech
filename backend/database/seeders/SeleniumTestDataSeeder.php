<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;

/**
 * Data uji untuk Selenium Semua pengguna berawalan firebase_uid "selenium-"
 * dan nama "Selenium ..." sehingga mudah dikenali & dibersihkan oleh SeleniumTestDataCleanupSeeder.
 *
 * Dijalankan otomatis oleh conftest.py:  php artisan db:seed --class=SeleniumTestDataSeeder
 * Hasil ID ditulis ke storage/app/selenium_seed.json.
 *
 * Penyisipan memakai koneksi pgsql_lansia (INSERT user/history/user_setting/usage_logs diizinkan
 * di kedua file grants), penghapusan memakai pgsql_admin.
 */
class SeleniumTestDataSeeder extends Seeder
{
    private const PNG_1X1 = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';

    public function run(): void
    {
        (new SeleniumTestDataCleanupSeeder())->run();

        $db = DB::connection('pgsql_lansia');
        $now = now();

        $user = fn (string $nama, string $kode) => $db->table('user')->insertGetId([
            'username' => $nama,
            'email' => "selenium.$kode@example.com",
            'firebase_uid' => "selenium-$kode",
            'tanggal_dibuat' => $now,
        ], 'id_user');

        $ids = [
            'budi' => $user('Selenium Budi', 'budi'),
            'ani' => $user('Selenium Ani', 'ani'),
            'hapus1' => $user('Selenium Hapus 1', 'hapus1'),
            'hapus2' => $user('Selenium Hapus 2', 'hapus2'),
            'sethapus' => $user('Selenium SetHapus', 'sethapus'),
            'log' => $user('Selenium Log', 'log'),
        ];

        $history = fn (int $idUser, string $type, string $teks, ?string $gambar = null) => $db->table('history')->insert([
            'id_user' => $idUser, 'waktu_scan' => $now, 'type' => $type, 'teks_hasil' => $teks, 'gambar' => $gambar,
        ]);
        $history($ids['budi'], 'zoom', 'SELENIUM-RIWAYAT-ZOOM-BUDI');
        $history($ids['budi'], 'tts', 'SELENIUM-RIWAYAT-TTS-BUDI');
        $history($ids['budi'], 'zoom', 'SELENIUM-RIWAYAT-GAMBAR', self::PNG_1X1);
        $history($ids['ani'], 'tts', 'SELENIUM-RIWAYAT-TTS-ANI');
        $history($ids['hapus1'], 'zoom', 'SELENIUM-HAPUS-1-TEXT');

        $setting = fn (int $id, string $bahasa, float $kecepatan) => $db->table('user_setting')->insert([
            'id_setting' => $id, 'bahasa' => $bahasa, 'kecepatan_suara' => $kecepatan,
        ]);
        $setting($ids['budi'], 'id', 0.5);       // tampil "Indonesia" + "1x"
        $setting($ids['ani'], 'en', 1.0);        // tampil "Inggris" + "2x"
        $setting($ids['sethapus'], 'id', 0.25);  // dihapus oleh test

        $log = fn (?int $idUser, string $jenis, $waktu) => $db->table('usage_logs')->insert([
            'id_user' => $idUser, 'jenis_aktivitas' => $jenis, 'waktu' => $waktu,
        ]);
        // Baris yang dihapus oleh test: waktu di masa depan supaya selalu di halaman pertama (urut terbaru).
        for ($i = 0; $i < 3; $i++) {
            $log($ids['log'], 'selenium_hapus', now()->addDay()->addMinutes($i));
        }
        $log($ids['ani'], 'error', $now);
        $log($ids['ani'], 'error', $now);
        $log($ids['ani'], 'access_denied', $now);

        @mkdir(storage_path('app'), 0777, true);
        file_put_contents(storage_path('app/selenium_seed.json'), json_encode($ids));
    }
}
