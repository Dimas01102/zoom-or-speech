"""Konfigurasi & fungsi bantu bersama untuk semua test Selenium JELAS."""
import json
import os
import re
import shutil
import subprocess
import time
from pathlib import Path

from selenium.common.exceptions import StaleElementReferenceException
from selenium.webdriver.common.by import By
from selenium.webdriver.support import expected_conditions as EC
from selenium.webdriver.support.ui import WebDriverWait

HERE = Path(__file__).resolve().parent
BASE_URL = os.getenv("JELAS_URL", "http://127.0.0.1:8000").rstrip("/")
ADMIN_USER = os.getenv("JELAS_USER", "admin")
ADMIN_PASS = os.getenv("JELAS_PASS", "admin123")
HEADLESS = os.getenv("HEADLESS", "0") == "1"
# Batas tunggu (detik). Naikkan bila server/jaringan lambat: $env:JELAS_TIMEOUT="45"
TIMEOUT = int(os.getenv("JELAS_TIMEOUT", "25"))
# Folder backend Laravel (untuk menjalankan php artisan: seed data & bersihkan throttle)
BACKEND_PATH = Path(os.getenv("JELAS_BACKEND_PATH", str(HERE.parent / "backend")))

# slug resource panel admin (sesuai $slug di app/Filament/Resources)
HALAMAN = {
    "manajemen-admin": "Manajemen Admin",
    "riwayat": "Riwayat Pemindaian",
    "konten": "Konten Tutorial",
    "api-key": "Kredensial Layanan",
    "log-aktivitas": "Log Aktivitas",
    "kelola-user": "Manajemen Pengguna",
    "pengaturan-user": "Pengaturan Pengguna",
}
# resource yang tombol "tambah"-nya dinonaktifkan (canCreate = false)
TANPA_TAMBAH = ["riwayat", "log-aktivitas", "kelola-user", "pengaturan-user", "api-key"]

DELETE_WORDS = ("Delete", "Hapus")
EDIT_WORDS = ("Edit", "Ubah")
VIEW_WORDS = ("Lihat", "View")
CANCEL_WORDS = ("Cancel", "Batal")


def wait(d, t=None):
    return WebDriverWait(d, t or TIMEOUT, ignored_exceptions=(StaleElementReferenceException,))


def url(path=""):
    return f"{BASE_URL}/admin/{path}".rstrip("/") if path else f"{BASE_URL}/admin"


def uniq(prefix="uji"):
    return f"{prefix}_{int(time.time() * 1000) % 10_000_000}"


# ---------------- php artisan (seed data & throttle) ----------------
def php_artisan(*args, timeout=180):
    php = shutil.which("php")
    if not php or not (BACKEND_PATH / "artisan").exists():
        return False, "php/artisan tidak ditemukan (atur JELAS_BACKEND_PATH)"
    try:
        r = subprocess.run([php, "artisan", *args], cwd=BACKEND_PATH, capture_output=True,
                           text=True, timeout=timeout)
        return r.returncode == 0, (r.stdout + r.stderr).strip()
    except Exception as e:  # noqa: BLE001
        return False, str(e)


def clear_throttle():
    """Filament membatasi login 5x/menit. Hapus cache supaya test tidak saling mengganggu."""
    return php_artisan("cache:clear", timeout=60)[0]


def seed_data():
    ok, out = php_artisan("db:seed", "--class=SeleniumTestDataSeeder", "--force")
    if not ok:
        return None, out
    f = BACKEND_PATH / "storage" / "app" / "selenium_seed.json"
    try:
        return json.loads(f.read_text(encoding="utf-8")), out
    except Exception as e:  # noqa: BLE001
        return None, f"{out}\n{e}"


def unseed_data():
    return php_artisan("db:seed", "--class=SeleniumTestDataCleanupSeeder", "--force")[0]


# ---------------- login / logout ----------------
def first_displayed(d, css):
    for el in d.find_elements(By.CSS_SELECTOR, css):
        try:
            if el.is_displayed() and el.is_enabled():
                return el
        except Exception:  # noqa: BLE001
            continue
    return False


def _wait_livewire_ready(d):
    def _ready(drv):
        return drv.execute_script(
            """
            const el = document.querySelector('.fi-simple-main [wire\\\\:id], .fi-main [wire\\\\:id], [wire\\\\:id]');
            return Boolean(window.Livewire && el && window.Livewire.find(el.getAttribute('wire:id')));
            """
        )

    wait(d).until(_ready)


