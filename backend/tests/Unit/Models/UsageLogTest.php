<?php

namespace Tests\Unit\Models;

use App\Models\UsageLog;
use Carbon\CarbonInterface;
use Tests\Support\CreatesRecords;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

class UsageLogTest extends TestCase
{
    use CreatesRecords;
    use UsesInMemoryDatabase;

    public function test_uses_pgsql_lansia_connection_and_usage_logs_table(): void
    {
        $log = new UsageLog();

        $this->assertSame('pgsql_lansia', $log->getConnectionName());
        $this->assertSame('usage_logs', $log->getTable());
        $this->assertSame('id_usage', $log->getKeyName());
        $this->assertFalse($log->usesTimestamps());
    }

    public function test_waktu_is_cast_to_a_date_instance(): void
    {
        $log = $this->makeUsageLog(null, 'scan', '2026-12-01 10:00:00');

        $fresh = $log->fresh();

        $this->assertInstanceOf(CarbonInterface::class, $fresh->waktu);
        $this->assertSame('2026-12-01 10:00:00', $fresh->waktu->format('Y-m-d H:i:s'));
    }

    public function test_log_without_a_user_is_allowed(): void
    {
        $log = $this->makeUsageLog(null, 'login_failed');

        $this->assertNull($log->fresh()->id_user);
    }

    public function test_log_can_belong_to_a_user(): void
    {
        $user = $this->makeUser();
        $log = $this->makeUsageLog($user->id_user, 'history_created');

        $this->assertSame($user->id_user, $log->fresh()->id_user);
    }

    public function test_id_usage_is_not_mass_assignable(): void
    {
        $log = UsageLog::create([
            'id_usage' => 999,
            'jenis_aktivitas' => 'scan',
            'waktu' => now(),
        ]);

        $this->assertNotSame(999, $log->id_usage);
    }
}
