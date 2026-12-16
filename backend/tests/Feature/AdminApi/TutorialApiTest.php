<?php

namespace Tests\Feature\AdminApi;

use App\Models\Konten;
use Illuminate\Support\Facades\DB;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\Support\CreatesRecords;
use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

class TutorialApiTest extends TestCase
{
    use CreatesRecords;
    use UsesInMemoryDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->actingAs($this->makeAdmin('editor_konten'), 'admin');
    }

    /** @return array<string, string> */
    private function validPayload(): array
    {
        return ['judul' => 'Cara Memindai', 'deskripsi' => 'Arahkan kamera ke teks.', 'video' => 'https://www.youtube.com/watch?v=abc'];
    }

    public function test_index_lists_newest_first(): void
    {
        foreach ([['Lama', '2026-01-01 00:00:00'], ['Baru', '2026-02-01 00:00:00']] as [$judul, $waktu]) {
            DB::table('konten')->insert([
                'judul' => $judul, 'deskripsi' => 'd', 'video' => 'https://youtu.be/x',
                'created_at' => $waktu, 'updated_at' => $waktu,
            ]);
        }

        $this->assertSame(['Baru', 'Lama'], $this->getJson('/admin-api/tutorial')->assertOk()->json('*.judul'));
    }

    public function test_store_creates_content_stamped_with_the_admin_username(): void
    {
        $this->postJson('/admin-api/tutorial', $this->validPayload())
            ->assertCreated()
            ->assertJsonPath('judul', 'Cara Memindai')
            ->assertJsonPath('diperbarui_oleh', 'editor_konten');

        $this->assertDatabaseHas('konten', ['judul' => 'Cara Memindai', 'diperbarui_oleh' => 'editor_konten']);
        $this->assertDatabaseHas('usage_logs', ['id_user' => null, 'jenis_aktivitas' => 'konten_created']);
    }

    public function test_store_ignores_a_spoofed_updater_name(): void
    {
        $this->postJson('/admin-api/tutorial', $this->validPayload() + ['diperbarui_oleh' => 'orang_lain'])->assertCreated();

        $this->assertSame('editor_konten', Konten::first()->diperbarui_oleh);
    }

    /** @return array<string, array{array<string, mixed>, string}> */
    public static function invalidPayloads(): array
    {
        $valid = ['judul' => 'J', 'deskripsi' => 'D', 'video' => 'https://youtu.be/x'];

        return [
            'judul kosong' => [array_diff_key($valid, ['judul' => 1]), 'judul'],
            'judul > 255' => [['judul' => str_repeat('a', 256)] + $valid, 'judul'],
            'deskripsi kosong' => [array_diff_key($valid, ['deskripsi' => 1]), 'deskripsi'],
            'video kosong' => [array_diff_key($valid, ['video' => 1]), 'video'],
            'video bukan url' => [['video' => 'bukan-url'] + $valid, 'video'],
            'video > 255' => [['video' => 'https://example.com/'.str_repeat('a', 250)] + $valid, 'video'],
        ];
    }

    /** @param array<string, mixed> $payload */
    #[DataProvider('invalidPayloads')]
    public function test_store_rejects_invalid_payloads(array $payload, string $field): void
    {
        $this->postJson('/admin-api/tutorial', $payload)->assertStatus(422)->assertJsonValidationErrors($field);

        $this->assertDatabaseCount('konten', 0);
        $this->assertDatabaseMissing('usage_logs', ['jenis_aktivitas' => 'konten_created']);
    }

    public function test_update_changes_only_the_given_fields(): void
    {
        $konten = $this->makeKonten(['judul' => 'Lama', 'deskripsi' => 'Tetap', 'diperbarui_oleh' => 'orang_lain']);

        $this->putJson("/admin-api/tutorial/{$konten->id_konten}", ['judul' => 'Baru'])
            ->assertOk()
            ->assertExactJson(['success' => true]);

        $fresh = $konten->fresh();
        $this->assertSame('Baru', $fresh->judul);
        $this->assertSame('Tetap', $fresh->deskripsi);
        $this->assertSame('editor_konten', $fresh->diperbarui_oleh);
        $this->assertDatabaseHas('usage_logs', ['jenis_aktivitas' => 'konten_updated']);
    }

    public function test_update_rejects_an_invalid_video_url(): void
    {
        $konten = $this->makeKonten();

        $this->putJson("/admin-api/tutorial/{$konten->id_konten}", ['video' => 'bukan-url'])
            ->assertStatus(422)
            ->assertJsonValidationErrors('video');
    }

    public function test_update_unknown_content_returns_404(): void
    {
        $this->putJson('/admin-api/tutorial/9999', ['judul' => 'x'])->assertNotFound();
    }

    public function test_destroy_removes_the_content_and_logs_it(): void
    {
        $konten = $this->makeKonten();

        $this->deleteJson("/admin-api/tutorial/{$konten->id_konten}")->assertOk()->assertExactJson(['success' => true]);

        $this->assertDatabaseMissing('konten', ['id_konten' => $konten->id_konten]);
        $this->assertDatabaseHas('usage_logs', ['jenis_aktivitas' => 'konten_deleted']);
    }

    public function test_destroy_unknown_content_returns_404(): void
    {
        $this->deleteJson('/admin-api/tutorial/9999')->assertNotFound();
    }

    public function test_there_is_no_show_route(): void
    {
        $konten = $this->makeKonten();

        $this->getJson("/admin-api/tutorial/{$konten->id_konten}")->assertStatus(405);
    }
}
