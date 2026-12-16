<?php

namespace Tests\Unit\Policies;

use App\Policies\AdminPolicy;
use Tests\Support\CreatesRecords;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

class AdminPolicyTest extends TestCase
{
    use CreatesRecords;
    use UsesInMemoryDatabase;

    private AdminPolicy $policy;

    protected function setUp(): void
    {
        parent::setUp();
        $this->policy = new AdminPolicy();
    }

    public function test_admin_can_list_create_and_update_admins(): void
    {
        $admin = $this->makeAdmin('satu');

        $this->assertTrue($this->policy->viewAny($admin));
        $this->assertTrue($this->policy->create($admin));
        $this->assertTrue($this->policy->update($admin, $admin));
    }

    public function test_last_remaining_admin_cannot_be_deleted(): void
    {
        $only = $this->makeAdmin('satu-satunya');

        $this->assertFalse($this->policy->delete($only, $only));
    }

    public function test_admin_can_be_deleted_when_another_admin_exists(): void
    {
        $a = $this->makeAdmin('admin_a');
        $b = $this->makeAdmin('admin_b');

        $this->assertTrue($this->policy->delete($a, $b));
        $this->assertTrue($this->policy->delete($a, $a));
    }
}
