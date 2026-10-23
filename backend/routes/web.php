<?php

use Illuminate\Support\Facades\Route;

// Root langsung diarahkan ke panel admin.
// Filament otomatis membawa ke /admin/login bila belum login,
// atau ke dashboard bila sudah login.
Route::redirect('/', '/admin');

// Switcher bahasa panel admin (Indonesia <-> Inggris).
// Disimpan di session dan dibaca oleh middleware SetLocaleFromSession.
Route::prefix('admin')->name('admin.')->group(function () {
    Route::get('/locale/{locale}', function (string $locale) {
        if (! in_array($locale, ['id', 'en'], true)) {
            abort(404);
        }

        // Simpan ke session
        request()->session()->put('locale', $locale);

        // Simpan juga ke cookie selama 1 tahun (525600 menit) agar bertahan saat logout
        $cookie = cookie('app_locale', $locale, 525600);

        return redirect(request()->session()->previousUrl() ?? url('/admin'))->cookie($cookie);
    })->name('locale.switch');
});
