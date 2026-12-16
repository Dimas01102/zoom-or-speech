"""ADM: CRUD Manajemen Admin + aturan password + login akun baru."""
import pytest

import jelas
from jelas import wait


@pytest.fixture()
def nama_admin(admin):
    nama = jelas.uniq("admin_uji")
    yield nama
    # Bersihkan memakai sesi sendiri supaya tidak mengganggu sesi bersama.
    from conftest import _new_driver
    d = _new_driver()
    try:
        jelas.clear_throttle()
        jelas.login_ok(d)
        jelas.delete_admin_if_exists(d, nama)
        jelas.delete_admin_if_exists(d, nama + "_baru")
    except Exception:  # noqa: BLE001
        pass
    finally:
        d.quit()


def test_ADM_01_tambah_admin_berhasil(admin, nama_admin):
    jelas.create_admin(admin, nama_admin, "password123")
    wait(admin).until(lambda d: "/create" not in d.current_url)
    jelas.open_page(admin, "manajemen-admin")
    jelas.search_table(admin, nama_admin)
    assert jelas.row_exists(admin, nama_admin)


def test_ADM_02_password_minimal_8_karakter(admin, nama_admin):
    jelas.create_admin(admin, nama_admin, "pendek")
    wait(admin).until(lambda d: jelas.has_validation_error(d))
    assert "/create" in admin.current_url


def test_ADM_03_username_tidak_boleh_kembar(admin, nama_admin):
    jelas.create_admin(admin, nama_admin, "password123")
    wait(admin).until(lambda d: "/create" not in d.current_url)
    jelas.create_admin(admin, nama_admin, "password123")
    wait(admin).until(lambda d: jelas.has_validation_error(d))


def test_ADM_04_form_admin_kosong_ditolak(admin):
    admin.get(jelas.url("manajemen-admin/create"))
    jelas.submit_form(admin)
    wait(admin).until(lambda d: jelas.has_validation_error(d))


def test_ADM_05_cari_admin(admin, nama_admin):
    jelas.create_admin(admin, nama_admin, "password123")
    wait(admin).until(lambda d: "/create" not in d.current_url)
    jelas.open_page(admin, "manajemen-admin")
    jelas.search_table(admin, "nama-yang-tidak-ada-xyz")
    assert not jelas.row_exists(admin, nama_admin)
    jelas.search_table(admin, nama_admin)
    assert jelas.row_exists(admin, nama_admin)


def test_ADM_06_ubah_username_admin(admin, nama_admin):
    jelas.create_admin(admin, nama_admin, "password123")
    wait(admin).until(lambda d: "/create" not in d.current_url)
    jelas.open_page(admin, "manajemen-admin")
    jelas.search_table(admin, nama_admin)
    jelas.click_row_action(admin, nama_admin, jelas.EDIT_WORDS)
    assert jelas.field_value(admin, "data.password") == ""  # password tidak pernah ditampilkan
    jelas.type_into(admin, "data.username", nama_admin + "_baru")  # password kosong = tidak diganti
    jelas.submit_form(admin)
    jelas.open_page(admin, "manajemen-admin")
    jelas.search_table(admin, nama_admin + "_baru")
    assert jelas.row_exists(admin, nama_admin + "_baru")


def test_ADM_07_admin_baru_dapat_login(admin, nama_admin):
    jelas.create_admin(admin, nama_admin, "password123")
    wait(admin).until(lambda d: "/create" not in d.current_url)
    from conftest import _new_driver
    d = _new_driver()
    try:
        jelas.clear_throttle()
        jelas.login_ok(d, nama_admin, "password123")
        assert "/admin/login" not in d.current_url
    finally:
        d.quit()


def test_ADM_08_admin_baru_tidak_bisa_login_dengan_password_salah(admin, nama_admin):
    jelas.create_admin(admin, nama_admin, "password123")
    wait(admin).until(lambda d: "/create" not in d.current_url)
    from conftest import _new_driver
    d = _new_driver()
    try:
        jelas.clear_throttle()
        jelas.login(d, nama_admin, "salah-password")
        jelas.wait_text(d, "Login gagal", 40)
    finally:
        d.quit()


def test_ADM_09_batal_hapus_admin_tidak_menghapus(admin, nama_admin):
    jelas.create_admin(admin, nama_admin, "password123")
    wait(admin).until(lambda d: "/create" not in d.current_url)
    jelas.open_page(admin, "manajemen-admin")
    jelas.search_table(admin, nama_admin)
    jelas.click_row_action(admin, nama_admin, jelas.DELETE_WORDS)
    jelas.cancel_modal(admin)
    assert jelas.row_exists(admin, nama_admin)


def test_ADM_10_hapus_admin_berhasil(admin, nama_admin):
    jelas.create_admin(admin, nama_admin, "password123")
    wait(admin).until(lambda d: "/create" not in d.current_url)
    jelas.open_page(admin, "manajemen-admin")
    jelas.search_table(admin, nama_admin)
    jelas.click_row_action(admin, nama_admin, jelas.DELETE_WORDS)
    jelas.confirm_modal(admin)
    jelas.wait_row_gone(admin, nama_admin)


def test_ADM_11_tombol_tambah_admin_ada_di_daftar(admin):
    jelas.open_page(admin, "manajemen-admin")
    assert jelas.create_buttons(admin)
