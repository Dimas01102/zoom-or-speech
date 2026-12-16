<?php

namespace Tests\Unit\Models;

use App\Models\History;
use App\Models\UsageLog;
use App\Models\User;
use App\Models\UserSetting;
use Illuminate\Database\UniqueConstraintViolationException;
use Tests\Support\CreatesRecords;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

class UserTest extends TestCase
{
    use CreatesRecords;
    use UsesInMemoryDatabase;

    public function test_uses_pgsql_admin_connection_and_user_table(): void
    {
        $user = new User();

        $this->assertSame('pgsql_admin', $user->getConnectionName());
        $this->assertSame('user', $user->getTable());
        $this->assertSame('id_user', $user->getKeyName());
        $this->assertFalse($user->usesTimestamps());
    }

    public function test_authenticatable_identifier_is_id_user(): void
    {
        $user = $this->makeUser();

        $this->assertSame('id_user', $user->getAuthIdentifierName());
        $this->assertSame($user->id_user, $user->getAuthIdentifier());
    }

    public function test_guest_user_can_be_created_without_email(): void
    {
        $user = $this->makeUser(['email' => null]);

        $this->assertNull($user->fresh()->email);
    }

    public function test_many_guests_without_email_can_coexist(): void
    {
        $this->makeUser(['email' => null]);
        $this->makeUser(['email' => null]);

        $this->assertSame(2, User::count());
    }

    public function test_firebase_uid_must_be_unique(): void
    {
        $this->makeUser(['firebase_uid' => 'uid-sama']);

        $this->expectException(UniqueConstraintViolationException::class);

        $this->makeUser(['firebase_uid' => 'uid-sama']);
    }

    public function test_non_null_email_must_be_unique(): void
    {
        $this->makeUser(['email' => 'sama@example.com']);

        $this->expectException(UniqueConstraintViolationException::class);

        $this->makeUser(['email' => 'sama@example.com']);
    }

    public function test_id_user_is_not_mass_assignable(): void
    {
        $user = User::create([
            'username' => 'Budi',
            'firebase_uid' => 'uid-mass',
            'tanggal_dibuat' => now(),
            'id_user' => 999,
        ]);

        $this->assertNotSame(999, $user->id_user);
    }

    public function test_history_relation_returns_only_the_owners_rows(): void
    {
        $budi = $this->makeUser(['username' => 'Budi']);
        $sari = $this->makeUser(['username' => 'Sari']);
        $this->makeHistory($budi, ['teks_hasil' => 'satu']);
        $this->makeHistory($budi, ['teks_hasil' => 'dua']);
        $this->makeHistory($sari, ['teks_hasil' => 'milik sari']);

        $this->assertCount(2, $budi->history);
        $this->assertEqualsCanonicalizing(['satu', 'dua'], $budi->history->pluck('teks_hasil')->all());
        $this->assertTrue($budi->history->every(fn (History $h) => $h->id_user === $budi->id_user));
    }

    public function test_setting_relation_maps_id_setting_to_id_user(): void
    {
        $user = $this->makeUser();
        $this->assertNull($user->setting);

        $this->makeSetting($user, ['bahasa' => 'en']);

        $this->assertInstanceOf(UserSetting::class, $user->fresh()->setting);
        $this->assertSame('en', $user->fresh()->setting->bahasa);
    }

    public function test_deleting_user_cascades_to_history_and_setting(): void
    {
        $user = $this->makeUser();
        $this->makeHistory($user);
        $this->makeSetting($user);

        $user->delete();

        $this->assertSame(0, History::count());
        $this->assertSame(0, UserSetting::count());
    }

    public function test_deleting_user_keeps_usage_logs_but_clears_their_owner(): void
    {
        $user = $this->makeUser();
        $log = $this->makeUsageLog($user->id_user, 'scan');

        $user->delete();

        $this->assertNull($log->fresh()->id_user);
        $this->assertSame(1, UsageLog::count());
    }
}
