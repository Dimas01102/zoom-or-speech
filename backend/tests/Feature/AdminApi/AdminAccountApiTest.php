<?php

namespace Tests\Feature\AdminApi;

use App\Models\Admin;
use Illuminate\Support\Facades\Hash;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\Support\CreatesRecords;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

class AdminAccountApiTest extends TestCase
{
    use CreatesRecords;
    use UsesInMemoryDatabase;

    private Admin $me;

    protected function setUp(): void
    {
        parent::setUp();
        $this->me = $this->makeAdmin('admin_utama');
        $this->actingAs($this->me, 'admin');
    }

    public function test_index_lists_admins_without_password_hashes(): void
    {
        $this->makeAdmin('admin_kedua');

        $this->getJson('/admin-api/admin-account')
            ->assertOk()
            ->assertJsonCount(2)
            ->assertJsonStructure([['id_admin', 'username']])
            ->assertJsonMissingPath('0.password');
    }

    public function test_store_creates_an_admin_with_a_hashed_password(): void
    {
        $id = $this->postJson('/admin-api/admin-account', ['username' => 'admin_baru', 'password' => 'rahasia-123'])
            ->assertCreated()
            ->json('id_admin');

        $admin = Admin::find($id);
        $this->assertSame('admin_baru', $admin->username);
        $this->assertNotSame('rahasia-123', $admin->password);
        $this->assertTrue(Hash::check('rahasia-123', $admin->password));
    }

    /** @return array<string, array{array<string, mixed>, string}> */
    public static function invalidStorePayloads(): array
    {
        return [
            'username kosong' => [['password' => 'rahasia-123'], 'username'],
            'username sudah dipakai' => [['username' => 'admin_utama', 'password' => 'rahasia-123'], 'username'],
            'username > 255' => [['username' => str_repeat('a', 256), 'password' => 'rahasia-123'], 'username'],
            'password kosong' => [['username' => 'baru'], 'password'],
            'password < 8 karakter' => [['username' => 'baru', 'password' => '1234567'], 'password'],
        ];
    }

    /** @param array<string, mixed> $payload */
    #[DataProvider('invalidStorePayloads')]
    public function test_store_rejects_invalid_payloads(array $payload, string $field): void
    {
        $this->postJson('/admin-api/admin-account', $payload)->assertStatus(422)->assertJsonValidationErrors($field);

        $this->assertSame(1, Admin::count());
    }

    public function test_password_of_exactly_8_characters_is_accepted(): void
    {
        $this->postJson('/admin-api/admin-account', ['username' => 'baru', 'password' => '12345678'])->assertCreated();
    }

    public function test_update_changes_username_and_rehashes_the_password(): void
    {
        $other = $this->makeAdmin('lama');

        $this->putJson("/admin-api/admin-account/{$other->id_admin}", ['username' => 'baru', 'password' => 'password-baru-1'])
            ->assertOk()
            ->assertExactJson(['success' => true]);

        $fresh = $other->fresh();
        $this->assertSame('baru', $fresh->username);
        $this->assertTrue(Hash::check('password-baru-1', $fresh->password));
        $this->assertFalse(Hash::check('password-benar', $fresh->password));
    }

    public function test_update_without_password_keeps_the_old_one(): void
    {
        $other = $this->makeAdmin('lama', 'password-lama-1');

        $this->putJson("/admin-api/admin-account/{$other->id_admin}", ['username' => 'baru'])->assertOk();

        $this->assertTrue(Hash::check('password-lama-1', $other->fresh()->password));
    }

    public function test_update_rejects_a_short_password(): void
    {
        $other = $this->makeAdmin('lama');

        $this->putJson("/admin-api/admin-account/{$other->id_admin}", ['password' => 'pendek'])
            ->assertStatus(422)
            ->assertJsonValidationErrors('password');
    }

    public function test_deleting_another_admin_does_not_force_logout(): void
    {
        $other = $this->makeAdmin('dihapus');

        $this->deleteJson("/admin-api/admin-account/{$other->id_admin}")
            ->assertOk()
            ->assertExactJson(['success' => true, 'force_logout' => false]);

        $this->assertDatabaseMissing('admin', ['id_admin' => $other->id_admin]);
        $this->getJson('/admin-api/admin-account')->assertOk();
    }

    public function test_deleting_yourself_forces_logout(): void
    {
        $this->makeAdmin('admin_cadangan');

        $this->deleteJson("/admin-api/admin-account/{$this->me->id_admin}")
            ->assertOk()
            ->assertExactJson(['success' => true, 'force_logout' => true]);

        $this->assertDatabaseMissing('admin', ['id_admin' => $this->me->id_admin]);
        $this->getJson('/admin-api/admin-account')->assertUnauthorized();
    }

    public function test_the_last_admin_cannot_be_deleted(): void
    {
        $this->deleteJson("/admin-api/admin-account/{$this->me->id_admin}")->assertForbidden();

        $this->assertDatabaseHas('admin', ['id_admin' => $this->me->id_admin]);
        $this->assertDatabaseHas('usage_logs', ['id_user' => null, 'jenis_aktivitas' => 'access_denied']);
    }

    public function test_deleting_an_unknown_admin_returns_404(): void
    {
        $this->deleteJson('/admin-api/admin-account/9999')->assertNotFound();
    }
}
