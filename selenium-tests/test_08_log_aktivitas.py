"""LOG: Log Aktivitas (hanya lihat, filter jenis, hapus). Butuh data seed."""
import jelas
from jelas import wait


def _buka(admin):
    jelas.open_page(admin, "log-aktivitas")


def test_LOG_01_log_seed_tampil(admin, seed):
    _buka(admin)
    assert jelas.row_count(admin, "selenium_hapus") >= 1


def test_LOG_02_label_jenis_aktivitas_diterjemahkan(admin, seed):
    _buka(admin)
    jelas.set_table_filter(admin, "jenis_aktivitas", "error")
    assert jelas.row_exists(admin, "Error")
    jelas.set_table_filter(admin, "jenis_aktivitas", "access_denied")
    assert jelas.row_exists(admin, "Akses Ditolak")


def test_LOG_03_filter_jenis_error_hanya_menampilkan_error(admin, seed):
    _buka(admin)
    jelas.set_table_filter(admin, "jenis_aktivitas", "error")
    assert jelas.row_count(admin) >= 2
    assert jelas.row_count(admin, "Login Berhasil") == 0
    assert jelas.row_count(admin, "selenium_hapus") == 0


def test_LOG_04_log_tidak_bisa_ditambah_atau_diubah(admin, seed):
    _buka(admin)
    assert jelas.create_buttons(admin) == []
    assert not jelas.row_has_action(admin, "selenium_hapus", jelas.EDIT_WORDS)


def test_LOG_05_batal_hapus_log_tidak_menghapus(admin, seed):
    _buka(admin)
    sebelum = jelas.row_count(admin, "selenium_hapus")
    jelas.click_row_action(admin, "selenium_hapus", jelas.DELETE_WORDS)
    jelas.cancel_modal(admin)
    assert jelas.row_count(admin, "selenium_hapus") == sebelum


def test_LOG_06_hapus_satu_log(admin, seed):
    _buka(admin)
    sebelum = jelas.row_count(admin, "selenium_hapus")
    assert sebelum >= 1
    jelas.click_row_action(admin, "selenium_hapus", jelas.DELETE_WORDS)
    jelas.confirm_modal(admin)
    wait(admin).until(lambda d: jelas.row_count(d, "selenium_hapus") == sebelum - 1)


def test_LOG_07_urutan_terbaru_di_atas(admin, seed):
    from selenium.webdriver.common.by import By
    _buka(admin)
    # baris seed 'selenium_hapus' memakai waktu masa depan -> harus ada di baris pertama
    baris = admin.find_elements(By.XPATH, "//tr[contains(@class,'fi-ta-row')]")
    assert baris and "selenium_hapus" in baris[0].text