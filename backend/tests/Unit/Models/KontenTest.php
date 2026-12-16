<?php

namespace Tests\Unit\Models;

use App\Models\Konten;
use Tests\Support\CreatesRecords;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

class KontenTest extends TestCase
{
    use CreatesRecords;
    use UsesInMemoryDatabase;

    public function test_uses_konten_table_with_id_konten_as_primary_key(): void
    {
        $konten = new Konten();

        $this->assertSame('konten', $konten->getTable());
        $this->assertSame('id_konten', $konten->getKeyName());
        $this->assertTrue($konten->usesTimestamps());
    }

    public function test_timestamps_are_filled_automatically(): void
    {
        $konten = $this->makeKonten();

        $this->assertNotNull($konten->created_at);
        $this->assertNotNull($konten->updated_at);
    }

    public function test_updating_refreshes_updated_at_but_not_created_at(): void
    {
        $konten = $this->makeKonten();
        $createdAt = $konten->created_at->toDateTimeString();

        $this->travel(5)->minutes();
        $konten->update(['judul' => 'Judul baru']);

        $fresh = $konten->fresh();
        $this->assertSame($createdAt, $fresh->created_at->toDateTimeString());
        $this->assertTrue($fresh->updated_at->greaterThan($fresh->created_at));
    }

    public function test_mobile_connection_reads_the_same_rows(): void
    {
        // API mobile membaca konten lewat koneksi pgsql_lansia (svc_lansia).
        $this->makeKonten(['judul' => 'Cara Memindai']);

        $rows = Konten::on('pgsql_lansia')->get();

        $this->assertCount(1, $rows);
        $this->assertSame('Cara Memindai', $rows->first()->judul);
    }

    public function test_id_konten_is_not_mass_assignable(): void
    {
        $konten = $this->makeKonten(['id_konten' => 999]);

        $this->assertNotSame(999, $konten->id_konten);
    }

    public function test_updated_by_is_optional(): void
    {
        $konten = $this->makeKonten(['diperbarui_oleh' => null]);

        $this->assertNull($konten->fresh()->diperbarui_oleh);
    }
}
