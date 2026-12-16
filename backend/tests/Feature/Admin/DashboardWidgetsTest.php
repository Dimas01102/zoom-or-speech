<?php

namespace Tests\Feature\Admin;

use App\Filament\Widgets\ScansChart;
use App\Filament\Widgets\StatsOverview;
use App\Models\History;
use App\Models\Konten;
use App\Models\UsageLog;
use App\Models\User;
use Livewire\Livewire;
use Tests\Support\CleansJelasData;
use Tests\TestCase;

class DashboardWidgetsTest extends TestCase
{
    use CleansJelasData;

    public function test_DB01_dashboard_dapat_dibuka_admin(): void
    {
        $this->actingAsAdmin();

        $this->get('/admin')->assertSuccessful();
    }

    public function test_DB02_dashboard_butuh_login(): void
    {
        $this->get('/admin')->assertRedirect('/admin/login');
    }

    public function test_DB03_widget_statistik_menampilkan_semua_label(): void
    {
        $this->actingAsAdmin();

        Livewire::test(StatsOverview::class)->assertSuccessful()
            ->assertSee('Total Pengguna')->assertSee('Total Pemindaian')
            ->assertSee('Pemindaian Zoom')->assertSee('Pemindaian Suara')
            ->assertSee('Total Konten')->assertSee('Log Aktivitas');
    }

    public function test_DB04_angka_statistik_mengikuti_data(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('a');
        $this->createHistory($u, 'zoom');
        $this->createHistory($u, 'tts');
        $this->createKonten('stat');
        $this->createLog($u->id_user, 'error');

        $html = Livewire::test(StatsOverview::class)->html();

        foreach ([User::count(), History::count(), History::where('type', 'zoom')->count(),
                     History::where('type', 'tts')->count(), Konten::count()] as $angka) {
            $this->assertStringContainsString((string) $angka, $html);
        }
        $this->assertGreaterThanOrEqual(1, UsageLog::count());
    }

    public function test_DB05_total_pemindaian_sama_dengan_zoom_ditambah_suara(): void
    {
        $this->assertSame(History::count(), History::where('type', 'zoom')->count() + History::where('type', 'tts')->count());
    }

    public function test_DB06_grafik_pemindaian_dirender(): void
    {
        $this->actingAsAdmin();
        $u = $this->createUser('a');
        $this->createHistory($u, 'zoom');

        Livewire::test(ScansChart::class)->assertSuccessful()->assertSee('Pemindaian 7 Hari Terakhir');
    }

    public function test_DB07_halaman_dashboard_memuat_kedua_widget(): void
    {
        $widgets = \Filament\Facades\Filament::getDefaultPanel()->getWidgets();

        $this->assertContains(StatsOverview::class, $widgets);
        $this->assertContains(ScansChart::class, $widgets);
    }
}
