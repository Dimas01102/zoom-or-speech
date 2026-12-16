<?php

namespace Tests\Feature\Security;

use App\Models\Admin;
use App\Policies\AdminPolicy;
use Tests\Support\CleansJelasData;
use Tests\TestCase;

class AdminPolicyDbTest extends TestCase
{
    use CleansJelasData;

    public function test_PL12_admin_terakhir_tidak_boleh_dihapus(): void
    {
        $a = $this->createAdmin('satu');

        // Aturan: boleh hapus hanya jika jumlah admin > 1.
        $this->assertSame(Admin::count() > 1, (new AdminPolicy())->delete($a, $a));
    }

    public function test_PL13_dengan_dua_admin_penghapusan_diizinkan(): void
    {
        $a = $this->createAdmin('satu');
        $b = $this->createAdmin('dua');

        $this->assertTrue((new AdminPolicy())->delete($a, $b));
        $this->assertGreaterThan(1, Admin::count());
    }
}
