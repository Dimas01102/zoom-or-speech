<?php

namespace Tests\Feature\AdminApi;

use Tests\Support\CreatesRecords;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

class DashboardApiTest extends TestCase
{
    use CreatesRecords;
    use UsesInMemoryDatabase;

    public function test_returns_zero_counts_on_an_empty_database(): void
    {
        $this->actingAs($this->makeAdmin(), 'admin')
            ->getJson('/admin-api/dashboard')
            ->assertOk()
            ->assertExactJson([
                'scan_by_type' => ['zoom' => 0, 'tts' => 0],
                'total_errors' => 0,
                'total_activity' => 0,
            ]);
    }

    public function test_counts_scans_by_type_and_activity(): void
    {
        $user = $this->makeUser();
        $this->makeHistory($user, ['type' => 'zoom']);
        $this->makeHistory($user, ['type' => 'zoom']);
        $this->makeHistory($user, ['type' => 'tts']);
        $this->makeUsageLog($user->id_user, 'error');
        $this->makeUsageLog($user->id_user, 'error');
        $this->makeUsageLog($user->id_user, 'scan');

        $this->actingAs($this->makeAdmin(), 'admin')
            ->getJson('/admin-api/dashboard')
            ->assertOk()
            ->assertJsonPath('scan_by_type.zoom', 2)
            ->assertJsonPath('scan_by_type.tts', 1)
            ->assertJsonPath('total_errors', 2)
            ->assertJsonPath('total_activity', 3);
    }
}
