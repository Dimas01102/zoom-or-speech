<?php

namespace Tests\Unit\Models;

use App\Models\ServiceCredential;
use Tests\Support\CreatesRecords;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

class ServiceCredentialTest extends TestCase
{
    use CreatesRecords;
    use UsesInMemoryDatabase;

    public function test_uses_service_credentials_table_without_timestamps(): void
    {
        $credential = new ServiceCredential();

        $this->assertSame('service_credentials', $credential->getTable());
        $this->assertSame('id_service', $credential->getKeyName());
        $this->assertFalse($credential->usesTimestamps());
    }

    public function test_can_be_created_and_updated_through_fillable_fields(): void
    {
        $credential = $this->makeCredential(['nama_layanan' => 'Firebase Authentication', 'status' => 'aktif']);

        $credential->update(['status' => 'nonaktif']);

        $fresh = $credential->fresh();
        $this->assertSame('Firebase Authentication', $fresh->nama_layanan);
        $this->assertSame('nonaktif', $fresh->status);
    }

    public function test_id_service_is_not_mass_assignable(): void
    {
        $credential = $this->makeCredential(['id_service' => 999]);

        $this->assertNotSame(999, $credential->id_service);
    }
}
