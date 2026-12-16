<?php

namespace Tests\Feature;

use App\Models\UsageLog;
use Illuminate\Auth\Events\Failed;
use Illuminate\Auth\Events\Login;
use Illuminate\Auth\Events\Logout;
use Illuminate\Support\Facades\Event;
use Tests\Support\CreatesRecords;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

/**
 * Listener event autentikasi di AppServiceProvider: setiap login/logout admin
 * (Filament) dicatat ke usage_logs sebagai bahan audit.
 */
class AuthEventListenersTest extends TestCase
{
    use CreatesRecords;
    use UsesInMemoryDatabase;

    public function test_login_event_is_logged_as_login_success(): void
    {
        Event::dispatch(new Login('admin', $this->makeAdmin(), false));

        $this->assertDatabaseHas('usage_logs', ['id_user' => null, 'jenis_aktivitas' => 'login_success']);
    }

    public function test_failed_event_is_logged_as_login_failed(): void
    {
        Event::dispatch(new Failed('admin', null, ['username' => 'salah']));

        $this->assertDatabaseHas('usage_logs', ['id_user' => null, 'jenis_aktivitas' => 'login_failed']);
    }

    public function test_logout_event_is_logged_as_logout(): void
    {
        Event::dispatch(new Logout('admin', $this->makeAdmin()));

        $this->assertDatabaseHas('usage_logs', ['id_user' => null, 'jenis_aktivitas' => 'logout']);
    }

    public function test_each_event_writes_exactly_one_row(): void
    {
        Event::dispatch(new Failed('admin', null, []));
        Event::dispatch(new Failed('admin', null, []));

        $this->assertSame(2, UsageLog::where('jenis_aktivitas', 'login_failed')->count());
    }
}
