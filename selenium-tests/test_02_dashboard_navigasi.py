"""DSH: dashboard (statistik & grafik), navigasi sidebar, halaman read-only."""
import re

import pytest
from selenium.webdriver.common.by import By
from selenium.webdriver.support import expected_conditions as EC

import jelas
from jelas import wait


def test_DSH_01_dashboard_menampilkan_widget(admin):
    wait(admin).until(EC.presence_of_element_located(
        (By.CSS_SELECTOR, ".fi-wi-stats-overview, .fi-wi-chart")))


def test_DSH_02_label_statistik_lengkap(admin):
    for label in ["Total Pengguna", "Total Pemindaian", "Pemindaian Zoom", "Pemindaian Suara",
                  "Total Konten", "Log Aktivitas"]:
        jelas.wait_text(admin, label)


def test_DSH_03_nilai_statistik_berupa_angka(admin):
    jelas.wait_text(admin, "Total Pengguna")
    nilai = admin.find_elements(By.CSS_SELECTOR, ".fi-wi-stats-overview-stat-value")
    assert len(nilai) == 6
    for n in nilai:
        assert re.fullmatch(r"[\d.,]+", n.text.strip()), n.text


def test_DSH_04_total_pemindaian_sama_dengan_zoom_ditambah_suara(admin):
    jelas.wait_text(admin, "Total Pemindaian")
    v = [int(re.sub(r"\D", "", e.text) or 0) for e in
         admin.find_elements(By.CSS_SELECTOR, ".fi-wi-stats-overview-stat-value")]
    total, zoom, suara = v[1], v[2], v[3]
    assert total == zoom + suara


def test_DSH_05_grafik_pemindaian_7_hari_tampil(admin):
    jelas.wait_text(admin, "Pemindaian 7 Hari Terakhir")
    wait(admin).until(EC.presence_of_element_located((By.CSS_SELECTOR, ".fi-wi-chart canvas")))


def test_DSH_06_statistik_pengguna_bertambah_setelah_seed(admin, seed):
    admin.get(jelas.url())
    jelas.wait_text(admin, "Total Pengguna")
    total = int(re.sub(r"\D", "", admin.find_elements(By.CSS_SELECTOR, ".fi-wi-stats-overview-stat-value")[0].text))
    assert total >= 5  # seeder membuat >= 5 pengguna


@pytest.mark.parametrize("slug,judul", list(jelas.HALAMAN.items()))
def test_DSH_07_semua_halaman_menu_dapat_dibuka_tanpa_error(admin, slug, judul):
    jelas.open_page(admin, slug)
    assert slug in admin.current_url
    assert not jelas.page_has_error(admin)
    jelas.wait_text(admin, judul)


@pytest.mark.parametrize("slug", ["riwayat", "log-aktivitas", "kelola-user", "pengaturan-user",
                                  "konten", "manajemen-admin", "api-key"])
def test_DSH_08_halaman_daftar_menampilkan_tabel(admin, slug):
    jelas.open_page(admin, slug)
    wait(admin).until(EC.presence_of_element_located((By.CSS_SELECTOR, ".fi-ta, table")))


@pytest.mark.parametrize("slug", jelas.TANPA_TAMBAH)
def test_DSH_09_tombol_tambah_tidak_ada_di_halaman_read_only(admin, slug):
    jelas.open_page(admin, slug)
    assert jelas.create_buttons(admin) == []


@pytest.mark.parametrize("slug", jelas.TANPA_TAMBAH)
def test_DSH_10_url_tambah_langsung_menghasilkan_404(admin, slug):
    admin.get(jelas.url(f"{slug}/create"))
    assert "404" in admin.title or "Not Found" in admin.page_source or "tidak ditemukan" in admin.page_source.lower()


def test_DSH_11_sidebar_memuat_semua_resource(admin):
    for slug in jelas.HALAMAN:
        assert admin.find_elements(By.CSS_SELECTOR, f"a[href$='/admin/{slug}']"), f"menu {slug} tidak ada"


def test_DSH_12_sidebar_dikelompokkan(admin):
    for grup in ["Pemantauan", "Pengguna", "Sistem"]:
        jelas.wait_text(admin, grup)


def test_DSH_13_klik_menu_membuka_halaman(admin):
    jelas.click_button_text(admin, ["Konten Tutorial"], within="//aside | //nav")
    wait(admin).until(EC.url_contains("/admin/konten"))


def test_DSH_14_menu_pengguna_memuat_nama_admin(admin):
    assert admin.find_elements(By.CSS_SELECTOR, ".fi-user-menu")
