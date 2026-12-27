<?php

namespace Tests\Support;

use App\Models\User;
use Kreait\Firebase\Contract\Auth as FirebaseAuth;
use Lcobucci\JWT\Token\DataSet;
use Lcobucci\JWT\UnencryptedToken;
use Mockery;
use Mockery\MockInterface;
use RuntimeException;

/**
 * Pengganti Firebase Admin SDK untuk test. Guard `user` dan AuthController
 * memverifikasi ID token lewat Kreait\Firebase\Contract\Auth; di test, kontrak
 * itu di-mock sehingga tidak ada request jaringan ke Google.
 *
 * Token yang tidak didaftarkan lewat helper di sini dianggap tidak valid
 * (Mockery melempar exception, dan kode aplikasi menangkapnya sebagai
 * "token tidak valid").
 */
trait FakesFirebase
{
    protected ?MockInterface $firebaseMock = null;

    protected function firebase(): MockInterface
    {
        return $this->firebaseMock ??= $this->mock(FirebaseAuth::class);
    }

    /**
     * Daftarkan token valid untuk [$uid] dan kembalikan string token-nya.
     *
     * @param  array<string, mixed>  $claims  claim tambahan (email, name, ...).
     */
    protected function firebaseTokenFor(string $uid, array $claims = [], ?string $token = null): string
    {
        $token ??= 'token-'.$uid;

        $verified = Mockery::mock(UnencryptedToken::class);
        $verified->shouldReceive('claims')
            ->andReturn(new DataSet(array_merge(['sub' => $uid], $claims), ''));

        $this->firebase()->shouldReceive('verifyIdToken')->with($token, true)->andReturn($verified);

        return $token;
    }

    /** Daftarkan token yang ditolak Firebase (kedaluwarsa / dipalsukan). */
    protected function firebaseRejectedToken(string $token = 'token-ditolak'): string
    {
        $this->firebase()->shouldReceive('verifyIdToken')
            ->with($token, true)
            ->andThrow(new RuntimeException('Token ditolak Firebase.'));

        return $token;
    }

    /**
     * Kirim request berikutnya sebagai [$user] (lewat Bearer token Firebase).
     *
     * Guard `user` menyimpan user di memori selama aplikasi hidup, jadi cache
     * guard dibuang dulu agar pergantian user di tengah test benar-benar terbaca.
     *
     * @param  array<string, mixed>  $claims
     */
    protected function actingAsFirebaseUser(User $user, array $claims = []): static
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken($this->firebaseTokenFor($user->firebase_uid, $claims));
    }
}