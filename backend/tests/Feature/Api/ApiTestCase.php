<?php

namespace Tests\Feature\Api;

use Illuminate\Testing\TestResponse;
use Kreait\Firebase\Contract\Auth as FirebaseAuth;
use Lcobucci\JWT\Token\DataSet;
use Lcobucci\JWT\UnencryptedToken;
use Mockery;
use Tests\Support\CleansJelasData;
use Tests\TestCase;

/**
 * Basis test API mobile. Firebase di-mock: token yang didaftarkan lewat loginAs() dianggap valid,
 * token lain dianggap tidak valid. Tidak butuh internet. Data dibersihkan otomatis (lihat CleansJelasData).
 */
abstract class ApiTestCase extends TestCase
{
    use CleansJelasData;

    /** @var array<string, array{sub:string,email:?string,name:?string}> */
    private array $fakeTokens = [];

    /** Daftarkan token palsu untuk firebase_uid "<tag>-<suffix>" dan kembalikan nilai tokennya. */
    protected function loginAs(string $token, string $suffix, ?string $name = 'Pengguna Uji', ?string $email = null): string
    {
        $this->fakeTokens[$token] = ['sub' => $this->uid($suffix), 'email' => $email, 'name' => $name];
        $this->bindFirebase();

        return $token;
    }

    private function bindFirebase(): void
    {
        $tokens = $this->fakeTokens;

        $auth = Mockery::mock(FirebaseAuth::class);
        $auth->shouldReceive('verifyIdToken')->andReturnUsing(function ($idToken) use ($tokens) {
            if (! isset($tokens[$idToken])) {
                throw new \RuntimeException('Token tidak valid (mock).');
            }
            $claims = array_filter($tokens[$idToken], fn ($v) => $v !== null);
            $jwt = Mockery::mock(UnencryptedToken::class);
            $jwt->shouldReceive('claims')->andReturn(new DataSet($claims, ''));

            return $jwt;
        });

        $this->app->instance(FirebaseAuth::class, $auth);
    }

    /** Kirim request JSON; guard di-reset supaya user dari request sebelumnya tidak "menempel". */
    protected function api(string $method, string $uri, array $data = [], ?string $token = null): TestResponse
    {
        $this->app['auth']->forgetGuards();
        if (empty($this->fakeTokens)) {
            $this->bindFirebase();
        }

        return $this->json($method, $uri, $data, $token ? ['Authorization' => 'Bearer '.$token] : []);
    }

    /** Buat user langsung di DB dengan firebase_uid "<tag>-<suffix>". */
    protected function makeUser(string $suffix, string $username = 'Pengguna Uji'): \App\Models\User
    {
        return $this->createUser($suffix, $username);
    }
}
