"""CRD: Kredensial Layanan (status diisi otomatis oleh ServiceCredentialChecker)."""
import jelas
from jelas import wait

LAYANAN = ["Google ML Kit (OCR)", "Firebase Authentication", "flutter_tts", "Backend API (Laravel)"]


def _buka(admin):
    jelas.open_page(admin, "api-key")
    jelas.wait_text(admin, "Backend API (Laravel)", 60)  # halaman memeriksa layanan saat dibuka


def test_CRD_01_empat_layanan_tampil(admin):
    _buka(admin)
    for nama in LAYANAN:
        assert jelas.row_exists(admin, nama), nama


def test_CRD_02_setiap_layanan_punya_status(admin):
    _buka(admin)
    for nama in LAYANAN:
        t = jelas.row_text(admin, nama).lower()
        assert "aktif" in t or "nonaktif" in t, nama


def test_CRD_03_backend_api_aktif_karena_database_dan_storage_sehat(admin):
    _buka(admin)
    t = jelas.row_text(admin, "Backend API (Laravel)").lower()
    assert "aktif" in t and "nonaktif" not in t


def test_CRD_04_kolom_terakhir_dicek_terisi(admin):
    _buka(admin)
    assert any(ch.isdigit() for ch in jelas.row_text(admin, "Backend API (Laravel)"))


def test_CRD_05_kredensial_tidak_bisa_ditambah_atau_dihapus(admin):
    _buka(admin)
    assert jelas.create_buttons(admin) == []
    assert not jelas.row_has_action(admin, "Backend API (Laravel)", jelas.DELETE_WORDS)
    assert jelas.row_has_action(admin, "Backend API (Laravel)", jelas.EDIT_WORDS)


def test_CRD_06_cari_layanan(admin):
    _buka(admin)
    jelas.search_table(admin, "flutter_tts")
    assert jelas.row_exists(admin, "flutter_tts")
    assert not jelas.row_exists(admin, "Firebase Authentication")


def test_CRD_07_form_ubah_status_tidak_bisa_diedit_manual(admin):
    _buka(admin)
    jelas.click_row_action(admin, "flutter_tts", jelas.EDIT_WORDS)
    status = wait(admin).until(lambda d: d.find_element("id", "data.status"))
    assert status.get_attribute("disabled") is not None
    assert jelas.field_value(admin, "data.nama_layanan") == "flutter_tts"


def test_CRD_08_halaman_tidak_menampilkan_nilai_rahasia(admin):
    _buka(admin)
    teks = jelas.body_text(admin).lower()
    for rahasia in ["private_key", "secret", "bearer ", "sk-"]:
        assert rahasia not in teks
