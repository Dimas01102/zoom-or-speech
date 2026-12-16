<?php

namespace Tests\Feature\Api;

use App\Models\User;
use Tests\Support\CreatesRecords;
use Tests\Support\FakesFirebase;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

/**
 * Guard `user` (AppServiceProvider::boot): memverifikasi Firebase ID Token tiap
 * request lalu mencocokkan firebase_uid ke tabel user. Diuji lewat GET /api/history
 * yang hanya butuh autentikasi.
 */
class FirebaseGuardTest extends TestCase
{
    use CreatesRecords;
    use FakesFirebase;
    use UsesInMemoryDatabase;

    public function test_request_without_token_is_unauthenticated(): void
    {
        $this->getJson('/api/history')->assertUnauthorized();

        $this->assertDatabaseCount('user', 0);
    }

    public function test_token_rejected_by_firebase_is_unauthenticated_and_logged(): void
    {
        $this->withToken($this->firebaseRejectedToken())
            ->getJson('/api/history')
            ->assertUnauthorized();

        $this->assertDatabaseCount('user', 0);
        $this->assertDatabaseHas('usage_logs', ['id_user' => null, 'jenis_aktivitas' => 'login_failed']);
    }

    public function test_first_request_with_a_google_token_creates_the_user_from_claims(): void
    {
        $token = $this->firebaseTokenFor('uid-google', ['email' => 'budi@example.com', 'name' => 'Budi Santoso']);

        $this->withToken($token)->getJson('/api/history')->assertOk();

        $this->assertDatabaseHas('user', [
            'firebase_uid' => 'uid-google',
            'username' => 'Budi Santoso',
            'email' => 'budi@example.com',
        ]);
    }

    public function test_guest_token_without_claims_creates_a_default_user(): void
    {
        $token = $this->firebaseTokenFor('uid-tamu');

        $this->withToken($token)->getJson('/api/history')->assertOk();

        $user = User::where('firebase_uid', 'uid-tamu')->first();
        $this->assertSame('Pengguna', $user->username);
        $this->assertNull($user->email);
    }

    public function test_empty_email_claim_is_stored_as_null(): void
    {
        $token = $this->firebaseTokenFor('uid-kosong', ['email' => '', 'name' => '']);

        $this->withToken($token)->getJson('/api/history')->assertOk();

        $user = User::where('firebase_uid', 'uid-kosong')->first();
        $this->assertNull($user->email);
        $this->assertSame('Pengguna', $user->username);
    }

    public function test_known_user_is_reused_not_duplicated(): void
    {
        $user = $this->makeUser(['firebase_uid' => 'uid-lama', 'username' => 'Budi']);
        $token = $this->firebaseTokenFor('uid-lama', ['name' => 'Nama Lain']);

        $this->withToken($token)->getJson('/api/history')->assertOk();
        $this->withToken($token)->getJson('/api/history')->assertOk();

        $this->assertDatabaseCount('user', 1);
        // Username yang sudah diisi pengguna tidak ditimpa nama dari token.
        $this->assertSame('Budi', $user->fresh()->username);
    }

    public function test_missing_email_and_placeholder_name_are_completed_from_the_token(): void
    {
        $user = $this->makeUser(['firebase_uid' => 'uid-tamu-lalu-google', 'username' => 'Pengguna', 'email' => null]);
        $token = $this->firebaseTokenFor('uid-tamu-lalu-google', ['email' => 'budi@example.com', 'name' => 'Budi Santoso']);

        $this->withToken($token)->getJson('/api/history')->assertOk();

        $fresh = $user->fresh();
        $this->assertSame('Budi Santoso', $fresh->username);
        $this->assertSame('budi@example.com', $fresh->email);
    }

    public function test_existing_email_is_never_overwritten_by_the_token(): void
    {
        $user = $this->makeUser(['firebase_uid' => 'uid-a', 'username' => 'Pengguna', 'email' => 'asli@example.com']);
        $token = $this->firebaseTokenFor('uid-a', ['email' => 'lain@example.com']);

        $this->withToken($token)->getJson('/api/history')->assertOk();

        $this->assertSame('asli@example.com', $user->fresh()->email);
    }

    public function test_each_request_is_authenticated_as_the_owner_of_its_own_token(): void
    {
        $budi = $this->makeUser(['username' => 'Budi']);
        $sari = $this->makeUser(['username' => 'Sari']);
        $this->makeHistory($budi, ['teks_hasil' => 'milik budi']);
        $this->makeHistory($sari, ['teks_hasil' => 'milik sari']);

        $this->actingAsFirebaseUser($budi)->getJson('/api/history')
            ->assertOk()->assertJsonCount(1)->assertJsonPath('0.teks_hasil', 'milik budi');

        $this->actingAsFirebaseUser($sari)->getJson('/api/history')
            ->assertOk()->assertJsonCount(1)->assertJsonPath('0.teks_hasil', 'milik sari');
    }
}
