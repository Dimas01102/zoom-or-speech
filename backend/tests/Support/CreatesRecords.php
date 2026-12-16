<?php

namespace Tests\Support;

use App\Models\Admin;
use App\Models\History;
use App\Models\Konten;
use App\Models\ServiceCredential;
use App\Models\UsageLog;
use App\Models\User;
use App\Models\UserSetting;
use Illuminate\Support\Str;

/**
 * Pembuat data uji. Semua helper menerima array [$attrs] untuk menimpa nilai
 * bawaan, supaya setiap test hanya menyebut hal yang relevan baginya.
 */
trait CreatesRecords
{
    /** @param array<string, mixed> $attrs */
    protected function makeUser(array $attrs = []): User
    {
        return User::create(array_merge([
            'username' => 'Budi',
            'email' => null,
            'firebase_uid' => 'uid-'.Str::uuid(),
            'tanggal_dibuat' => now(),
        ], $attrs));
    }

    /** Password diberikan polos; cast `hashed` pada model yang meng-hash-nya. */
    protected function makeAdmin(string $username = 'admin_uji', string $password = 'password-benar'): Admin
    {
        return Admin::create(['username' => $username, 'password' => $password]);
    }

    /** @param array<string, mixed> $attrs */
    protected function makeHistory(User $user, array $attrs = []): History
    {
        return History::create(array_merge([
            'id_user' => $user->id_user,
            'waktu_scan' => now(),
            'type' => 'zoom',
            'teks_hasil' => 'contoh teks hasil',
            'gambar' => null,
        ], $attrs));
    }

    /** @param array<string, mixed> $attrs */
    protected function makeSetting(User $user, array $attrs = []): UserSetting
    {
        return UserSetting::create(array_merge([
            'id_setting' => $user->id_user,
            'kecepatan_suara' => 0.5,
            'bahasa' => 'id',
        ], $attrs));
    }

    /** @param array<string, mixed> $attrs */
    protected function makeKonten(array $attrs = []): Konten
    {
        return Konten::create(array_merge([
            'judul' => 'Judul tutorial',
            'deskripsi' => 'Isi tutorial.',
            'video' => 'https://www.youtube.com/watch?v=abc123',
            'diperbarui_oleh' => 'admin',
        ], $attrs));
    }

    /** @param array<string, mixed> $attrs */
    protected function makeCredential(array $attrs = []): ServiceCredential
    {
        return ServiceCredential::create(array_merge([
            'nama_layanan' => 'Layanan Uji',
            'status' => 'aktif',
            'tanggal_diperbarui' => now(),
        ], $attrs));
    }

    protected function makeUsageLog(?int $userId, string $jenis, $waktu = null): UsageLog
    {
        return UsageLog::create([
            'id_user' => $userId,
            'jenis_aktivitas' => $jenis,
            'waktu' => $waktu ?? now(),
        ]);
    }
}
