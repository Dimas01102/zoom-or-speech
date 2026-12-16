<?php

namespace Tests\Feature\Security;

use App\Models\Admin;
use App\Models\History;
use App\Models\Konten;
use App\Models\ServiceCredential;
use App\Models\UsageLog;
use App\Models\User;
use App\Models\UserSetting;
use App\Policies\AdminPolicy;
use App\Policies\HistoryPolicy;
use App\Policies\KontenPolicy;
use App\Policies\ServiceCredentialPolicy;
use App\Policies\UsageLogPolicy;
use App\Policies\UserPolicy;
use App\Policies\UserSettingPolicy;
use PHPUnit\Framework\TestCase;

/** Matriks hak akses (otorisasi) per peran. Tidak menyentuh database. */
class PolicyTest extends TestCase
{
    private function user(int $id): User
    {
        $u = new User();
        $u->id_user = $id;

        return $u;
    }

    private function admin(): Admin
    {
        $a = new Admin();
        $a->id_admin = 1;

        return $a;
    }

    private function history(int $ownerId): History
    {
        $h = new History();
        $h->id_user = $ownerId;

        return $h;
    }

    private function setting(int $ownerId): UserSetting
    {
        $s = new UserSetting();
        $s->id_setting = $ownerId;

        return $s;
    }

    // ---- History
    public function test_PL01_history_view(): void
    {
        $p = new HistoryPolicy();
        $this->assertTrue($p->view($this->admin(), $this->history(1)));
        $this->assertTrue($p->view($this->user(1), $this->history(1)));
        $this->assertFalse($p->view($this->user(2), $this->history(1)));
    }

    public function test_PL02_history_create_hanya_user(): void
    {
        $p = new HistoryPolicy();
        $this->assertTrue($p->create($this->user(1)));
        $this->assertFalse($p->create($this->admin()));
    }

    public function test_PL03_history_delete_hanya_pemilik(): void
    {
        $p = new HistoryPolicy();
        $this->assertTrue($p->delete($this->user(1), $this->history(1)));
        $this->assertFalse($p->delete($this->user(2), $this->history(1)));
        $this->assertFalse($p->delete($this->admin(), $this->history(1)));
    }

    public function test_PL04_history_tidak_boleh_diubah_siapa_pun(): void
    {
        $p = new HistoryPolicy();
        $this->assertFalse($p->update($this->user(1), $this->history(1)));
        $this->assertFalse($p->update($this->admin(), $this->history(1)));
    }

    // ---- Konten
    public function test_PL05_konten_semua_boleh_lihat_hanya_admin_ubah(): void
    {
        $p = new KontenPolicy();
        $k = new Konten();
        $this->assertTrue($p->viewAny($this->user(1)));
        $this->assertTrue($p->viewAny($this->admin()));
        foreach (['create' => [], 'update' => [$k], 'delete' => [$k]] as $aksi => $arg) {
            $this->assertTrue($p->$aksi($this->admin(), ...$arg), "admin $aksi");
            $this->assertFalse($p->$aksi($this->user(1), ...$arg), "user $aksi");
        }
    }

    // ---- UsageLog
    public function test_PL06_usage_log(): void
    {
        $p = new UsageLogPolicy();
        $this->assertTrue($p->create($this->user(1)));
        $this->assertTrue($p->viewAny($this->admin()));
        $this->assertTrue($p->delete($this->admin()));
    }

    // ---- UserSetting
    public function test_PL07_user_setting_view_dan_update(): void
    {
        $p = new UserSettingPolicy();
        foreach (['view', 'update'] as $aksi) {
            $this->assertTrue($p->$aksi($this->admin(), $this->setting(1)), "admin $aksi");
            $this->assertTrue($p->$aksi($this->user(1), $this->setting(1)), "pemilik $aksi");
            $this->assertFalse($p->$aksi($this->user(2), $this->setting(1)), "orang lain $aksi");
        }
    }

    public function test_PL08_user_setting_create_hanya_untuk_diri_sendiri(): void
    {
        $p = new UserSettingPolicy();
        $this->assertTrue($p->create($this->user(1), 1));
        $this->assertFalse($p->create($this->user(1), 2));
        $this->assertFalse($p->create($this->admin(), 1));
    }

    // ---- User
    public function test_PL09_user_policy(): void
    {
        $p = new UserPolicy();
        $this->assertTrue($p->view($this->admin(), $this->user(1)));
        $this->assertTrue($p->view($this->user(1), $this->user(1)));
        $this->assertFalse($p->view($this->user(2), $this->user(1)));
        $this->assertTrue($p->update($this->admin(), $this->user(1)));
        $this->assertFalse($p->update($this->user(1), $this->user(1)));
        $this->assertTrue($p->delete($this->admin(), $this->user(1)));
        $this->assertFalse($p->delete($this->user(1), $this->user(1)));
    }

    // ---- ServiceCredential
    public function test_PL10_service_credential_hanya_admin(): void
    {
        $p = new ServiceCredentialPolicy();
        $this->assertTrue($p->viewAny($this->admin()));
        $this->assertTrue($p->update($this->admin(), new ServiceCredential()));
    }

    // ---- Admin (butuh DB untuk count) -> lihat AdminPolicyDbTest di bawah
    public function test_PL11_admin_policy_create_update_view(): void
    {
        $p = new AdminPolicy();
        $this->assertTrue($p->viewAny($this->admin()));
        $this->assertTrue($p->create($this->admin()));
        $this->assertTrue($p->update($this->admin(), $this->admin()));
    }
}
