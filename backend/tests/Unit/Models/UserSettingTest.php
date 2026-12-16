<?php

namespace Tests\Unit\Models;

use App\Models\User;
use App\Models\UserSetting;
use Illuminate\Database\QueryException;
use Tests\Support\CreatesRecords;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

class UserSettingTest extends TestCase
{
    use CreatesRecords;
    use UsesInMemoryDatabase;

    public function test_uses_pgsql_lansia_connection_and_user_setting_table(): void
    {
        $setting = new UserSetting();

        $this->assertSame('pgsql_lansia', $setting->getConnectionName());
        $this->assertSame('user_setting', $setting->getTable());
        $this->assertSame('id_setting', $setting->getKeyName());
        $this->assertFalse($setting->usesTimestamps());
    }

    public function test_primary_key_is_the_user_id_and_not_auto_incremented(): void
    {
        $user = $this->makeUser();
        $setting = $this->makeSetting($user);

        $this->assertFalse($setting->incrementing);
        $this->assertSame($user->id_user, $setting->id_setting);
    }

    public function test_voice_speed_is_always_a_float(): void
    {
        // PostgreSQL mengirim kolom float sebagai string lewat PDO; cast
        // memastikan JSON API berisi angka.
        $setting = $this->makeSetting($this->makeUser(), ['kecepatan_suara' => '0.75']);

        $fresh = $setting->fresh();

        $this->assertIsFloat($fresh->kecepatan_suara);
        $this->assertSame(0.75, $fresh->kecepatan_suara);
        $this->assertSame(0.75, $fresh->toArray()['kecepatan_suara']);
    }

    public function test_database_defaults_are_half_speed_and_indonesian(): void
    {
        $user = $this->makeUser();
        UserSetting::create(['id_setting' => $user->id_user]);

        $fresh = UserSetting::find($user->id_user);

        $this->assertSame(0.5, $fresh->kecepatan_suara);
        $this->assertSame('id', $fresh->bahasa);
    }

    public function test_belongs_to_its_user(): void
    {
        $user = $this->makeUser(['username' => 'Pemilik']);
        $setting = $this->makeSetting($user);

        $this->assertInstanceOf(User::class, $setting->user);
        $this->assertSame('Pemilik', $setting->user->username);
    }

    public function test_user_must_exist(): void
    {
        $this->expectException(QueryException::class);

        UserSetting::create(['id_setting' => 9999, 'kecepatan_suara' => 0.5, 'bahasa' => 'id']);
    }

    public function test_only_one_setting_row_per_user(): void
    {
        $user = $this->makeUser();
        $this->makeSetting($user);

        $this->expectException(QueryException::class);

        $this->makeSetting($user);
    }
}