def login(d, user=ADMIN_USER, pwd=ADMIN_PASS):
    d.get(url("login"))
    u = wait(d).until(EC.visibility_of_element_located((By.ID, "data.username")))
    _wait_livewire_ready(d)
    u.clear()
    u.send_keys(user)
    p = d.find_element(By.ID, "data.password")
    p.clear()
    p.send_keys(pwd)
    btn = wait(d).until(lambda x: first_displayed(x, "form button[type='submit']"))
    btn.click()


def login_ok(d, user=ADMIN_USER, pwd=ADMIN_PASS, t=60):
    login(d, user, pwd)
    wait(d, t).until(lambda x: "/admin/login" not in x.current_url)


def set_locale(d, locale="id"):
    d.get(f"{BASE_URL}/admin/locale/{locale}")


def logout(d):
    wait(d).until(EC.element_to_be_clickable((By.CSS_SELECTOR, ".fi-user-menu button"))).click()
    wait(d).until(EC.element_to_be_clickable(
        (By.XPATH, "//button[contains(.,'Sign out') or contains(.,'Keluar')]"))).click()
    wait(d).until(EC.url_contains("/admin/login"))


def open_user_menu(d):
    wait(d).until(EC.element_to_be_clickable((By.CSS_SELECTOR, ".fi-user-menu button"))).click()


def html_lang(d):
    return d.find_element(By.TAG_NAME, "html").get_attribute("lang")


# ---------------- halaman & elemen ----------------
def page_has_error(d) -> bool:
    src = d.page_source
    return any(x in src for x in ("Server Error", "Whoops", "SQLSTATE", "Stack trace"))


def open_page(d, slug):
    d.get(url(slug))
    wait(d).until(EC.presence_of_element_located((By.CSS_SELECTOR, ".fi-main, main")))


def body_text(d) -> str:
    return d.find_element(By.TAG_NAME, "body").text


def wait_text(d, text, t=None):
    wait(d, t).until(EC.text_to_be_present_in_element((By.TAG_NAME, "body"), text))


def wait_no_text(d, text, t=None):
    wait(d, t).until(lambda x: text not in body_text(x))


def type_into(d, field_id, text):
    el = wait(d).until(EC.visibility_of_element_located((By.ID, field_id)))
    el.clear()
    el.send_keys(text)
    return el


def field_value(d, field_id):
    return wait(d).until(EC.presence_of_element_located((By.ID, field_id))).get_attribute("value")


def set_native_select(d, field_id, value):
    from selenium.webdriver.support.ui import Select
    el = wait(d).until(EC.presence_of_element_located((By.ID, field_id)))
    Select(el).select_by_value(value)


def choose_filament_select(d, field_id, label_text):
    """Select non-native Filament (Choices.js): klik .choices__inner lalu pilih opsi berdasarkan teks."""
    sel = wait(d).until(EC.presence_of_element_located((By.ID, field_id)))
    trigger = d.execute_script(
        "return arguments[0].closest('.choices')?.querySelector('.choices__inner') || arguments[0];",
        sel,
    )
    d.execute_script("arguments[0].scrollIntoView({block:'center'})", trigger)
    try:
        trigger.click()
    except Exception:  # noqa: BLE001
        d.execute_script("arguments[0].click()", trigger)

    xp = f"//*[@role='option'][normalize-space(.)='{label_text}']"

    def find_opt(drv):
        for el in drv.find_elements(By.XPATH, xp):
            try:
                if el.is_displayed():
                    return el
            except Exception:  # noqa: BLE001
                continue
        return False

    opt = wait(d).until(find_opt)
    d.execute_script("arguments[0].scrollIntoView({block:'nearest'})", opt)
    try:
        opt.click()
    except Exception:  # noqa: BLE001
        d.execute_script("arguments[0].click()", opt)


def submit_form(d):
    """Tombol kirim form UTAMA. Nonaktifkan validasi HTML5 browser agar validasi server
    Laravel/Filament tetap berjalan dan merender pesan error di DOM."""
    def find(drv):
        for sel in (".fi-main form button[type='submit']", "main form button[type='submit']",
                    "form#form button[type='submit']"):
            el = first_displayed(drv, sel)
            if el:
                return el
        return False
    btn = wait(d).until(find)
    d.execute_script(
        "document.querySelectorAll('.fi-main form, main form, form#form').forEach(f => f.noValidate = true);"
        "arguments[0].scrollIntoView({block:'center'});",
        btn,
    )
    try:
        btn.click()
    except Exception:  # noqa: BLE001
        d.execute_script("arguments[0].click()", btn)


