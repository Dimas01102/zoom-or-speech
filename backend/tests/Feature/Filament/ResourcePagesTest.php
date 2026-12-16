<?php

namespace Tests\Feature\Filament;

use App\Filament\Resources\AdminResource\Pages\CreateAdmin;
use App\Filament\Resources\AdminResource\Pages\EditAdmin;
use App\Filament\Resources\AdminResource\Pages\ListAdmins;
use App\Filament\Resources\KontenResource\Pages\CreateKonten;
use App\Filament\Resources\KontenResource\Pages\EditKonten;
use App\Filament\Resources\KontenResource\Pages\ListKonten;
use App\Filament\Resources\ServiceCredentialResource\Pages\ListServiceCredentials;
use App\Filament\Resources\UsageLogResource\Pages\ListUsageLogs;
use App\Filament\Resources\UserResource\Pages\ListUsers;
use App\Filament\Resources\UserSettingResource\Pages\ListUserSettings;
use App\Models\Admin;
use App\Models\Konten;
use App\Models\ServiceCredential;
use Filament\Actions\DeleteAction;
use Illuminate\Support\Facades\Hash;
use Livewire\Livewire;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\Support\CreatesRecords;
use Tests\Support\FakesFirebase;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

/**
 * Smoke + alur utama halaman resource panel admin (Filament).
 */
class ResourcePagesTest extends TestCase
{
    use CreatesRecords;
    use FakesFirebase;
    use UsesInMemoryDatabase;

    private Admin $admin;

    protected function setUp(): void
    {
        parent::setUp();

        $this->admin = $this->makeAdmin('admin_panel');
        $this->actingAs($this->admin, 'admin');
    }

    /** @return array<string, array{string}> */
    public static function resourceSlugs(): array
    {
        return [
            'konten' => ['konten'],
            'api-key' => ['api-key'],
            'log aktivitas' => ['log-aktivitas'],
            'manajemen admin' => ['manajemen-admin'],
            'riwayat' => ['riwayat'],
            'kelola user' => ['kelola-user'],
            'pengaturan user' => ['pengaturan-user'],
        ];
    }

    #[DataProvider('resourceSlugs')]
    public function test_admin_can_open_every_resource_index(string $slug): void
    {
        $this->get("/admin/{$slug}")->assertSuccessful();
    }

    #[DataProvider('resourceSlugs')]
    public function test_guest_is_redirected_to_login(string $slug): void
    {
        $this->app['auth']->forgetGuards();

        $this->get("/admin/{$slug}")->assertRedirect('/admin/login');
    }

    // ----------------------------------------------------------------- konten

    public function test_konten_table_lists_records(): void
    {
        $a = $this->makeKonten(['judul' => 'Tutorial A']);
        $b = $this->makeKonten(['judul' => 'Tutorial B']);

        Livewire::test(ListKonten::class)
            ->assertSuccessful()
            ->assertCanSeeTableRecords([$a, $b]);
    }

    public function test_konten_table_can_be_searched_by_title(): void
    {
        $cocok = $this->makeKonten(['judul' => 'Cara Memindai']);
        $lain = $this->makeKonten(['judul' => 'Pengaturan Suara']);

        Livewire::test(ListKonten::class)
            ->searchTable('Memindai')
            ->assertCanSeeTableRecords([$cocok])
            ->assertCanNotSeeTableRecords([$lain]);
    }

    public function test_create_konten_saves_stamps_the_admin_and_logs(): void
    {
        Livewire::test(CreateKonten::class)
            ->fillForm([
                'judul' => 'Tutorial Baru',
                'video' => 'https://www.youtube.com/watch?v=abc',
                'deskripsi' => 'Isi tutorial',
            ])
            ->call('create')
            ->assertHasNoFormErrors();

        $this->assertDatabaseHas('konten', ['judul' => 'Tutorial Baru', 'diperbarui_oleh' => 'admin_panel']);
        $this->assertDatabaseHas('usage_logs', ['jenis_aktivitas' => 'konten_created']);
    }

    public function test_create_konten_validates_required_fields_and_url(): void
    {
        Livewire::test(CreateKonten::class)
            ->fillForm(['judul' => '', 'video' => 'bukan-url', 'deskripsi' => ''])
            ->call('create')
            ->assertHasFormErrors(['judul' => 'required', 'video' => 'url', 'deskripsi' => 'required']);

        $this->assertDatabaseCount('konten', 0);
    }

