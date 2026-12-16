<?php

namespace Tests\Unit\Policies;

use App\Models\Admin;
use App\Models\User;
use App\Models\UserSetting;
use App\Policies\UserSettingPolicy;
use Tests\TestCase;

class UserSettingPolicyTest extends TestCase
{
    private UserSettingPolicy $policy;

    protected function setUp(): void
    {
        parent::setUp();
        $this->policy = new UserSettingPolicy();
    }

    private function user(int $id): User
    {
        return (new User())->forceFill(['id_user' => $id]);
    }

    private function setting(int $ownerId): UserSetting
    {
        return (new UserSetting())->forceFill(['id_setting' => $ownerId]);
    }

    public function test_owner_can_view_own_setting(): void
    {
        $this->assertTrue($this->policy->view($this->user(1), $this->setting(1)));
    }

    public function test_user_cannot_view_someone_elses_setting(): void
    {
        $this->assertFalse($this->policy->view($this->user(1), $this->setting(2)));
    }

    public function test_admin_can_view_any_setting(): void
    {
        $this->assertTrue($this->policy->view(new Admin(), $this->setting(2)));
    }

    public function test_user_can_only_create_a_setting_for_themselves(): void
    {
        $this->assertTrue($this->policy->create($this->user(1), 1));
        $this->assertFalse($this->policy->create($this->user(1), 2));
    }

    public function test_admin_cannot_create_a_setting(): void
    {
        $this->assertFalse($this->policy->create(new Admin(), 1));
    }

    public function test_owner_can_update_own_setting(): void
    {
        $this->assertTrue($this->policy->update($this->user(1), $this->setting(1)));
    }

    public function test_user_cannot_update_someone_elses_setting(): void
    {
        $this->assertFalse($this->policy->update($this->user(1), $this->setting(2)));
    }

    public function test_admin_can_update_any_setting(): void
    {
        $this->assertTrue($this->policy->update(new Admin(), $this->setting(2)));
    }
}