def click_button_text(d, words, within="//main | //*[contains(@class,'fi-main')]"):
    cond = " or ".join(f"contains(normalize-space(.),'{w}')" for w in words)
    xp = f"({within})//*[self::a or self::button][{cond}]"

    def find_visible(drv):
        for el in drv.find_elements(By.XPATH, xp):
            try:
                if el.is_displayed() and el.is_enabled():
                    return el
            except Exception:  # noqa: BLE001
                continue
        return False

    el = wait(d).until(find_visible)
    d.execute_script("arguments[0].scrollIntoView({block:'center'})", el)
    try:
        el.click()
    except Exception:  # noqa: BLE001
        d.execute_script("arguments[0].click()", el)


def _livewire_set_table(d, prop, value, input_css=""):
    """Set properti Livewire tabel (tableSearch / tableFilters) dan tunggu sampai XHR + DOM selesai."""
    wait(d).until(EC.presence_of_element_located((By.CSS_SELECTOR, ".fi-ta")))
    d.set_script_timeout(TIMEOUT)
    ok = d.execute_async_script(
        """
        const prop = arguments[0];
        const val = arguments[1];
        const inputCss = arguments[2];
        const done = arguments[arguments.length - 1];
        if (inputCss) {
            const inp = document.querySelector(inputCss);
            if (inp) inp.value = val;
        }
        const ta = document.querySelector('.fi-ta');
        const lwEl = (ta && ta.closest('[wire\\\\:id]')) || document.querySelector('[wire\\\\:id]');
        if (window.Livewire && lwEl) {
            const comp = window.Livewire.find(lwEl.getAttribute('wire:id'));
            if (comp && typeof comp.set === 'function') {
                comp.set(prop, val).then(() => done(true)).catch(() => done(false));
                return;
            }
        }
        done(false);
        """,
        prop,
        value,
        input_css,
    )
    time.sleep(0.2)
    return bool(ok)


def search_table(d, text):
    if not _livewire_set_table(d, "tableSearch", text, ".fi-ta-search-field input, input[type='search']"):
        box = wait(d).until(EC.visibility_of_element_located(
            (By.CSS_SELECTOR, ".fi-ta-search-field input, input[type='search']")))
        box.clear()
        box.send_keys(text)
        time.sleep(2.5)


def set_table_filter(d, name, value):
    """Isi filter tabel lewat Livewire dan tunggu sampai tabel selesai dirender ulang."""
    if not _livewire_set_table(d, f"tableFilters.{name}.value", value):
        sel = wait(d).until(EC.presence_of_element_located(
            (By.ID, f"tableFilters.{name}.value")))
        d.execute_script(
            "arguments[0].value = arguments[1];"
            "arguments[0].dispatchEvent(new Event('change', {bubbles: true}));", sel, value)
        time.sleep(2.5)


def row_xpath(text):
    return f"//tr[contains(@class,'fi-ta-row')][contains(normalize-space(.),\"{text}\")]"


def find_row(d, text, t=None):
    return wait(d, t).until(EC.visibility_of_element_located((By.XPATH, row_xpath(text))))


def row_exists(d, text) -> bool:
    return len(d.find_elements(By.XPATH, row_xpath(text))) > 0


def row_count(d, text="") -> int:
    xp = row_xpath(text) if text else "//tr[contains(@class,'fi-ta-row')]"
    return len(d.find_elements(By.XPATH, xp))


def row_text(d, text) -> str:
    return find_row(d, text).text


def wait_row(d, text, t=None):
    return find_row(d, text, t)


def wait_row_gone(d, text, t=None):
    wait(d, t).until(lambda x: not row_exists(x, text))


def _action_xpath(words):
    cond = " or ".join(f"contains(normalize-space(.),'{w}')" for w in words)
    return f".//*[contains(@class,'fi-ta-actions')]//*[self::a or self::button][{cond}]"


def row_has_action(d, text, words) -> bool:
    return len(find_row(d, text).find_elements(By.XPATH, _action_xpath(words))) > 0


def _modal_open(d) -> bool:
    for el in d.find_elements(By.CSS_SELECTOR, ".fi-modal-window"):
        try:
            if el.is_displayed():
                return True
        except Exception:  # noqa: BLE001
            continue
    return False


