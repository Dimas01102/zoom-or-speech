"""AUTH: login, logout, proteksi halaman, dan pencatatan aktivitas login/logout."""
import pytest
from selenium.webdriver.common.by import By
from selenium.webdriver.support import expected_conditions as EC

import jelas
from jelas import wait


@pytest.fixture(autouse=True)
def reset_throttle():
    jelas.clear_throttle()  # Filament membatasi 5 percobaan login/menit


def test_AUTH_01_halaman_login_menampilkan_form(driver):
    driver.get(jelas.url("login"))
    user = wait(driver).until(EC.visibility_of_element_located((By.ID, "data.username")))
    assert user.get_attribute("placeholder") == "Masukkan username Anda"
    pwd = driver.find_element(By.ID, "data.password")
    assert pwd.get_attribute("type") == "password"
    assert pwd.get_attribute("placeholder") == "Masukkan password Anda"


def test_AUTH_02_login_berhasil(driver):
    jelas.login(driver)
    wait(driver, 60).until(lambda d: "/admin/login" not in d.current_url)
    assert driver.current_url.rstrip("/").endswith("/admin")


def test_AUTH_03_login_password_salah(driver):
    jelas.login(driver, pwd="salah-total")
    jelas.wait_text(driver, "Login gagal", 40)
    assert "/admin/login" in driver.current_url


def test_AUTH_04_login_username_tidak_terdaftar(driver):
    jelas.login(driver, user="tidak_ada_xyz", pwd="apa-saja")
    jelas.wait_text(driver, "Login gagal", 40)


@pytest.mark.parametrize("payload", ["' OR '1'='1", "admin' --", "\" OR \"\"=\""])
def test_AUTH_05_login_sql_injection_ditolak(driver, payload):
    jelas.login(driver, user=payload, pwd=payload)
    jelas.wait_text(driver, "Login gagal", 40)
    assert "/admin/login" in driver.current_url


def test_AUTH_06_username_dan_password_wajib_diisi(driver):
    driver.get(jelas.url("login"))
    wait(driver).until(EC.visibility_of_element_located((By.ID, "data.username")))
    wait(driver).until(lambda d: jelas.first_displayed(d, "form button[type='submit']")).click()
    assert "/admin/login" in driver.current_url


@pytest.mark.parametrize("slug", list(jelas.HALAMAN))
def test_AUTH_07_halaman_admin_butuh_login(driver, slug):
    driver.get(jelas.url(slug))
    wait(driver).until(EC.url_contains("/admin/login"))


def test_AUTH_08_root_diarahkan_ke_admin(driver):
    driver.get(jelas.BASE_URL + "/")
    wait(driver).until(EC.url_contains("/admin"))


def test_AUTH_09_logout_kembali_ke_login(fresh_admin):
    jelas.logout(fresh_admin)
    assert "/admin/login" in fresh_admin.current_url


def test_AUTH_10_setelah_logout_halaman_admin_tidak_bisa_dibuka(fresh_admin):
    jelas.logout(fresh_admin)
    fresh_admin.get(jelas.url("konten"))
    wait(fresh_admin).until(EC.url_contains("/admin/login"))
    fresh_admin.back()
    fresh_admin.get(jelas.url())
    wait(fresh_admin).until(EC.url_contains("/admin/login"))


def test_AUTH_11_login_dan_logout_tercatat_di_log_aktivitas(fresh_admin):
    sebelum_login = jelas.log_total(fresh_admin, "login_success")
    sebelum_logout = jelas.log_total(fresh_admin, "logout")
    jelas.logout(fresh_admin)
    jelas.clear_throttle()
    jelas.login_ok(fresh_admin)
    assert jelas.log_total(fresh_admin, "login_success") == sebelum_login + 1
    assert jelas.log_total(fresh_admin, "logout") == sebelum_logout + 1


def test_AUTH_12_login_gagal_tercatat_di_log_aktivitas(fresh_admin):
    sebelum = jelas.log_total(fresh_admin, "login_failed")
    fresh_admin.delete_all_cookies()
    jelas.set_locale(fresh_admin, "id")
    jelas.login(fresh_admin, pwd="salah-total")
    jelas.wait_text(fresh_admin, "Login gagal", 40)
    jelas.clear_throttle()
    fresh_admin.delete_all_cookies()
    jelas.set_locale(fresh_admin, "id")
    jelas.login_ok(fresh_admin)
    assert jelas.log_total(fresh_admin, "login_failed") == sebelum + 1
