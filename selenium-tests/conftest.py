import os

import pytest
from selenium import webdriver

import jelas


@pytest.hookimpl(tryfirst=True, hookwrapper=True)
def pytest_runtest_makereport(item, call):
    outcome = yield
    rep = outcome.get_result()
    setattr(item, "rep_" + rep.when, rep)


def _new_driver():
    opts = webdriver.ChromeOptions()
    if jelas.HEADLESS:
        opts.add_argument("--headless=new")
    opts.add_argument("--window-size=1440,900")
    d = webdriver.Chrome(options=opts)  # chromedriver diunduh otomatis (Selenium Manager)
    d.implicitly_wait(0)
    return d


def _screenshot_on_fail(request, d):
    rep = getattr(request.node, "rep_call", None)
    if rep is not None and rep.failed:
        os.makedirs("laporan/screenshot", exist_ok=True)
        d.save_screenshot(f"laporan/screenshot/{request.node.name}.png")


# ---------------------------------------------------------------- sesi
@pytest.fixture(scope="session", autouse=True)
def pemanasan():
    """Memanaskan server (kompilasi Blade/cache pertama kali bisa >10 detik dan membuat test pertama
    gagal) sekaligus mengambil SATU sesi login yang dipakai bersama oleh test lain."""
    jelas.clear_throttle()
    d = _new_driver()
    cookies = []
    try:
        jelas.login_ok(d, t=180)
        jelas.set_locale(d, "id")
        for slug in jelas.HALAMAN:
            try:
                d.set_page_load_timeout(180)
                d.get(jelas.url(slug))
            except Exception:  # noqa: BLE001
                pass
        cookies = d.get_cookies()
    except Exception as e:  # noqa: BLE001
        print(f"\n[pemanasan] gagal login awal: {e}")
    finally:
        d.quit()
    return cookies


@pytest.fixture(scope="session")
def seed():
    """Data uji (pengguna, riwayat, pengaturan, log) lewat php artisan db:seed. Dibersihkan di akhir."""
    data, out = jelas.seed_data()
    if data is None:
        pytest.skip(f"Seeder gagal dijalankan, test yang butuh data dilewati.\n{out}")
    yield data
    jelas.unseed_data()


# ---------------------------------------------------------------- per test
@pytest.fixture()
def driver(request):
    d = _new_driver()
    yield d
    _screenshot_on_fail(request, d)
    d.quit()


@pytest.fixture()
def admin(request, pemanasan):
    """Browser yang SUDAH login memakai sesi bersama (tidak menambah hitungan throttle login).
    Jangan dipakai untuk test yang logout/mengubah sesi: pakai fresh_admin."""
    d = _new_driver()
    if pemanasan:
        d.get(jelas.url("login"))
        for c in pemanasan:
            c = {k: v for k, v in c.items() if k in ("name", "value", "path", "domain", "secure", "httpOnly", "expiry")}
            try:
                d.add_cookie(c)
            except Exception:  # noqa: BLE001
                pass
        d.get(jelas.url())
        if "/admin/login" in d.current_url:  # sesi tidak valid -> login biasa
            jelas.clear_throttle()
            jelas.login_ok(d)
    else:
        jelas.clear_throttle()
        jelas.login_ok(d)
    jelas.set_locale(d, "id")
    d.get(jelas.url())
    yield d
    _screenshot_on_fail(request, d)
    d.quit()


@pytest.fixture()
def fresh_admin(request, pemanasan):
    """Browser dengan login SENDIRI (sesi terpisah) untuk test logout / ganti bahasa / ganti akun."""
    d = _new_driver()
    jelas.clear_throttle()
    jelas.login_ok(d)
    jelas.set_locale(d, "id")
    d.get(jelas.url())
    yield d
    _screenshot_on_fail(request, d)
    d.quit()