def click_row_action(d, text, words):
    def _do_click(drv):
        row = drv.find_element(By.XPATH, row_xpath(text))
        if not row.is_displayed():
            return False
        btn = row.find_element(By.XPATH, _action_xpath(words))
        drv.execute_script("arguments[0].scrollIntoView({block:'center'})", btn)
        try:
            btn.click()
        except StaleElementReferenceException:
            return False
        except Exception:  # noqa: BLE001
            drv.execute_script("arguments[0].click()", btn)
        return True

    wait(d).until(_do_click)
    if words in (DELETE_WORDS, VIEW_WORDS):
        wait(d).until(_modal_open)


def confirm_modal(d):
    def find(drv):
        return (first_displayed(drv, ".fi-modal-window button[type='submit']")
                or first_displayed(drv, "[role='dialog'] button[type='submit']"))

    btn = wait(d).until(find)
    time.sleep(0.3)
    try:
        btn.click()
    except Exception:  # noqa: BLE001
        d.execute_script("arguments[0].click()", btn)
    wait(d).until(lambda drv: not _modal_open(drv))


def cancel_modal(d):
    xp = ("//div[contains(@class,'fi-modal-window')]//button[not(@type='submit')]"
          "[contains(normalize-space(.),'Cancel') or contains(normalize-space(.),'Batal')]")

    def find(drv):
        for el in drv.find_elements(By.XPATH, xp):
            try:
                if el.is_displayed() and el.is_enabled():
                    return el
            except Exception:  # noqa: BLE001
                continue
        return False

    btn = wait(d).until(find)
    time.sleep(0.3)
    try:
        btn.click()
    except Exception:  # noqa: BLE001
        d.execute_script("arguments[0].click()", btn)
    wait(d).until(lambda drv: not _modal_open(drv))


def modal_text(d) -> str:
    els = [e for e in d.find_elements(By.CSS_SELECTOR, ".fi-modal-window") if e.is_displayed()]
    return els[0].text if els else ""


def total_records(d) -> int:
    """Jumlah total data tabel dari teks 'Menampilkan 1 sampai 10 dari 25 hasil' (atau hitung baris)."""
    for el in d.find_elements(By.CSS_SELECTOR, ".fi-pagination-overview, .fi-ta-pagination"):
        m = re.search(r"(?:dari|of)\s+([\d.,]+)", el.text)
        if m:
            digits = re.sub(r"\D", "", m.group(1))
            if digits:
                return int(digits)
    return row_count(d)


def has_validation_error(d) -> bool:
    return len(d.find_elements(By.CSS_SELECTOR, ".fi-fo-field-wrp-error-message, [data-validation-error]")) > 0


def create_buttons(d):
    return d.find_elements(By.CSS_SELECTOR, "a[href$='/create']")


# ---------------- data uji ----------------
def create_konten(d, judul, video="https://www.youtube.com/watch?v=abc123",
                  deskripsi="tags: Uji\n\nIsi tutorial dari Selenium."):
    d.get(url("konten/create"))
    type_into(d, "data.judul", judul)
    type_into(d, "data.video", video)
    type_into(d, "data.deskripsi", deskripsi)
    submit_form(d)
    wait(d).until(lambda x: "/create" not in x.current_url)


def delete_konten_if_exists(d, judul):
    """Pembersihan data uji; tidak boleh menggagalkan test."""
    try:
        open_page(d, "konten")
        search_table(d, judul)
        if row_exists(d, judul):
            click_row_action(d, judul, DELETE_WORDS)
            confirm_modal(d)
            wait_row_gone(d, judul)
    except Exception:  # noqa: BLE001
        pass


def create_admin(d, username, password):
    d.get(url("manajemen-admin/create"))
    type_into(d, "data.username", username)
    type_into(d, "data.password", password)
    submit_form(d)


def delete_admin_if_exists(d, username):
    try:
        open_page(d, "manajemen-admin")
        search_table(d, username)
        if row_exists(d, username):
            click_row_action(d, username, DELETE_WORDS)
            confirm_modal(d)
            wait_row_gone(d, username)
    except Exception:  # noqa: BLE001
        pass


def log_total(d, jenis):
    """Total baris Log Aktivitas untuk satu jenis (nilai DB, mis. 'konten_created')."""
    open_page(d, "log-aktivitas")
    set_table_filter(d, "jenis_aktivitas", jenis)
    return total_records(d)