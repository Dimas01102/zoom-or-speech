"""KON: CRUD Konten Tutorial + validasi + keamanan input (XSS)."""
import pytest
from selenium.webdriver.common.by import By

import jelas
from jelas import wait


@pytest.fixture()
def judul_uji(admin):
    judul = jelas.uniq("Tutorial Selenium")
    yield judul
    for j in (judul, judul + " (diedit)"):
        jelas.delete_konten_if_exists(admin, j)


def test_KON_01_tambah_konten_berhasil(admin, judul_uji):
    jelas.create_konten(admin, judul_uji)
    jelas.open_page(admin, "konten")
    jelas.search_table(admin, judul_uji)
    assert jelas.row_exists(admin, judul_uji)


def test_KON_02_kolom_diperbarui_oleh_berisi_admin_pembuat(admin, judul_uji):
    jelas.create_konten(admin, judul_uji)
    jelas.open_page(admin, "konten")
    jelas.search_table(admin, judul_uji)
    assert jelas.ADMIN_USER in jelas.row_text(admin, judul_uji)


def test_KON_03_cari_konten_di_tabel(admin, judul_uji):
    jelas.create_konten(admin, judul_uji)
    jelas.open_page(admin, "konten")
    jelas.search_table(admin, "judul-yang-pasti-tidak-ada-xyz")
    assert not jelas.row_exists(admin, judul_uji)
    jelas.search_table(admin, judul_uji)
    assert jelas.row_exists(admin, judul_uji)


def test_KON_04_form_ubah_terisi_data_lama(admin, judul_uji):
    jelas.create_konten(admin, judul_uji, video="https://youtu.be/xyz987")
    jelas.open_page(admin, "konten")
    jelas.search_table(admin, judul_uji)
    jelas.click_row_action(admin, judul_uji, jelas.EDIT_WORDS)
    assert jelas.field_value(admin, "data.judul") == judul_uji
    assert jelas.field_value(admin, "data.video") == "https://youtu.be/xyz987"


def test_KON_05_ubah_konten_berhasil(admin, judul_uji):
    jelas.create_konten(admin, judul_uji)
    jelas.open_page(admin, "konten")
    jelas.search_table(admin, judul_uji)
    jelas.click_row_action(admin, judul_uji, jelas.EDIT_WORDS)
    jelas.type_into(admin, "data.judul", judul_uji + " (diedit)")
    jelas.submit_form(admin)

    jelas.open_page(admin, "konten")
    jelas.search_table(admin, judul_uji + " (diedit)")
    assert jelas.row_exists(admin, judul_uji + " (diedit)")


def test_KON_06_hapus_konten_berhasil(admin, judul_uji):
    jelas.create_konten(admin, judul_uji)
    jelas.open_page(admin, "konten")
    jelas.search_table(admin, judul_uji)
    jelas.click_row_action(admin, judul_uji, jelas.DELETE_WORDS)
    jelas.confirm_modal(admin)
    jelas.wait_row_gone(admin, judul_uji)


def test_KON_07_batal_hapus_konten_tidak_menghapus(admin, judul_uji):
    jelas.create_konten(admin, judul_uji)
    jelas.open_page(admin, "konten")
    jelas.search_table(admin, judul_uji)
    jelas.click_row_action(admin, judul_uji, jelas.DELETE_WORDS)
    jelas.cancel_modal(admin)
    assert jelas.row_exists(admin, judul_uji)


def test_KON_08_validasi_form_kosong(admin):
    admin.get(jelas.url("konten/create"))
    jelas.submit_form(admin)
    wait(admin).until(lambda d: jelas.has_validation_error(d))
    assert "/create" in admin.current_url


def test_KON_09_link_video_harus_url_valid(admin):
    admin.get(jelas.url("konten/create"))
    jelas.type_into(admin, "data.judul", "Judul")
    jelas.type_into(admin, "data.video", "bukan-url")
    jelas.type_into(admin, "data.deskripsi", "isi")
    jelas.submit_form(admin)
    wait(admin).until(lambda d: jelas.has_validation_error(d))
    assert "/create" in admin.current_url


