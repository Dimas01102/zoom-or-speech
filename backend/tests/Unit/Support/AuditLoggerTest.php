<?php

namespace Tests\Unit\Support;

use App\Models\UsageLog;
use App\Support\AuditLogger;
use Carbon\Carbon;
use Illuminate\Database\QueryException;
use Tests\Support\CreatesRecords;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

class AuditLoggerTest extends TestCase
{
    use CreatesRecords;
    use UsesInMemoryDatabase;

    public function test_log_writes_a_row_for_a_known_user(): void
    {
        $user = $this->makeUser();

        AuditLogger::log($user->id_user, 'history_created');

        $this->assertDatabaseHas('usage_logs', [
            'id_user' => $user->id_user,
            'jenis_aktivitas' => 'history_created',
        ]);
    }

    public function test_log_accepts_a_null_user_for_anonymous_events(): void
    {
        AuditLogger::log(null, 'login_failed');

        $this->assertDatabaseHas('usage_logs', [
            'id_user' => null,
            'jenis_aktivitas' => 'login_failed',
        ]);
    }

    public function test_log_records_the_current_time(): void
    {
        $this->travelTo(Carbon::parse('2026-12-15 12:00:00'));

        AuditLogger::log(null, 'logout');

        $log = UsageLog::first();
        $this->assertSame('2026-12-15 12:00:00', $log->waktu->format('Y-m-d H:i:s'));
    }

    public function test_each_call_appends_a_new_row(): void
    {
        AuditLogger::log(null, 'logout');
        AuditLogger::log(null, 'logout');

        $this->assertSame(2, UsageLog::count());
    }

    public function test_log_for_a_user_that_does_not_exist_is_rejected_by_the_foreign_key(): void
    {
        $this->expectException(QueryException::class);

        AuditLogger::log(9999, 'scan');
    }
}
