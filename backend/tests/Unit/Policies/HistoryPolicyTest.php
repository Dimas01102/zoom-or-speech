<?php

namespace Tests\Unit\Policies;

use App\Models\Admin;
use App\Models\History;
use App\Models\User;
use App\Policies\HistoryPolicy;
use Tests\TestCase;

class HistoryPolicyTest extends TestCase
{
    private HistoryPolicy $policy;

    protected function setUp(): void
    {
        parent::setUp();
        $this->policy = new HistoryPolicy();
    }

    private function user(int $id): User
    {
        return (new User())->forceFill(['id_user' => $id]);
    }

    private function history(int $ownerId): History
    {
        return (new History())->forceFill(['id_user' => $ownerId]);
    }

    public function test_owner_can_view_own_history(): void
    {
        $this->assertTrue($this->policy->view($this->user(1), $this->history(1)));
    }

    public function test_user_cannot_view_someone_elses_history(): void
    {
        $this->assertFalse($this->policy->view($this->user(1), $this->history(2)));
    }

    public function test_admin_can_view_any_history(): void
    {
        $this->assertTrue($this->policy->view(new Admin(), $this->history(2)));
    }

    public function test_only_regular_users_can_create_history(): void
    {
        $this->assertTrue($this->policy->create($this->user(1)));
        $this->assertFalse($this->policy->create(new Admin()));
    }

    public function test_owner_can_delete_own_history(): void
    {
        $this->assertTrue($this->policy->delete($this->user(1), $this->history(1)));
    }

    public function test_user_cannot_delete_someone_elses_history(): void
    {
        $this->assertFalse($this->policy->delete($this->user(1), $this->history(2)));
    }

    public function test_admin_cannot_delete_history(): void
    {
        $this->assertFalse($this->policy->delete(new Admin(), $this->history(1)));
    }

    public function test_nobody_can_update_history_not_even_admin(): void
    {
        $this->assertFalse($this->policy->update($this->user(1), $this->history(1)));
        $this->assertFalse($this->policy->update(new Admin(), $this->history(1)));
    }
}
