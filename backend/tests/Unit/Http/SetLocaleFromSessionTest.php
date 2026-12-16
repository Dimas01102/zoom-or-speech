<?php

namespace Tests\Unit\Http;

use App\Http\Middleware\SetLocaleFromSession;
use Illuminate\Http\Request;
use Illuminate\Session\ArraySessionHandler;
use Illuminate\Session\Store;
use Illuminate\Support\Facades\App;
use Tests\TestCase;

class SetLocaleFromSessionTest extends TestCase
{
    private function handleWith(?string $sessionLocale = null, ?string $cookieLocale = null): void
    {
        $request = Request::create('/admin');

        $session = new Store('uji', new ArraySessionHandler(120));
        if ($sessionLocale !== null) {
            $session->put('locale', $sessionLocale);
        }
        $request->setLaravelSession($session);

        if ($cookieLocale !== null) {
            $request->cookies->set('app_locale', $cookieLocale);
        }

        (new SetLocaleFromSession())->handle($request, fn () => response('ok'));
    }

    public function test_uses_the_locale_stored_in_session(): void
    {
        App::setLocale('id');

        $this->handleWith(sessionLocale: 'en');

        $this->assertSame('en', App::getLocale());
    }

    public function test_falls_back_to_the_cookie_when_session_is_empty(): void
    {
        App::setLocale('id');

        $this->handleWith(cookieLocale: 'en');

        $this->assertSame('en', App::getLocale());
    }

    public function test_session_takes_priority_over_cookie(): void
    {
        App::setLocale('id');

        $this->handleWith(sessionLocale: 'id', cookieLocale: 'en');

        $this->assertSame('id', App::getLocale());
    }

    public function test_uses_the_configured_default_when_session_and_cookie_are_empty(): void
    {
        // Hanya translator yang diubah, config('app.locale') tetap 'en'.
        config(['app.locale' => 'en']);
        app('translator')->setLocale('id');

        $this->handleWith();

        $this->assertSame('en', app('translator')->getLocale());
    }

    public function test_unsupported_locale_is_ignored(): void
    {
        App::setLocale('id');

        $this->handleWith(sessionLocale: 'fr');

        $this->assertSame('id', App::getLocale());
    }

    public function test_request_is_passed_on_to_the_next_middleware(): void
    {
        $request = Request::create('/admin');
        $request->setLaravelSession(new Store('uji', new ArraySessionHandler(120)));

        $response = (new SetLocaleFromSession())->handle($request, fn () => response('lanjut', 201));

        $this->assertSame(201, $response->getStatusCode());
        $this->assertSame('lanjut', $response->getContent());
    }
}
