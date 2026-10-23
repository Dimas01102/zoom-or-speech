<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\App;

class SetLocaleFromSession
{
    /**
     * Tetapkan locale aplikasi dari session atau cookie,
     * agar panel Filament serta terjemahan built-in Filament tetap konsisten
     * meskipun pengguna sudah melakukan logout.
     */
    public function handle(Request $request, Closure $next)
    {
        // 1. Cek dulu dari session (jika user sedang login)
        // 2. Jika tidak ada di session, cek dari cookie (agar saat logout tetap tersimpan)
        // 3. Jika tidak ada di keduanya, gunakan default config app locale
        $locale = $request->session()->get('locale') 
                  ?? $request->cookie('app_locale') 
                  ?? config('app.locale');

        if (in_array($locale, ['id', 'en'], true)) {
            App::setLocale($locale);
        }

        return $next($request);
    }
}