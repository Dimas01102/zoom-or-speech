<?php

namespace Tests\Feature;

use Tests\Support\UsesInMemoryDatabase;
use Tests\TestCase;

/**
 * GET /admin/locale/{locale}: pengganti bahasa panel admin.
 */
class LocaleSwitchTest extends TestCase
{
    use UsesInMemoryDatabase;

    public function test_switching_to_english_stores_session_and_cookie(): void
    {
        $this->get('/admin/locale/en')
            ->assertRedirect('/admin')
            ->assertSessionHas('locale', 'en')
            ->assertCookie('app_locale', 'en');
    }

    public function test_switching_to_indonesian_is_supported(): void
    {
        $this->get('/admin/locale/id')
            ->assertSessionHas('locale', 'id')
            ->assertCookie('app_locale', 'id');
    }

    public function test_unsupported_locale_returns_404_and_stores_nothing(): void
    {
        $this->get('/admin/locale/fr')
            ->assertNotFound()
            ->assertSessionMissing('locale');
    }

    public function test_redirects_back_to_the_previous_page(): void
    {
        $this->withSession(['_previous' => ['url' => url('/admin/konten')]])
            ->get('/admin/locale/en')
            ->assertRedirect(url('/admin/konten'));
    }

    public function test_cookie_lasts_one_year(): void
    {
        $cookie = $this->get('/admin/locale/en')->getCookie('app_locale', false);

        $this->assertNotNull($cookie);
        $this->assertEqualsWithDelta(now()->addMinutes(525600)->getTimestamp(), $cookie->getExpiresTime(), 5);
    }
}
