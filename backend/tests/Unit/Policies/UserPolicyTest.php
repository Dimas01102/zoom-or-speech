<?php

namespace Tests\Unit\Policies;

use App\Models\Admin;
use App\Models\User;
use App\Policies\UserPolicy;
use Tests\TestCase;

class UserPolicyTest extends TestCase
{
    private UserPolicy $policy;

    protected function setUp(): void
    {
        parent::setUp();
        $this->policy = new UserPolicy();
    }

    private function user(int $id): User
    {
        return (new User())->forceFill(['id_user' => $id]);
    }

    public function test_user_can_view_own_profile(): void
    {
        $this->assertTrue($this->policy->view($this->user(1), $this->user(1)));
    }

    public function test_user_cannot_view_another_profile(): void
    {
        $this->assertFalse($this->policy->view($this->user(1), $this->user(2)));
    }

    public function test_admin_can_view_any_profile(): void
    {
        $this->assertTrue($this->policy->view(new Admin(), $this->user(2)));
    }

    public function test_only_admin_can_update_a_user(): void
    {
        $this->assertTrue($this->policy->update(new Admin(), $this->user(1)));
        // Bahkan pemilik akun sendiri tidak boleh mengubah lewat jalur ini.
        $this->assertFalse($this->policy->update($this->user(1), $this->user(1)));
    }

    public function test_only_admin_can_delete_a_user(): void
    {
        $this->assertTrue($this->policy->delete(new Admin(), $this->user(1)));
        $this->assertFalse($this->policy->delete($this->user(1), $this->user(1)));
    }
}
