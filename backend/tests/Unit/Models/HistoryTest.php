<?php

namespace Tests\Unit\Models;

use App\Models\History;
use App\Models\User;
use Carbon\CarbonInterface;
use Illuminate\Database\QueryException;
use Tests\Support\CreatesRecords;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

class HistoryTest extends TestCase
{
    use CreatesRecords;
    use UsesInMemoryDatabase;

    public function test_uses_pgsql_lansia_connection_and_history_table(): void
    {
        $history = new History();

        $this->assertSame('pgsql_lansia', $history->getConnectionName());
        $this->assertSame('history', $history->getTable());
        $this->assertSame('id_history', $history->getKeyName());
        $this->assertFalse($history->usesTimestamps());
    }

    public function test_waktu_scan_is_cast_to_a_date_instance(): void
    {
        $history = $this->makeHistory($this->makeUser(), ['waktu_scan' => '2026-12-01 08:30:00']);

        $fresh = $history->fresh();

        $this->assertInstanceOf(CarbonInterface::class, $fresh->waktu_scan);
        $this->assertSame('2026-12-01 08:30:00', $fresh->waktu_scan->format('Y-m-d H:i:s'));
    }

    public function test_belongs_to_its_owner(): void
    {
        $user = $this->makeUser(['username' => 'Pemilik']);
        $history = $this->makeHistory($user);

        $this->assertInstanceOf(User::class, $history->user);
        $this->assertSame('Pemilik', $history->user->username);
    }

    public function test_image_is_optional(): void
    {
        $history = $this->makeHistory($this->makeUser(), ['gambar' => null]);

        $this->assertNull($history->fresh()->gambar);
    }

    public function test_id_history_is_not_mass_assignable(): void
    {
        $history = $this->makeHistory($this->makeUser(), ['id_history' => 999]);

        $this->assertNotSame(999, $history->id_history);
    }

    public function test_type_only_accepts_zoom_or_tts(): void
    {
        $this->expectException(QueryException::class);

        $this->makeHistory($this->makeUser(), ['type' => 'video']);
    }

    public function test_result_text_is_required(): void
    {
        $this->expectException(QueryException::class);

        $this->makeHistory($this->makeUser(), ['teks_hasil' => null]);
    }

    public function test_owner_must_exist(): void
    {
        $this->expectException(QueryException::class);

        History::create([
            'id_user' => 9999,
            'waktu_scan' => now(),
            'type' => 'zoom',
            'teks_hasil' => 'yatim',
        ]);
    }
}
