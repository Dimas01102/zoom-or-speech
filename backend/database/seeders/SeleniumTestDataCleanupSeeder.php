<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;

/** Menghapus semua data yang dibuat SeleniumTestDataSeeder (history/user_setting ikut terhapus lewat FK cascade). */
class SeleniumTestDataCleanupSeeder extends Seeder
{
    public function run(): void
    {
        $admin = DB::connection('pgsql_admin');

        // Hapus log milik pengguna seed DULU (sebelum pengguna dihapus) supaya log asli tidak ikut terhapus.
        $ids = $admin->table('user')->where('firebase_uid', 'like', 'selenium-%')->pluck('id_user');
        $admin->table('usage_logs')->whereIn('id_user', $ids)->delete();
        $admin->table('usage_logs')->where('jenis_aktivitas', 'selenium_hapus')->delete();
        $admin->table('user')->where('firebase_uid', 'like', 'selenium-%')->delete();

        @unlink(storage_path('app/selenium_seed.json'));
    }
}
