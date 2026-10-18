<?php

namespace App\Support;

use App\Models\ServiceCredential;
use App\Models\UsageLog;
use Illuminate\Support\Facades\DB;
use Kreait\Firebase\Contract\Auth as FirebaseAuth;
use Throwable;

/**
 * Mengisi kolom `status` pada tabel service_credentials secara otomatis.
 *
 * Catatan penting soal jenis layanan:
 * - Firebase Authentication : layanan server -> dicek LIVE lewat Admin SDK.
 * - Google ML Kit (OCR)     : SDK on-device -> tidak bisa di-ping dari server,
 *                             jadi statusnya DISIMPULKAN dari aktivitas
 *                             pemakaian terakhir di tabel usage_logs.
 * - flutter_tts             : sama seperti OCR, ditinjau dari aktivitas 'tts'.
 * - Backend API (Laravel)   : dicek dari koneksi database & folder storage.
 */
class ServiceCredentialChecker
{
    /** Aktivitas dianggap "masih aktif" kalau terjadi dalam N hari terakhir. */
    public const RECENT_DAYS = 30;

    /** Cek semua baris service_credentials lalu simpan hasilnya. */
    public static function checkAll(): void
    {
        foreach (ServiceCredential::all() as $credential) {
            $credential->status = self::check($credential->nama_layanan);
            $credential->tanggal_diperbarui = now();
            $credential->save();
        }
    }

    /** Tentukan status satu layanan ('aktif' / 'nonaktif') dari namanya. */
    public static function check(string $namaLayanan): string
    {
        $nama = strtolower($namaLayanan);

        return match (true) {
            str_contains($nama, 'firebase') => self::checkFirebase(),
            str_contains($nama, 'ml kit') || str_contains($nama, 'ocr') => self::checkActivity('scan'),
            str_contains($nama, 'tts') => self::checkActivity('tts'),
            str_contains($nama, 'backend') || str_contains($nama, 'laravel') => self::checkBackend(),
            default => 'nonaktif',
        };
    }

    /** Cek live: benar-benar memanggil Firebase Admin SDK. */
    private static function checkFirebase(): string
    {
        try {
            $auth = app(FirebaseAuth::class);
            // Panggil satu halaman kecil untuk memaksa request betulan.
            foreach ($auth->listUsers(1, 1) as $user) {
                break;
            }

            return 'aktif';
        } catch (Throwable) {
            return 'nonaktif';
        }
    }

    /**
     * Cek tidak langsung untuk SDK on-device: lihat aktivitas pemakaian
     * terakhir di usage_logs.
     */
    private static function checkActivity(string $jenis): string
    {
        $last = UsageLog::where('jenis_aktivitas', $jenis)->latest('waktu')->first();

        if ($last === null) {
            return 'nonaktif';
        }

        $hari = (int) $last->waktu->diffInDays(now());

        return $hari > self::RECENT_DAYS ? 'nonaktif' : 'aktif';
    }

    /** Cek kesehatan backend: database + storage. */
    private static function checkBackend(): string
    {
        try {
            DB::connection()->getPdo();
        } catch (Throwable) {
            return 'nonaktif';
        }

        return is_writable(storage_path('logs')) ? 'aktif' : 'nonaktif';
    }
}
