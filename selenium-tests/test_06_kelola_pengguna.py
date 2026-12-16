"""USR: Manajemen Pengguna (cari, hapus, cascade). Pengguna dibuat oleh aplikasi mobile, bukan admin."""
import jelas


def _buka(admin, kata="Selenium"):
    jelas.open_page(admin, "kelola-user")
    jelas.search_table(admin, kata)


def test_USR_01_pengguna_seed_tampil(admin, seed):
    _buka(admin)
    for nama in ["Selenium Budi", "Selenium Ani", "Selenium Hapus 1"]:
        assert jelas.row_exists(admin, nama), nama


def test_USR_02_cari_berdasarkan_email(admin, seed):
    _buka(admin, "selenium.ani@example.com")
    assert jelas.row_exists(admin, "Selenium Ani")
    assert not jelas.row_exists(admin, "Selenium Budi")


def test_USR_03_cari_berdasarkan_nama(admin, seed):
    _buka(admin, "Selenium Budi")
    assert jelas.row_exists(admin, "Selenium Budi")
    assert not jelas.row_exists(admin, "Selenium Ani")


def test_USR_04_email_ditampilkan_pada_baris(admin, seed):
    _buka(admin, "Selenium Budi")
    assert "selenium.budi@example.com" in jelas.row_text(admin, "Selenium Budi")


def test_USR_05_pengguna_tidak_bisa_ditambah_atau_diubah(admin, seed):
    _buka(admin, "Selenium Budi")
    assert jelas.create_buttons(admin) == []
    assert not jelas.row_has_action(admin, "Selenium Budi", jelas.EDIT_WORDS)
    assert jelas.row_has_action(admin, "Selenium Budi", jelas.DELETE_WORDS)


def test_USR_06_batal_hapus_pengguna_tidak_menghapus(admin, seed):
    _buka(admin, "Selenium Hapus 2")
    jelas.click_row_action(admin, "Selenium Hapus 2", jelas.DELETE_WORDS)
    jelas.cancel_modal(admin)
    assert jelas.row_exists(admin, "Selenium Hapus 2")


def test_USR_07_hapus_pengguna_ikut_menghapus_riwayatnya(admin, seed):
    # riwayat milik 'Selenium Hapus 1' ada sebelum dihapus
    jelas.open_page(admin, "riwayat")
    jelas.search_table(admin, "SELENIUM-HAPUS-1-TEXT")
    assert jelas.row_exists(admin, "SELENIUM-HAPUS-1-TEXT")

    _buka(admin, "Selenium Hapus 1")
    jelas.click_row_action(admin, "Selenium Hapus 1", jelas.DELETE_WORDS)
    jelas.confirm_modal(admin)
    jelas.wait_row_gone(admin, "Selenium Hapus 1")

    # cascade: riwayat ikut hilang
    jelas.open_page(admin, "riwayat")
    jelas.search_table(admin, "SELENIUM-HAPUS-1-TEXT")
    assert not jelas.row_exists(admin, "SELENIUM-HAPUS-1-TEXT")
