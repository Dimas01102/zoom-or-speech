"""LNG: pengalih bahasa panel admin (Indonesia <-> Inggris) lewat menu pengguna."""
import pytest
from selenium.webdriver.common.by import By

import jelas
from jelas import wait


def _klik_menu_bahasa(d, label):
    jelas.open_user_menu(d)
    wait(d).until(lambda x: jelas.first_displayed(x, "a[href*='/admin/locale/']"))
    link = [e for e in d.find_elements(By.CSS_SELECTOR, "a[href*='/admin/locale/']") if label in e.text]
    assert link, f"menu bahasa '{label}' tidak ada"
    link[0].click()


def test_LNG_01_menu_menawarkan_bahasa_lawan(fresh_admin):
    jelas.open_user_menu(fresh_admin)
    wait(fresh_admin).until(lambda x: jelas.first_displayed(x, "a[href*='/admin/locale/en']"))


def test_LNG_02_ganti_ke_english_lewat_menu(fresh_admin):
    _klik_menu_bahasa(fresh_admin, "English")
    wait(fresh_admin).until(lambda d: jelas.html_lang(d) == "en")


def test_LNG_03_label_dashboard_menjadi_english(fresh_admin):
    fresh_admin.get(f"{jelas.BASE_URL}/admin/locale/en")
    fresh_admin.get(jelas.url())
    jelas.wait_text(fresh_admin, "Total Users")
    jelas.wait_text(fresh_admin, "Total Scans")


def test_LNG_04_menu_sidebar_diterjemahkan(fresh_admin):
    fresh_admin.get(f"{jelas.BASE_URL}/admin/locale/en")
    jelas.open_page(fresh_admin, "riwayat")
    jelas.wait_text(fresh_admin, "Scan History")
    jelas.wait_text(fresh_admin, "Monitoring")


def test_LNG_05_kembali_ke_indonesia_lewat_menu(fresh_admin):
    fresh_admin.get(f"{jelas.BASE_URL}/admin/locale/en")
    fresh_admin.get(jelas.url())
    _klik_menu_bahasa(fresh_admin, "Bahasa Indonesia")
    wait(fresh_admin).until(lambda d: jelas.html_lang(d) == "id")


def test_LNG_06_pilihan_bahasa_bertahan_setelah_logout_dan_login(fresh_admin):
    fresh_admin.get(f"{jelas.BASE_URL}/admin/locale/en")
    fresh_admin.get(jelas.url())
    jelas.logout(fresh_admin)
    assert jelas.html_lang(fresh_admin) == "en"  # cookie app_locale
    jelas.clear_throttle()
    jelas.login_ok(fresh_admin)
    assert jelas.html_lang(fresh_admin) == "en"


def test_LNG_07_halaman_login_mengikuti_bahasa_pilihan(driver):
    driver.get(f"{jelas.BASE_URL}/admin/locale/en")
    driver.get(jelas.url("login"))
    ph = wait(driver).until(lambda d: d.find_element(By.ID, "data.username")).get_attribute("placeholder")
    assert ph == "Enter your username"


def test_LNG_08_notifikasi_login_gagal_diterjemahkan(driver):
    jelas.clear_throttle()
    driver.get(f"{jelas.BASE_URL}/admin/locale/en")
    jelas.login(driver, pwd="salah-total")
    jelas.wait_text(driver, "Login failed", 40)


@pytest.mark.parametrize("kode", ["fr", "xx", "%3Cscript%3E"])
def test_LNG_09_kode_bahasa_tidak_dikenal_ditolak(driver, kode):
    driver.get(f"{jelas.BASE_URL}/admin/locale/{kode}")
    assert "404" in driver.title or "Not Found" in driver.page_source or "tidak ditemukan" in driver.page_source.lower()


def test_LNG_10_kembali_ke_indonesia_setelah_test(fresh_admin):
    fresh_admin.get(f"{jelas.BASE_URL}/admin/locale/id")
    fresh_admin.get(jelas.url())
    assert jelas.html_lang(fresh_admin) == "id"
