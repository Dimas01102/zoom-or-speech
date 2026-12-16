<?php

namespace Tests\Unit\Models;

use App\Models\Admin;
use Filament\Facades\Filament;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Facades\Hash;
use Tests\Support\CreatesRecords;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

class AdminTest extends TestCase
{
    use CreatesRecords;
    use UsesInMemoryDatabase;

    public function test_uses_admin_table_with_id_admin_as_primary_key(): void
    {
        $admin = new Admin();

        $this->assertSame('admin', $admin->getTable());
        $this->assertSame('id_admin', $admin->getKeyName());
    }

    public function test_password_is_hashed_automatically_on_create(): void
    {
        $admin = $this->makeAdmin('budi_admin', 'rahasia-123');

        $this->assertNotSame('rahasia-123', $admin->password);
        $this->assertTrue(Hash::check('rahasia-123', $admin->password));
        $this->assertFalse(Hash::check('salah', $admin->password));
    }

    public function test_password_is_not_exposed_when_serialized(): void
    {
        $admin = $this->makeAdmin();

        $this->assertArrayNotHasKey('password', $admin->toArray());
        $this->assertStringNotContainsString('password', $admin->toJson());
    }

    public function test_only_username_and_password_are_mass_assignable(): void
    {
        $admin = Admin::create([
            'username' => 'mass_assign',
            'password' => 'password-benar',
            'id_admin' => 999,
        ]);

        $this->assertNotSame(999, $admin->id_admin);
    }

    public function test_username_must_be_unique(): void
    {
        $this->makeAdmin('kembar');

        $this->expectException(UniqueConstraintViolationException::class);

        $this->makeAdmin('kembar');
    }

    public function test_every_admin_can_access_the_filament_panel(): void
    {
        $admin = $this->makeAdmin();

        $this->assertTrue($admin->canAccessPanel(Filament::getPanel('admin')));
    }

    public function test_filament_name_is_the_username(): void
    {
        $admin = $this->makeAdmin('nama_tampil');

        $this->assertSame('nama_tampil', $admin->getFilamentName());
    }

    public function test_remember_token_column_is_disabled_because_table_has_none(): void
    {
        $admin = $this->makeAdmin();

        $this->assertSame('', $admin->getRememberTokenName());
    }

    public function test_authenticatable_contract_uses_id_admin_and_hashed_password(): void
    {
        $admin = $this->makeAdmin();

        $this->assertSame('id_admin', $admin->getAuthIdentifierName());
        $this->assertSame($admin->id_admin, $admin->getAuthIdentifier());
        $this->assertSame($admin->password, $admin->getAuthPassword());
    }
}
