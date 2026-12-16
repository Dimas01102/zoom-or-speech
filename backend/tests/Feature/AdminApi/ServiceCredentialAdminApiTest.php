<?php

namespace Tests\Feature\AdminApi;

use App\Models\ServiceCredential;
use Carbon\Carbon;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\Support\CreatesRecords;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

class ServiceCredentialAdminApiTest extends TestCase
{
    use CreatesRecords;
    use UsesInMemoryDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->actingAs($this->makeAdmin(), 'admin');
    }

    public function test_index_lists_credentials(): void
    {
        $this->makeCredential(['nama_layanan' => 'A']);
        $this->makeCredential(['nama_layanan' => 'B']);

        $this->getJson('/admin-api/service-credential')->assertOk()->assertJsonCount(2);
    }

    public function test_store_creates_a_credential_stamped_with_now_and_logs_it(): void
    {
        $this->travelTo(Carbon::parse('2026-12-15 08:00:00'));

        $this->postJson('/admin-api/service-credential', ['nama_layanan' => 'Firebase Authentication', 'status' => 'aktif'])
            ->assertCreated()
            ->assertJsonPath('nama_layanan', 'Firebase Authentication');

        $row = ServiceCredential::first();
        $this->assertSame('aktif', $row->status);
        $this->assertSame('2026-12-15 08:00:00', Carbon::parse($row->tanggal_diperbarui)->format('Y-m-d H:i:s'));
        $this->assertDatabaseHas('usage_logs', ['id_user' => null, 'jenis_aktivitas' => 'credential_updated']);
    }

    /** @return array<string, array{array<string, mixed>, string}> */
    public static function invalidPayloads(): array
    {
        return [
            'nama kosong' => [['status' => 'aktif'], 'nama_layanan'],
            'nama > 255' => [['nama_layanan' => str_repeat('a', 256), 'status' => 'aktif'], 'nama_layanan'],
            'status kosong' => [['nama_layanan' => 'X'], 'status'],
        ];
    }

    /** @param array<string, mixed> $payload */
    #[DataProvider('invalidPayloads')]
    public function test_store_rejects_invalid_payloads(array $payload, string $field): void
    {
        $this->postJson('/admin-api/service-credential', $payload)->assertStatus(422)->assertJsonValidationErrors($field);

        $this->assertDatabaseCount('service_credentials', 0);
    }

    public function test_update_changes_status_and_refreshes_the_timestamp(): void
    {
        $credential = $this->makeCredential(['status' => 'aktif', 'tanggal_diperbarui' => now()->subYear()]);
        $this->travelTo(Carbon::parse('2026-12-15 08:00:00'));

        $this->putJson("/admin-api/service-credential/{$credential->id_service}", ['status' => 'nonaktif'])
            ->assertOk()
            ->assertExactJson(['success' => true]);

        $fresh = $credential->fresh();
        $this->assertSame('nonaktif', $fresh->status);
        $this->assertSame('2026-12-15 08:00:00', Carbon::parse($fresh->tanggal_diperbarui)->format('Y-m-d H:i:s'));
        $this->assertDatabaseHas('usage_logs', ['jenis_aktivitas' => 'credential_updated']);
    }

    public function test_update_unknown_credential_returns_404(): void
    {
        $this->putJson('/admin-api/service-credential/9999', ['status' => 'aktif'])->assertNotFound();
    }

    public function test_destroy_removes_the_credential_and_logs_it(): void
    {
        $credential = $this->makeCredential();

        $this->deleteJson("/admin-api/service-credential/{$credential->id_service}")->assertOk();

        $this->assertDatabaseMissing('service_credentials', ['id_service' => $credential->id_service]);
        $this->assertDatabaseHas('usage_logs', ['jenis_aktivitas' => 'credential_updated']);
    }
}
