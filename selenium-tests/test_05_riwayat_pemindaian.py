"""RWY: Riwayat Pemindaian (hanya dipantau: cari, filter, lihat detail). Butuh data seed."""
import jelas
from jelas import wait


def _buka(admin, kata="Selenium"):
    jelas.open_page(admin, "riwayat")
    jelas.search_table(admin, kata)


def test_RWY_01_riwayat_seed_tampil(admin, seed):
    _buka(admin)
    for teks in ["SELENIUM-RIWAYAT-ZOOM-BUDI", "SELENIUM-RIWAYAT-TTS-BUDI", "SELENIUM-RIWAYAT-TTS-ANI"]:
        assert jelas.row_exists(admin, teks), teks


def test_RWY_02_cari_berdasarkan_nama_pengguna(admin, seed):
    _buka(admin, "Selenium Ani")
    assert jelas.row_exists(admin, "SELENIUM-RIWAYAT-TTS-ANI")
    assert not jelas.row_exists(admin, "SELENIUM-RIWAYAT-ZOOM-BUDI")


def test_RWY_03_cari_berdasarkan_teks_hasil(admin, seed):
    _buka(admin, "SELENIUM-RIWAYAT-GAMBAR")
    assert jelas.row_exists(admin, "SELENIUM-RIWAYAT-GAMBAR")
    assert not jelas.row_exists(admin, "SELENIUM-RIWAYAT-TTS-ANI")


def test_RWY_04_filter_tipe_zoom(admin, seed):
    _buka(admin)
    jelas.set_table_filter(admin, "type", "zoom")
    assert jelas.row_exists(admin, "SELENIUM-RIWAYAT-ZOOM-BUDI")
    assert not jelas.row_exists(admin, "SELENIUM-RIWAYAT-TTS-BUDI")


def test_RWY_05_filter_tipe_suara(admin, seed):
    _buka(admin)
    jelas.set_table_filter(admin, "type", "tts")
    assert jelas.row_exists(admin, "SELENIUM-RIWAYAT-TTS-BUDI")
    assert not jelas.row_exists(admin, "SELENIUM-RIWAYAT-ZOOM-BUDI")


def test_RWY_06_badge_tipe_sesuai(admin, seed):
    _buka(admin, "SELENIUM-RIWAYAT-ZOOM-BUDI")
    assert "Zoom" in jelas.row_text(admin, "SELENIUM-RIWAYAT-ZOOM-BUDI")
    _buka(admin, "SELENIUM-RIWAYAT-TTS-BUDI")
    assert "Suara" in jelas.row_text(admin, "SELENIUM-RIWAYAT-TTS-BUDI")


def test_RWY_07_lihat_detail_riwayat(admin, seed):
    _buka(admin, "SELENIUM-RIWAYAT-ZOOM-BUDI")
    jelas.click_row_action(admin, "SELENIUM-RIWAYAT-ZOOM-BUDI", jelas.VIEW_WORDS)
    wait(admin).until(lambda d: "Informasi Pemindaian" in jelas.modal_text(d))
    teks = jelas.modal_text(admin)
    assert "Selenium Budi" in teks
    assert "selenium.budi@example.com" in teks
    assert "SELENIUM-RIWAYAT-ZOOM-BUDI" in teks
    assert "Hasil Pemindaian" in teks


def test_RWY_08_detail_riwayat_dengan_gambar_menampilkan_bagian_gambar(admin, seed):
    _buka(admin, "SELENIUM-RIWAYAT-GAMBAR")
    jelas.click_row_action(admin, "SELENIUM-RIWAYAT-GAMBAR", jelas.VIEW_WORDS)
    wait(admin).until(lambda d: "Gambar Hasil Scan" in jelas.modal_text(d))


def test_RWY_09_detail_riwayat_tanpa_gambar_tidak_menampilkan_gambar(admin, seed):
    _buka(admin, "SELENIUM-RIWAYAT-TTS-ANI")
    jelas.click_row_action(admin, "SELENIUM-RIWAYAT-TTS-ANI", jelas.VIEW_WORDS)
    wait(admin).until(lambda d: "Informasi Pemindaian" in jelas.modal_text(d))
    assert "Gambar Hasil Scan" not in jelas.modal_text(admin)


def test_RWY_10_riwayat_tidak_bisa_diubah_atau_dihapus(admin, seed):
    _buka(admin, "SELENIUM-RIWAYAT-ZOOM-BUDI")
    assert not jelas.row_has_action(admin, "SELENIUM-RIWAYAT-ZOOM-BUDI", jelas.EDIT_WORDS)
    assert not jelas.row_has_action(admin, "SELENIUM-RIWAYAT-ZOOM-BUDI", jelas.DELETE_WORDS)
    assert jelas.create_buttons(admin) == []


def test_RWY_11_pencarian_tanpa_hasil_menampilkan_keadaan_kosong(admin, seed):
    _buka(admin, "kata-yang-pasti-tidak-ada-xyz-123")
    jelas.wait_text(admin, "Belum ada riwayat pemindaian")
