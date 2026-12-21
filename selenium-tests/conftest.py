import html
import json
import os
import re
from datetime import datetime
from pathlib import Path

import pytest
from selenium import webdriver

import jelas


@pytest.hookimpl(tryfirst=True, hookwrapper=True)
def pytest_runtest_makereport(item, call):
    outcome = yield
    rep = outcome.get_result()
    setattr(item, "rep_" + rep.when, rep)


def _new_driver():
    opts = webdriver.ChromeOptions()
    if jelas.HEADLESS:
        opts.add_argument("--headless=new")
    opts.add_argument("--window-size=1440,900")
    d = webdriver.Chrome(options=opts)  # chromedriver diunduh otomatis (Selenium Manager)
    d.implicitly_wait(0)
    jelas.set_locale(d, "id")
    return d


def _screenshot_on_fail(request, d):
    rep = getattr(request.node, "rep_call", None)
    if rep is not None and rep.failed:
        os.makedirs("laporan/screenshot", exist_ok=True)
        d.save_screenshot(f"laporan/screenshot/{request.node.name}.png")


# ---------------------------------------------------------------- sesi
@pytest.fixture(scope="session", autouse=True)
def pemanasan():
    """Memanaskan server (kompilasi Blade/cache pertama kali bisa >10 detik dan membuat test pertama
    gagal) sekaligus mengambil SATU sesi login yang dipakai bersama oleh test lain."""
    jelas.clear_throttle()
    d = _new_driver()
    cookies = []
    try:
        jelas.login_ok(d, t=180)
        jelas.set_locale(d, "id")
        for slug in jelas.HALAMAN:
            try:
                d.set_page_load_timeout(180)
                d.get(jelas.url(slug))
            except Exception:  # noqa: BLE001
                pass
        cookies = d.get_cookies()
    except Exception as e:  # noqa: BLE001
        print(f"\n[pemanasan] gagal login awal: {e}")
    finally:
        d.quit()
    return cookies


@pytest.fixture(scope="session")
def seed():
    """Data uji (pengguna, riwayat, pengaturan, log) lewat php artisan db:seed. Dibersihkan di akhir."""
    data, out = jelas.seed_data()
    if data is None:
        pytest.skip(f"Seeder gagal dijalankan, test yang butuh data dilewati.\n{out}")
    yield data
    jelas.unseed_data()


# ---------------------------------------------------------------- per test
@pytest.fixture()
def driver(request):
    d = _new_driver()
    yield d
    _screenshot_on_fail(request, d)
    d.quit()


@pytest.fixture()
def admin(request, pemanasan):
    """Browser yang SUDAH login memakai sesi bersama (tidak menambah hitungan throttle login).
    Jangan dipakai untuk test yang logout/mengubah sesi: pakai fresh_admin."""
    d = _new_driver()
    if pemanasan:
        d.get(jelas.url("login"))
        for c in pemanasan:
            c = {k: v for k, v in c.items() if k in ("name", "value", "path", "domain", "secure", "httpOnly", "expiry")}
            try:
                d.add_cookie(c)
            except Exception:  # noqa: BLE001
                pass
        d.get(jelas.url())
        if "/admin/login" in d.current_url:  # sesi tidak valid -> login biasa
            jelas.clear_throttle()
            jelas.login_ok(d)
    else:
        jelas.clear_throttle()
        jelas.login_ok(d)
    jelas.set_locale(d, "id")
    d.get(jelas.url())
    yield d
    _screenshot_on_fail(request, d)
    d.quit()


@pytest.fixture()
def fresh_admin(request, pemanasan):
    """Browser dengan login SENDIRI (sesi terpisah) untuk test logout / ganti bahasa / ganti akun."""
    d = _new_driver()
    jelas.clear_throttle()
    jelas.login_ok(d)
    jelas.set_locale(d, "id")
    d.get(jelas.url())
    yield d
    _screenshot_on_fail(request, d)
    d.quit()


