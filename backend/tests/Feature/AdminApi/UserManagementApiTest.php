<?php

namespace Tests\Feature\AdminApi;

use App\Models\User;
use App\Models\UserSetting;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\Support\CreatesRecords;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

/**
 * /admin-api/user, /admin-api/user-setting dan /admin-api/history.
 */
class UserManagementApiTest extends TestCase
{
    use CreatesRecords;
    use UsesInMemoryDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->actingAs($this->makeAdmin(), 'admin');
    }

    // ------------------------------------------------------------------ user

    public function test_index_lists_all_users(): void
    {
        $this->makeUser(['username' => 'Budi']);
        $this->makeUser(['username' => 'Sari']);

        $this->getJson('/admin-api/user')->assertOk()->assertJsonCount(2);
    }

    public function test_show_returns_one_user(): void
    {
        $user = $this->makeUser(['username' => 'Budi', 'email' => 'budi@example.com']);

        $this->getJson("/admin-api/user/{$user->id_user}")
            ->assertOk()
            ->assertJsonPath('username', 'Budi')
            ->assertJsonPath('email', 'budi@example.com');
    }

    public function test_show_unknown_user_returns_404(): void
    {
        $this->getJson('/admin-api/user/9999')->assertNotFound();
    }

    public function test_update_changes_profile_and_logs_it_for_that_user(): void
    {
        $user = $this->makeUser(['username' => 'Lama', 'email' => 'lama@example.com']);

        $this->putJson("/admin-api/user/{$user->id_user}", ['username' => 'Baru', 'email' => 'baru@example.com'])
            ->assertOk()
            ->assertExactJson(['success' => true]);

        $fresh = $user->fresh();
        $this->assertSame('Baru', $fresh->username);
        $this->assertSame('baru@example.com', $fresh->email);
        $this->assertDatabaseHas('usage_logs', ['id_user' => $user->id_user, 'jenis_aktivitas' => 'user_updated']);
    }

    public function test_update_cannot_change_the_firebase_uid(): void
    {
        $user = $this->makeUser(['firebase_uid' => 'uid-asli']);

        $this->putJson("/admin-api/user/{$user->id_user}", ['firebase_uid' => 'uid-palsu', 'username' => 'X'])->assertOk();

        $this->assertSame('uid-asli', $user->fresh()->firebase_uid);
    }

    /** @return array<string, array{array<string, mixed>, string}> */
    public static function invalidUserPayloads(): array
    {
        return [
            'email bukan format email' => [['email' => 'bukan-email'], 'email'],
            'username > 255' => [['username' => str_repeat('a', 256)], 'username'],
            'username bukan string' => [['username' => ['a']], 'username'],
        ];
    }

    /** @param array<string, mixed> $payload */
    #[DataProvider('invalidUserPayloads')]
    public function test_update_rejects_invalid_payloads(array $payload, string $field): void
    {
        $user = $this->makeUser(['username' => 'Tetap']);

        $this->putJson("/admin-api/user/{$user->id_user}", $payload)->assertStatus(422)->assertJsonValidationErrors($field);

        $this->assertSame('Tetap', $user->fresh()->username);
    }

    public function test_there_is_no_route_to_create_users_from_the_admin_api(): void
    {
        $this->postJson('/admin-api/user', ['username' => 'X'])->assertStatus(405);
    }

    /**
     * Menghapus user harus berhasil, ikut menghapus data turunannya lewat FK
     * cascade, dan tercatat di usage_logs sebagai 'user_deleted'.
     *
     * Catatan: UserController::destroy menulis log DENGAN id user yang sudah
     * dihapus. Karena usage_logs.id_user adalah FK ke user, insert itu bisa
     * ditolak database (500). Bila test ini gagal di assertOk(), lihat BACA_DULU.txt.
     */
    public function test_destroy_deletes_the_user_with_its_data_and_logs_it(): void
    {
        $user = $this->makeUser();
        $this->makeSetting($user);
        $this->makeHistory($user);

        $response = $this->deleteJson("/admin-api/user/{$user->id_user}");

        $this->assertDatabaseMissing('user', ['id_user' => $user->id_user]);
        $this->assertDatabaseCount('user_setting', 0);
        $this->assertDatabaseCount('history', 0);
        $response->assertOk()->assertExactJson(['success' => true]);
        $this->assertDatabaseHas('usage_logs', ['jenis_aktivitas' => 'user_deleted']);
    }

    public function test_destroy_does_not_touch_other_users(): void
    {
        $target = $this->makeUser(['username' => 'Hapus']);
        $other = $this->makeUser(['username' => 'Aman']);
        $this->makeHistory($other);

        $this->deleteJson("/admin-api/user/{$target->id_user}");

        $this->assertDatabaseHas('user', ['id_user' => $other->id_user]);
        $this->assertDatabaseCount('history', 1);
    }

    public function test_destroy_unknown_user_returns_404(): void
    {
        $this->deleteJson('/admin-api/user/9999')->assertNotFound();
    }

    // ---------------------------------------------------------- user-setting

    public function test_setting_index_lists_all_rows(): void
    {
        $this->makeSetting($this->makeUser(['username' => 'A']));
        $this->makeSetting($this->makeUser(['username' => 'B']));

        $this->getJson('/admin-api/user-setting')->assertOk()->assertJsonCount(2);
    }

    public function test_setting_show_returns_one_row(): void
    {
        $user = $this->makeUser();
        $this->makeSetting($user, ['bahasa' => 'en', 'kecepatan_suara' => 0.75]);

        $this->getJson("/admin-api/user-setting/{$user->id_user}")
            ->assertOk()
            ->assertJsonPath('bahasa', 'en')
            ->assertJsonPath('kecepatan_suara', 0.75);
    }

    public function test_setting_show_unknown_returns_404(): void
    {
        $this->getJson('/admin-api/user-setting/9999')->assertNotFound();
    }

    public function test_setting_update_changes_values_and_logs_for_the_owner(): void
    {
        $user = $this->makeUser();
        $this->makeSetting($user);

        $this->putJson("/admin-api/user-setting/{$user->id_user}", ['bahasa' => 'en', 'kecepatan_suara' => 1.0])
            ->assertOk()
            ->assertExactJson(['success' => true]);

        $setting = UserSetting::find($user->id_user);
        $this->assertSame('en', $setting->bahasa);
        $this->assertSame(1.0, $setting->kecepatan_suara);
        $this->assertDatabaseHas('usage_logs', ['id_user' => $user->id_user, 'jenis_aktivitas' => 'setting_updated']);
    }

    /** @return array<string, array{array<string, mixed>}> */
    public static function invalidSettingPayloads(): array
    {
        return [
            'bahasa tidak didukung' => [['bahasa' => 'fr']],
            'kecepatan terlalu pelan' => [['kecepatan_suara' => 0.1]],
            'kecepatan terlalu cepat' => [['kecepatan_suara' => 1.5]],
            'kecepatan bukan angka' => [['kecepatan_suara' => 'cepat']],
        ];
    }

    /** @param array<string, mixed> $payload */
    #[DataProvider('invalidSettingPayloads')]
    public function test_setting_update_rejects_invalid_values(array $payload): void
    {
        $user = $this->makeUser();
        $this->makeSetting($user);

        $this->putJson("/admin-api/user-setting/{$user->id_user}", $payload)->assertStatus(422);

        $setting = UserSetting::find($user->id_user);
        $this->assertSame('id', $setting->bahasa);
        $this->assertSame(0.5, $setting->kecepatan_suara);
    }

    // --------------------------------------------------------------- history

    public function test_history_monitor_lists_every_users_rows(): void
    {
        $this->makeHistory($this->makeUser(['username' => 'A']));
        $this->makeHistory($this->makeUser(['username' => 'B']));

        $this->getJson('/admin-api/history')->assertOk()->assertJsonCount(2);
    }

    public function test_history_monitor_can_filter_by_user(): void
    {
        $budi = $this->makeUser(['username' => 'Budi']);
        $sari = $this->makeUser(['username' => 'Sari']);
        $this->makeHistory($budi, ['teks_hasil' => 'budi 1']);
        $this->makeHistory($budi, ['teks_hasil' => 'budi 2']);
        $this->makeHistory($sari, ['teks_hasil' => 'sari 1']);

        $this->getJson("/admin-api/history/user/{$budi->id_user}")->assertOk()->assertJsonCount(2);
        $this->getJson('/admin-api/history/user/9999')->assertOk()->assertExactJson([]);
    }
}
