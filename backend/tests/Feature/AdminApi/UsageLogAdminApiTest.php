<?php

namespace Tests\Feature\AdminApi;

use App\Models\UsageLog;
use Tests\Support\CreatesRecords;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

class UsageLogAdminApiTest extends TestCase
{
    use CreatesRecords;
    use UsesInMemoryDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->actingAs($this->makeAdmin(), 'admin');
    }

    public function test_index_lists_all_logs(): void
    {
        $this->makeUsageLog(null, 'scan');
        $this->makeUsageLog(null, 'error');

        $this->getJson('/admin-api/usage-log')->assertOk()->assertJsonCount(2);
    }

    public function test_errors_endpoint_returns_only_error_logs(): void
    {
        $this->makeUsageLog(null, 'scan');
        $this->makeUsageLog(null, 'error');
        $this->makeUsageLog(null, 'error');

        $this->getJson('/admin-api/usage-log/errors')
            ->assertOk()
            ->assertJsonCount(2)
            ->assertJsonMissing(['jenis_aktivitas' => 'scan']);
    }

    public function test_destroy_removes_a_single_log(): void
    {
        $keep = $this->makeUsageLog(null, 'scan');
        $drop = $this->makeUsageLog(null, 'error');

        $this->deleteJson("/admin-api/usage-log/{$drop->id_usage}")->assertOk()->assertExactJson(['success' => true]);

        $this->assertDatabaseMissing('usage_logs', ['id_usage' => $drop->id_usage]);
        $this->assertDatabaseHas('usage_logs', ['id_usage' => $keep->id_usage]);
    }

    public function test_destroy_unknown_log_returns_404(): void
    {
        $this->deleteJson('/admin-api/usage-log/9999')->assertNotFound();
    }

    public function test_purge_removes_every_log(): void
    {
        $this->makeUsageLog(null, 'scan');
        $this->makeUsageLog(null, 'error');

        $this->deleteJson('/admin-api/usage-log')->assertOk()->assertExactJson(['success' => true]);

        $this->assertSame(0, UsageLog::count());
    }
}
