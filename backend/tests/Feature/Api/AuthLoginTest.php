<?php

namespace Tests\Feature\Api;

use App\Models\User;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\Support\CreatesRecords;
use Tests\Support\FakesFirebase;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

/**
 * POST /api/auth/login: dipanggil mobile sekali setelah Google/Guest sign-in.
 */
class AuthLoginTest extends TestCase
{
    use CreatesRecords;
    use FakesFirebase;
    use UsesInMemoryDatabase;

    public function test_request_without_bearer_token_is_rejected(): void
    {
        $this->postJson('/api/auth/login', ['username' => 'Budi'])
            ->assertStatus(401)
            ->assertJson(['message' => 'Token tidak ada.']);

        $this->assertDatabaseCount('user', 0);
        $this->assertDatabaseCount('usage_logs', 0);
    }

    public function test_token_rejected_by_firebase_returns_401_and_logs_a_failed_login(): void
    {
        $token = $this->firebaseRejectedToken();

        $this->withToken($token)
            ->postJson('/api/auth/login', ['username' => 'Budi'])
            ->assertStatus(401)
            ->assertJson(['message' => 'Token tidak valid.']);

        $this->assertDatabaseCount('user', 0);
        $this->assertDatabaseHas('usage_logs', ['id_user' => null, 'jenis_aktivitas' => 'login_failed']);
    }

    public function test_unknown_token_is_treated_as_invalid(): void
    {
        $this->firebaseTokenFor('uid-lain');

        $this->withToken('token-asal-asalan')
            ->postJson('/api/auth/login', ['username' => 'Budi'])
            ->assertStatus(401)
            ->assertJson(['message' => 'Token tidak valid.']);
    }

    public function test_first_login_creates_the_user_and_logs_a_success(): void
    {
        $token = $this->firebaseTokenFor('uid-baru');

        $this->withToken($token)
            ->postJson('/api/auth/login', ['username' => 'Budi', 'email' => 'budi@example.com'])
            ->assertOk()
            ->assertJsonPath('username', 'Budi')
            ->assertJsonPath('email', 'budi@example.com')
            ->assertJsonPath('firebase_uid', 'uid-baru');

        $this->assertDatabaseHas('user', [
            'firebase_uid' => 'uid-baru',
            'username' => 'Budi',
            'email' => 'budi@example.com',
        ]);

        $idUser = User::where('firebase_uid', 'uid-baru')->value('id_user');
        $this->assertDatabaseHas('usage_logs', ['id_user' => $idUser, 'jenis_aktivitas' => 'login_success']);
    }

    public function test_guest_login_without_email_stores_a_null_email(): void
    {
        $token = $this->firebaseTokenFor('uid-tamu');

        $this->withToken($token)
            ->postJson('/api/auth/login', ['username' => 'Tamu', 'email' => null])
            ->assertOk()
            ->assertJsonPath('email', null);

        $this->assertNull(User::where('firebase_uid', 'uid-tamu')->first()->email);
    }

    public function test_repeated_login_updates_the_profile_without_creating_a_second_user(): void
    {
        $user = $this->makeUser(['firebase_uid' => 'uid-lama', 'username' => 'Nama Lama', 'email' => 'lama@example.com']);
        $token = $this->firebaseTokenFor('uid-lama');

        $this->withToken($token)
            ->postJson('/api/auth/login', ['username' => 'Nama Baru', 'email' => 'baru@example.com'])
            ->assertOk();

        $this->assertDatabaseCount('user', 1);
        $fresh = $user->fresh();
        $this->assertSame('Nama Baru', $fresh->username);
        $this->assertSame('baru@example.com', $fresh->email);
        $this->assertDatabaseHas('usage_logs', ['id_user' => $user->id_user, 'jenis_aktivitas' => 'login_success']);
    }

    public function test_repeated_login_without_email_keeps_the_existing_email(): void
    {
        $user = $this->makeUser(['firebase_uid' => 'uid-lama', 'email' => 'lama@example.com']);
        $token = $this->firebaseTokenFor('uid-lama');

        $this->withToken($token)
            ->postJson('/api/auth/login', ['username' => 'Budi'])
            ->assertOk();

        $this->assertSame('lama@example.com', $user->fresh()->email);
    }

    /** @return array<string, array{array<string, mixed>, string}> */
    public static function invalidPayloads(): array
    {
        return [
            'username kosong' => [[], 'username'],
            'username bukan string' => [['username' => ['a']], 'username'],
            'username lebih dari 255 karakter' => [['username' => str_repeat('a', 256)], 'username'],
            'email bukan format email' => [['username' => 'Budi', 'email' => 'bukan-email'], 'email'],
        ];
    }

    /** @param array<string, mixed> $payload */
    #[DataProvider('invalidPayloads')]
    public function test_invalid_payload_is_rejected_with_422(array $payload, string $field): void
    {
        $token = $this->firebaseTokenFor('uid-baru');

        $this->withToken($token)
            ->postJson('/api/auth/login', $payload)
            ->assertStatus(422)
            ->assertJsonValidationErrors($field);

        $this->assertDatabaseCount('user', 0);
        $this->assertDatabaseMissing('usage_logs', ['jenis_aktivitas' => 'login_success']);
    }

    public function test_username_of_exactly_255_characters_is_accepted(): void
    {
        $token = $this->firebaseTokenFor('uid-baru');

        $this->withToken($token)
            ->postJson('/api/auth/login', ['username' => str_repeat('a', 255)])
            ->assertOk();
    }

    public function test_endpoint_is_throttled_to_ten_requests_per_minute(): void
    {
        for ($i = 0; $i < 10; $i++) {
            $this->postJson('/api/auth/login', ['username' => 'Budi'])->assertStatus(401);
        }

        $this->postJson('/api/auth/login', ['username' => 'Budi'])->assertStatus(429);
    }
}
