<?php

namespace Tests\Unit\Policies;

use App\Models\Admin;
use App\Models\Konten;
use App\Models\User;
use App\Policies\KontenPolicy;
use Tests\TestCase;

class KontenPolicyTest extends TestCase
{
    private KontenPolicy $policy;

    protected function setUp(): void
    {
        parent::setUp();
        $this->policy = new KontenPolicy();
    }

    public function test_everyone_can_list_konten(): void
    {
        $this->assertTrue($this->policy->viewAny(new User()));
        $this->assertTrue($this->policy->viewAny(new Admin()));
    }

    public function test_only_admin_can_create_konten(): void
    {
        $this->assertTrue($this->policy->create(new Admin()));
        $this->assertFalse($this->policy->create(new User()));
    }

    public function test_only_admin_can_update_konten(): void
    {
        $this->assertTrue($this->policy->update(new Admin(), new Konten()));
        $this->assertFalse($this->policy->update(new User(), new Konten()));
    }

    public function test_only_admin_can_delete_konten(): void
    {
        $this->assertTrue($this->policy->delete(new Admin(), new Konten()));
        $this->assertFalse($this->policy->delete(new User(), new Konten()));
    }
}
