<?php

namespace Tests\Feature\Api;

class KontenApiTest extends ApiTestCase
{
    public function test_KT01_tanpa_token_ditolak(): void
    {
        $this->api('GET', '/api/konten')->assertStatus(401);
    }

    public function test_KT02_pengguna_login_bisa_melihat_daftar_konten(): void
    {
        $this->createKonten('daftar');
        $token = $this->loginAs('token-a', 'kt02');

        $res = $this->api('GET', '/api/konten', [], $token)->assertOk();

        $this->assertIsArray($res->json());
        $res->assertJsonStructure([['id_konten', 'judul', 'deskripsi', 'video']]);
        $this->assertStringContainsString($this->tag.' daftar', $res->getContent());
    }

    public function test_KT03_konten_tidak_bisa_diubah_lewat_api(): void
    {
        $token = $this->loginAs('token-a', 'kt03');

        $this->assertContains($this->api('POST', '/api/konten', ['judul' => 'x'], $token)->status(), [404, 405]);
        $this->assertContains($this->api('PUT', '/api/konten/1', ['judul' => 'x'], $token)->status(), [404, 405]);
        $this->assertContains($this->api('DELETE', '/api/konten/1', [], $token)->status(), [404, 405]);
    }

    public function test_KT04_konten_terbaru_diperbarui_tampil_paling_atas(): void
    {
        $lama = $this->createKonten('lama');
        $baru = $this->createKonten('baru');
        \Illuminate\Support\Facades\DB::connection('pgsql_admin')->table('konten')
            ->where('id_konten', $lama->id_konten)->update(['updated_at' => now()->subDay()]);
        $token = $this->loginAs('token-a', 'kt04');

        $judul = collect($this->api('GET', '/api/konten', [], $token)->json())->pluck('judul')->values();

        $this->assertLessThan($judul->search($lama->judul), $judul->search($baru->judul));
    }
}
