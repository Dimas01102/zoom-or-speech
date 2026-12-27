<?php

namespace App\Providers;

use App\Models\User;
use App\Support\AuditLogger;
use Illuminate\Auth\Events\Failed;
use Illuminate\Auth\Events\Login;
use Illuminate\Auth\Events\Logout;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\ServiceProvider;
use Kreait\Firebase\Contract\Auth as FirebaseAuth;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        //
    }

    public function boot(): void
    {
        // Guard user: verifikasi Firebase ID Token per request, lalu cocokkan
        // firebase_uid ke tabel user melalui koneksi pgsql_lansia (svc_lansia).
        // Bukan session, bukan Sanctum.
        Auth::viaRequest('firebase', function ($request) {
            $token = $request->bearerToken();
            if (!$token) {
                return null;
            }

            try {
                $verified = app(FirebaseAuth::class)->verifyIdToken($token, true);
                $claims = $verified->claims();
                $uid = $claims->get('sub');
                // Token Google membawa email & name, token tamu (anonymous/guest) tidak.
                $email = $claims->get('email', null);
                $name = $claims->get('name', null);
            } catch (\Throwable $e) {
                AuditLogger::log(null, 'login_failed');
                return null;
            }

            try {
                $user = User::on('pgsql_lansia')->firstOrCreate(
                    ['firebase_uid' => $uid],
                    [
                        'username' => $name ?: 'Pengguna',
                        'email' => $email ?: null,
                        'tanggal_dibuat' => now(),
                    ],
                );
            } catch (UniqueConstraintViolationException $e) {
                // Request lain (mis. auth/login) baru saja membuat user yang sama.
                $user = User::on('pgsql_lansia')->where('firebase_uid', $uid)->first() ?? throw $e;
            }

            // Pastikan instance model memakai koneksi pgsql_lansia untuk operasi lanjutan.
            $user->setConnection('pgsql_lansia');

            // Lengkapi data yang masih kosong dari token (tanpa menimpa yang sudah terisi).
            if (!$user->wasRecentlyCreated) {
                $fill = [];
                if ($user->email === null && $email) {
                    $fill['email'] = $email;
                }
                if ($user->username === 'Pengguna' && $name) {
                    $fill['username'] = $name;
                }
                if ($fill) {
                    try {
                        $user->update($fill);
                    } catch (\Throwable $ignored) {
                        // Memastikan kegagalan isi profil tidak membuat request ditolak.
                    }
                }
            }

            return $user;
        });

        Event::listen(Login::class, fn () => AuditLogger::log(null, 'login_success'));
        Event::listen(Failed::class, fn () => AuditLogger::log(null, 'login_failed'));
        Event::listen(Logout::class, fn () => AuditLogger::log(null, 'logout'));
    }
}