def test_KON_10_judul_maksimal_255_karakter(admin):
    admin.get(jelas.url("konten/create"))
    jelas.type_into(admin, "data.judul", "x" * 300)
    jelas.type_into(admin, "data.video", "https://youtu.be/abc")
    jelas.type_into(admin, "data.deskripsi", "isi")
    jelas.submit_form(admin)
    wait(admin).until(lambda d: jelas.has_validation_error(d) or "/create" in d.current_url)
    assert "/create" in admin.current_url


def test_KON_11_tombol_simpan_dan_buat_lagi(admin, judul_uji):
    admin.get(jelas.url("konten/create"))
    jelas.type_into(admin, "data.judul", judul_uji)
    jelas.type_into(admin, "data.video", "https://youtu.be/abc")
    jelas.type_into(admin, "data.deskripsi", "isi")
    jelas.click_button_text(admin, ["Buat Lagi", "another"])
    jelas.wait_text(admin, "Konten")  # tetap di halaman tambah
    wait(admin).until(lambda d: jelas.field_value(d, "data.judul") == "")
    assert "/create" in admin.current_url


def test_KON_12_tombol_batal_kembali_ke_daftar(admin):
    jelas.open_page(admin, "konten")
    admin.get(jelas.url("konten/create"))
    jelas.click_button_text(admin, ["Batal", "Cancel"])
    wait(admin).until(lambda d: d.current_url.rstrip("/").endswith("/admin/konten"))


def test_KON_13_panduan_format_isi_tutorial_tampil(admin):
    admin.get(jelas.url("konten/create"))
    jelas.wait_text(admin, "tags: Panduan Dasar")


def test_KON_14_link_video_pada_tabel_membuka_tab_baru(admin, judul_uji):
    jelas.create_konten(admin, judul_uji, video="https://youtu.be/linkuji")
    jelas.open_page(admin, "konten")
    jelas.search_table(admin, judul_uji)
    a = jelas.find_row(admin, judul_uji).find_element(By.CSS_SELECTOR, "a[href*='youtu']")
    assert a.get_attribute("target") == "_blank"


def test_KON_15_input_html_ditampilkan_sebagai_teks_bukan_dieksekusi(admin):
    xss = "<script>window.__xss=1</script><b>tebal</b>"
    judul = jelas.uniq("XSS") + xss
    try:
        jelas.create_konten(admin, judul)
        jelas.open_page(admin, "konten")
        assert admin.execute_script("return window.__xss") is None  # skrip tidak jalan
        assert "<script>window.__xss=1</script>" not in admin.page_source  # tampil ter-escape
    finally:
        jelas.delete_konten_if_exists(admin, judul)


def test_KON_16_tambah_ubah_hapus_konten_tercatat_di_log(admin, judul_uji):
    c0 = jelas.log_total(admin, "konten_created")
    u0 = jelas.log_total(admin, "konten_updated")
    d0 = jelas.log_total(admin, "konten_deleted")

    jelas.create_konten(admin, judul_uji)
    jelas.open_page(admin, "konten")
    jelas.search_table(admin, judul_uji)
    jelas.click_row_action(admin, judul_uji, jelas.EDIT_WORDS)
    jelas.type_into(admin, "data.judul", judul_uji + " (diedit)")
    jelas.submit_form(admin)
    jelas.open_page(admin, "konten")
    jelas.search_table(admin, judul_uji + " (diedit)")
    jelas.click_row_action(admin, judul_uji + " (diedit)", jelas.DELETE_WORDS)
    jelas.confirm_modal(admin)
    jelas.wait_row_gone(admin, judul_uji + " (diedit)")

    assert jelas.log_total(admin, "konten_created") == c0 + 1
    assert jelas.log_total(admin, "konten_updated") == u0 + 1
    assert jelas.log_total(admin, "konten_deleted") == d0 + 1
