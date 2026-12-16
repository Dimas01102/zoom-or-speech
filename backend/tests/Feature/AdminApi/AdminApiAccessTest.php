<?php

namespace Tests\Feature\AdminApi;

use PHPUnit\Framework\Attributes\DataProvider;
use Tests\Support\CreatesRecords;
use Tests\Support\FakesFirebase;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

/**
 * Semua endpoint /admin-api/* hanya untuk guard `admin` (session). Pengguna
 * mobile (guard `user`, Firebase) tidak boleh menembusnya, dan sebaliknya.
 */
class AdminApiAccessTest extends TestCase
{
    use CreatesRecords;
    use FakesFirebase;
    use UsesInMemoryDatabase;

    /** @return array<string, array{string, string}> */
    public static function adminEndpoints(): array
    {
        $endpoints = [
            ['GET', 'dashboard'],
            ['GET', 'tutorial'], ['POST', 'tutorial'], ['PUT', 'tutorial/1'], ['DELETE', 'tutorial/1'],
            ['GET', 'user-setting'], ['GET', 'user-setting/1'], ['PUT', 'user-setting/1'],
            ['GET', 'user'], ['GET', 'user/1'], ['PUT', 'user/1'], ['DELETE', 'user/1'],
            ['GET', 'history'], ['GET', 'history/user/1'],
            ['GET', 'usage-log'], ['GET', 'usage-log/errors'], ['DELETE', 'usage-log/1'], ['DELETE', 'usage-log'],
            ['GET', 'service-credential'], ['POST', 'service-credential'], ['PUT', 'service-credential/1'], ['DELETE', 'service-credential/1'],
            ['GET', 'admin-account'], ['POST', 'admin-account'], ['PUT', 'admin-account/1'], ['DELETE', 'admin-account/1'],
        ];

        $cases = [];
        foreach ($endpoints as [$method, $uri]) {
            $cases["$method $uri"] = [$method, "/admin-api/$uri"];
        }

        return $cases;
    }

    #[DataProvider('adminEndpoints')]
    public function test_guest_cannot_call_admin_endpoints(string $method, string $uri): void
    {
        $this->json($method, $uri)->assertUnauthorized();
    }

    #[DataProvider('adminEndpoints')]
    public function test_firebase_user_cannot_call_admin_endpoints(string $method, string $uri): void
    {
        $user = $this->makeUser();

        $this->actingAsFirebaseUser($user)->json($method, $uri)->assertUnauthorized();
    }

    public function test_admin_session_cannot_call_the_mobile_api(): void
    {
        $this->actingAs($this->makeAdmin(), 'admin');

        $this->getJson('/api/history')->assertUnauthorized();
        $this->getJson('/api/konten')->assertUnauthorized();
    }
}
