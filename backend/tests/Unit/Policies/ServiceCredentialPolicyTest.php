<?php

namespace Tests\Unit\Policies;

use App\Models\Admin;
use App\Models\ServiceCredential;
use App\Policies\ServiceCredentialPolicy;
use Tests\TestCase;

class ServiceCredentialPolicyTest extends TestCase
{
    public function test_admin_can_list_and_update_credentials(): void
    {
        $policy = new ServiceCredentialPolicy();

        $this->assertTrue($policy->viewAny(new Admin()));
        $this->assertTrue($policy->update(new Admin(), new ServiceCredential()));
    }

    public function test_policy_does_not_define_delete_or_create(): void
    {
        // Sesuai matrix hak akses: kredensial layanan tidak dibuat/dihapus lewat policy.
        $this->assertFalse(method_exists(ServiceCredentialPolicy::class, 'delete'));
        $this->assertFalse(method_exists(ServiceCredentialPolicy::class, 'create'));
    }
}
