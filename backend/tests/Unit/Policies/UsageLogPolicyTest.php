<?php

namespace Tests\Unit\Policies;

use App\Models\Admin;
use App\Models\User;
use App\Policies\UsageLogPolicy;
use Tests\TestCase;

class UsageLogPolicyTest extends TestCase
{
    private UsageLogPolicy $policy;

    protected function setUp(): void
    {
        parent::setUp();
        $this->policy = new UsageLogPolicy();
    }

    public function test_regular_user_can_create_a_usage_log(): void
    {
        $this->assertTrue($this->policy->create(new User()));
    }

    public function test_admin_can_view_and_delete_usage_logs(): void
    {
        $this->assertTrue($this->policy->viewAny(new Admin()));
        $this->assertTrue($this->policy->delete(new Admin()));
    }
}
