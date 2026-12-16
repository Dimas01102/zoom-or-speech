"""SET: Pengaturan Pengguna (bahasa & kecepatan suara per pengguna): cari, filter, ubah, hapus."""
import jelas
from jelas import wait


def _buka(admin, kata="Selenium"):
    jelas.open_page(admin, "pengaturan-user")
    jelas.search_table(admin, kata)


def test_SET_01_pengaturan_seed_tampil_dengan_label_benar(admin, seed):
    _buka(admin, "Selenium Budi")
    teks = jelas.row_text(admin, "Selenium Budi")
    assert "Indonesia" in teks and "1x" in teks
    _buka(admin, "Selenium Ani")
    teks = jelas.row_text(admin, "Selenium Ani")
    assert "Inggris" in teks and "2x" in teks


def test_SET_02_cari_berdasarkan_nama_pengguna(admin, seed):
    _buka(admin, "Selenium Ani")
    assert jelas.row_exists(admin, "Selenium Ani")
    assert not jelas.row_exists(admin, "Selenium Budi")


def test_SET_03_filter_bahasa_inggris(admin, seed):
    _buka(admin)
    jelas.set_table_filter(admin, "bahasa", "en")
    assert jelas.row_exists(admin, "Selenium Ani")
    assert not jelas.row_exists(admin, "Selenium Budi")


def test_SET_04_filter_bahasa_indonesia(admin, seed):
    _buka(admin)
    jelas.set_table_filter(admin, "bahasa", "id")
    assert jelas.row_exists(admin, "Selenium Budi")
    assert not jelas.row_exists(admin, "Selenium Ani")


def test_SET_05_form_ubah_terisi_nilai_saat_ini(admin, seed):
    _buka(admin, "Selenium Ani")
    jelas.click_row_action(admin, "Selenium Ani", jelas.EDIT_WORDS)
    assert jelas.field_value(admin, "data.bahasa") == "en"
    jelas.wait_text(admin, "2x")


def test_SET_06_ubah_bahasa_dan_kecepatan_lalu_kembalikan(admin, seed):
    _buka(admin, "Selenium Budi")
    jelas.click_row_action(admin, "Selenium Budi", jelas.EDIT_WORDS)
    jelas.set_native_select(admin, "data.bahasa", "en")
    jelas.choose_filament_select(admin, "data.kecepatan_suara", "1.5x")
    jelas.submit_form(admin)
    wait(admin).until(lambda d: "/edit" not in d.current_url)

    _buka(admin, "Selenium Budi")
    teks = jelas.row_text(admin, "Selenium Budi")
    assert "Inggris" in teks and "1.5x" in teks

    # kembalikan ke semula supaya test lain tidak terpengaruh
    jelas.click_row_action(admin, "Selenium Budi", jelas.EDIT_WORDS)
    jelas.set_native_select(admin, "data.bahasa", "id")
    jelas.choose_filament_select(admin, "data.kecepatan_suara", "1x")
    jelas.submit_form(admin)
    wait(admin).until(lambda d: "/edit" not in d.current_url)


def test_SET_07_pengaturan_tidak_bisa_ditambah(admin, seed):
    _buka(admin, "Selenium Budi")
    assert jelas.create_buttons(admin) == []


def test_SET_08_batal_hapus_pengaturan_tidak_menghapus(admin, seed):
    _buka(admin, "Selenium SetHapus")
    jelas.click_row_action(admin, "Selenium SetHapus", jelas.DELETE_WORDS)
    jelas.cancel_modal(admin)
    assert jelas.row_exists(admin, "Selenium SetHapus")


def test_SET_09_hapus_pengaturan_pengguna(admin, seed):
    _buka(admin, "Selenium SetHapus")
    jelas.click_row_action(admin, "Selenium SetHapus", jelas.DELETE_WORDS)
    jelas.confirm_modal(admin)
    jelas.wait_row_gone(admin, "Selenium SetHapus")