# ---------------------------------------------------------------- laporan PDF
@pytest.hookimpl(trylast=True)
def pytest_unconfigure(config):
    report_path = Path(__file__).resolve().parent / "laporan" / "laporan.html"
    if not report_path.exists():
        return

    raw_html = report_path.read_text(encoding="utf-8")
    match = re.search(r'data-jsonblob="([^"]+)"', raw_html)
    if not match:
        return

    data = json.loads(html.unescape(match.group(1)))
    env = data.get("environment", {})
    rows = []
    failed_logs = []

    for items in data.get("tests", {}).values():
        for item in items:
            test_id = item.get("testId", "")
            result = item.get("result", "Unknown")
            duration = item.get("duration", "-")
            log_text = item.get("log", "")

            if "::" in test_id:
                file_part, func_part = test_id.split("::", 1)
            else:
                file_part, func_part = "-", test_id

            modul = file_part.replace(".py", "")
            clean_func = re.sub(r"^test_", "", func_part)
            code_match = re.match(r"^([A-Z]+_\d+)_(.+)$", clean_func)
            if code_match:
                kode = code_match.group(1)
                skenario = code_match.group(2).replace("_", " ").capitalize()
            else:
                kode = "-"
                skenario = clean_func.replace("_", " ").capitalize()

            rows.append(
                {
                    "kode": kode,
                    "modul": modul,
                    "skenario": skenario,
                    "duration": duration,
                    "result": result,
                }
            )

            if result.lower() not in ("passed", "skipped") and log_text:
                failed_logs.append((kode, skenario, result, log_text))

    total = len(rows)
    passed = sum(1 for r in rows if r["result"].lower() == "passed")
    failed = sum(1 for r in rows if r["result"].lower() == "failed")
    errors = sum(1 for r in rows if r["result"].lower() == "error")
    waktu_cetak = datetime.now().strftime("%d %B %Y, %H:%M WIB")

    def _badge(status: str) -> str:
        s = status.lower()
        if s == "passed":
            return '<span class="badge badge-pass">PASSED</span>'
        if s == "failed":
            return '<span class="badge badge-fail">FAILED</span>'
        if s == "error":
            return '<span class="badge badge-err">ERROR</span>'
        return f'<span class="badge badge-skip">{html.escape(status.upper())}</span>'

    table_rows_html = "\n".join(
        f"""
        <tr>
          <td class="col-no">{idx}</td>
          <td class="col-code">{html.escape(r['kode'])}</td>
          <td class="col-mod">{html.escape(r['modul'])}</td>
          <td>{html.escape(r['skenario'])}</td>
          <td class="col-dur">{html.escape(r['duration'])}</td>
          <td class="col-stat">{_badge(r['result'])}</td>
        </tr>
        """
        for idx, r in enumerate(rows, start=1)
    )

    error_section_html = ""
    if failed_logs:
        blocks = "\n".join(
            f"""
            <div class="err-box">
              <div class="err-title">{html.escape(k)} — {html.escape(s)} ({html.escape(res.upper())})</div>
              <pre>{html.escape(lg)}</pre>
            </div>
            """
            for k, s, res, lg in failed_logs
        )
        error_section_html = f"""
        <section class="section">
          <h2>Detail Kegagalan / Error</h2>
          {blocks}
        </section>
        """

    custom_html = f"""<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="utf-8" />
  <title>Laporan Pengujian Otomatis Selenium - JELAS</title>
  <style>
    @page {{ size: A4; margin: 14mm; }}
    * {{ box-sizing: border-box; }}
    body {{
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Arial, sans-serif;
      color: #1e293b;
      background: #f1f5f9;
      margin: 0;
      padding: 24px;
      font-size: 12px;
      line-height: 1.5;
      -webkit-print-color-adjust: exact;
      print-color-adjust: exact;
    }}
    .toolbar {{
      max-width: 960px;
      margin: 0 auto 14px auto;
      display: flex;
      justify-content: space-between;
      align-items: center;
      background: #ffffff;
      border: 1px solid #cbd5e1;
      border-radius: 8px;
      padding: 10px 16px;
    }}
    .toolbar span {{ color: #475569; font-size: 12px; }}
    .btn-export {{
      background: #0f172a;
      color: #ffffff;
      border: none;
      border-radius: 6px;
      padding: 8px 16px;
      font-size: 12px;
      font-weight: 600;
      cursor: pointer;
    }}
    .btn-export:hover {{ background: #1e293b; }}
    .page {{
      max-width: 960px;
      margin: 0 auto;
      background: #ffffff;
      border: 1px solid #e2e8f0;
      border-radius: 10px;
      padding: 28px 32px;
    }}
    .header {{
      border-bottom: 2px solid #0f172a;
      padding-bottom: 14px;
      margin-bottom: 18px;
      display: flex;
      justify-content: space-between;
      align-items: flex-end;
      gap: 16px;
    }}
    .header h1 {{
      margin: 0 0 4px 0;
      font-size: 20px;
      color: #0f172a;
    }}
    .header p {{ margin: 0; color: #475569; font-size: 12px; }}
    .meta {{ text-align: right; color: #475569; font-size: 11px; }}
    .cards {{
      display: grid;
      grid-template-columns: repeat(4, 1fr);
      gap: 12px;
      margin-bottom: 20px;
    }}
    .card {{
      border: 1px solid #e2e8f0;
      border-radius: 8px;
      padding: 12px 14px;
      background: #f8fafc;
    }}
    .card .label {{ font-size: 11px; color: #64748b; text-transform: uppercase; letter-spacing: 0.4px; }}
    .card .value {{ font-size: 22px; font-weight: 700; margin-top: 2px; color: #0f172a; }}
    .card.pass .value {{ color: #15803d; }}
    .card.fail .value {{ color: #b91c1c; }}
    .card.err .value {{ color: #b45309; }}
    .section {{ margin-top: 18px; }}
    .section h2 {{
      font-size: 14px;
      color: #0f172a;
      margin: 0 0 10px 0;
    }}
    table {{
      width: 100%;
      border-collapse: collapse;
      font-size: 11.5px;
    }}
    th {{
      background: #0f172a;
      color: #ffffff;
      text-align: left;
      padding: 8px 10px;
      font-weight: 600;
    }}
    td {{
      padding: 7px 10px;
      border-bottom: 1px solid #e2e8f0;
      vertical-align: top;
    }}
    tr:nth-child(even) td {{ background: #f8fafc; }}
    tr {{ break-inside: avoid; }}
    .col-no {{ width: 36px; text-align: center; color: #64748b; }}
    .col-code {{ width: 82px; font-weight: 600; color: #0f172a; }}
    .col-mod {{ width: 175px; color: #475569; }}
    .col-dur {{ width: 72px; color: #475569; }}
    .col-stat {{ width: 84px; }}
    .badge {{
      display: inline-block;
      padding: 2px 8px;
      border-radius: 999px;
      font-size: 10px;
      font-weight: 700;
    }}
    .badge-pass {{ background: #dcfce7; color: #166534; }}
    .badge-fail {{ background: #fee2e2; color: #991b1b; }}
    .badge-err {{ background: #fef3c7; color: #92400e; }}
    .badge-skip {{ background: #e2e8f0; color: #334155; }}
    .err-box {{
      border: 1px solid #fecaca;
      background: #fef2f2;
      border-radius: 6px;
      padding: 10px 12px;
      margin-bottom: 10px;
      break-inside: avoid;
    }}
    .err-title {{ font-weight: 700; color: #991b1b; margin-bottom: 6px; }}
    .err-box pre {{
      margin: 0;
      white-space: pre-wrap;
      word-break: break-word;
      font-size: 10.5px;
      color: #7f1d1d;
    }}
    @media print {{
      body {{ background: #ffffff; padding: 0; }}
      .no-print {{ display: none !important; }}
      .page {{ border: none; border-radius: 0; padding: 0; max-width: 100%; }}
    }}
  </style>
</head>
<body>
  <div class="toolbar no-print">
    <span>Pratinjau Laporan Pengujian Selenium &bull; Siap cetak ke ukuran A4</span>
    <button class="btn-export" type="button" onclick="window.print()">Export / Simpan PDF</button>
  </div>

  <div class="page">
    <div class="header">
      <div>
        <h1>Laporan Pengujian Otomatis Panel Admin (Selenium)</h1>
        <p>Sistem JELAS &mdash; Pengujian Fungsional End-to-End Web Admin</p>
      </div>
      <div class="meta">
        <div><strong>Waktu Eksekusi:</strong> {html.escape(waktu_cetak)}</div>
        <div><strong>Lingkungan:</strong> Python {html.escape(str(env.get('Python', '-')))} &bull; {html.escape(str(env.get('Platform', '-')))}</div>
      </div>
    </div>

    <div class="cards">
      <div class="card">
        <div class="label">Total Pengujian</div>
        <div class="value">{total}</div>
      </div>
      <div class="card pass">
        <div class="label">Passed</div>
        <div class="value">{passed}</div>
      </div>
      <div class="card fail">
        <div class="label">Failed</div>
        <div class="value">{failed}</div>
      </div>
      <div class="card err">
        <div class="label">Error</div>
        <div class="value">{errors}</div>
      </div>
    </div>

    <section class="section">
      <h2>Rincian Skenario Pengujian</h2>
      <table>
        <thead>
          <tr>
            <th class="col-no">No</th>
            <th class="col-code">Kode</th>
            <th class="col-mod">Modul</th>
            <th>Skenario Pengujian</th>
            <th class="col-dur">Durasi</th>
            <th class="col-stat">Status</th>
          </tr>
        </thead>
        <tbody>
          {table_rows_html}
        </tbody>
      </table>
    </section>

    {error_section_html}
  </div>
</body>
</html>
"""
    report_path.write_text(custom_html, encoding="utf-8")