    public function test_edit_konten_updates_and_logs(): void
    {
        $konten = $this->makeKonten(['judul' => 'Lama', 'diperbarui_oleh' => 'orang_lain']);

        Livewire::test(EditKonten::class, ['record' => $konten->getRouteKey()])
            ->assertFormSet(['judul' => 'Lama'])
            ->fillForm(['judul' => 'Baru'])
            ->call('save')
            ->assertHasNoFormErrors();

        $fresh = $konten->fresh();
        $this->assertSame('Baru', $fresh->judul);
        $this->assertSame('admin_panel', $fresh->diperbarui_oleh);
        $this->assertDatabaseHas('usage_logs', ['jenis_aktivitas' => 'konten_updated']);
    }

    public function test_delete_action_removes_konten_and_logs(): void
    {
        $konten = $this->makeKonten();

        Livewire::test(EditKonten::class, ['record' => $konten->getRouteKey()])
            ->callAction(DeleteAction::class);

        $this->assertNull(Konten::find($konten->id_konten));
        $this->assertDatabaseHas('usage_logs', ['jenis_aktivitas' => 'konten_deleted']);
    }

    // ----------------------------------------------------------- admin account

    public function test_create_admin_hashes_the_password(): void
    {
        Livewire::test(CreateAdmin::class)
            ->fillForm(['username' => 'admin_baru', 'password' => 'rahasia-123'])
            ->call('create')
            ->assertHasNoFormErrors();

        $admin = Admin::where('username', 'admin_baru')->first();
        $this->assertNotNull($admin);
        $this->assertTrue(Hash::check('rahasia-123', $admin->password));
    }

    public function test_create_admin_validates_password_length_and_unique_username(): void
    {
        Livewire::test(CreateAdmin::class)
            ->fillForm(['username' => 'admin_panel', 'password' => '1234567'])
            ->call('create')
            ->assertHasFormErrors(['username' => 'unique', 'password' => 'min']);
    }

    public function test_edit_admin_without_password_keeps_the_current_one(): void
    {
        $other = $this->makeAdmin('lama', 'password-lama-1');

        Livewire::test(EditAdmin::class, ['record' => $other->getRouteKey()])
            ->fillForm(['username' => 'baru', 'password' => ''])
            ->call('save')
            ->assertHasNoFormErrors();

        $fresh = $other->fresh();
        $this->assertSame('baru', $fresh->username);
        $this->assertTrue(Hash::check('password-lama-1', $fresh->password));
    }

    public function test_admin_table_lists_admins(): void
    {
        $other = $this->makeAdmin('admin_lain');

        Livewire::test(ListAdmins::class)->assertCanSeeTableRecords([$this->admin, $other]);
    }

    // ---------------------------------------------------------- service credential

    public function test_opening_api_key_page_refreshes_every_status(): void
    {
        $this->firebase()->shouldReceive('listUsers')->andReturn(new \ArrayIterator([]));
        $firebase = $this->makeCredential(['nama_layanan' => 'Firebase Authentication', 'status' => 'nonaktif']);
        $ocr = $this->makeCredential(['nama_layanan' => 'Google ML Kit (OCR)', 'status' => 'aktif']);

        Livewire::test(ListServiceCredentials::class)->assertSuccessful();

        $this->assertSame('aktif', ServiceCredential::find($firebase->id_service)->status);
        $this->assertSame('nonaktif', ServiceCredential::find($ocr->id_service)->status);
    }

    public function test_api_key_page_still_renders_when_the_status_check_fails(): void
    {
        $this->firebase()->shouldReceive('listUsers')->andThrow(new \RuntimeException('offline'));
        $this->makeCredential(['nama_layanan' => 'Firebase Authentication', 'status' => 'aktif']);

        Livewire::test(ListServiceCredentials::class)->assertSuccessful();
    }

    // ------------------------------------------------------------- read-only lists

    public function test_user_table_lists_users(): void
    {
        $user = $this->makeUser(['username' => 'Budi']);

        Livewire::test(ListUsers::class)->assertSuccessful()->assertCanSeeTableRecords([$user]);
    }

    public function test_user_setting_table_lists_settings(): void
    {
        $setting = $this->makeSetting($this->makeUser());

        Livewire::test(ListUserSettings::class)->assertSuccessful()->assertCanSeeTableRecords([$setting]);
    }

    public function test_usage_log_table_lists_logs(): void
    {
        $log = $this->makeUsageLog(null, 'scan');

        Livewire::test(ListUsageLogs::class)->assertSuccessful()->assertCanSeeTableRecords([$log]);
    }
}
