import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


BACKEND_DIR = Path(__file__).resolve().parents[1]


class RailwayRouteTests(unittest.TestCase):
    def test_install_page_and_latest_apk_are_served_on_direct_navigation(self):
        script = """
import os
from pathlib import Path
from fastapi.testclient import TestClient
from app import main

main._frontend_static_dir = Path(os.environ['TEST_STATIC_DIR'])
with TestClient(main.app) as client:
    page = client.get('/install')
    assert page.status_code == 200, page.text
    assert 'CMRG installer page' in page.text
    info = client.get('/api/install/release')
    assert info.status_code == 200
    assert info.json()['available'] is True
    assert info.json()['filename'] == 'cmrg-latest.apk'
    download = client.get(
        '/install/latest.apk',
        headers={'Range': 'bytes=1-3'},
    )
    assert download.status_code == 206, download.status_code
    assert download.content == b'PKG'
    windows_info = client.get('/api/install/windows-release')
    assert windows_info.status_code == 200
    assert windows_info.json()['available'] is True
    assert windows_info.json()['filename'] == 'cmrg-windows.zip'
    windows_download = client.get('/install/windows.zip')
    assert windows_download.status_code == 200, windows_download.status_code
    assert windows_download.content == b'WINDOWS'
    assert windows_download.headers['content-type'].startswith('application/zip')
    (Path(os.environ['UPLOAD_DIR']).parent / 'releases' / 'cmrg-windows.zip').unlink()
    assert client.get('/api/install/windows-release').json()['available'] is False
    assert client.get('/install/windows.zip').status_code == 404
"""
        with tempfile.TemporaryDirectory(prefix="cmrg-railway-routes-") as directory:
            root = Path(directory)
            static_dir = root / "static"
            static_dir.mkdir()
            (static_dir / "index.html").write_text(
                "<html>CMRG installer page</html>",
                encoding="utf-8",
            )
            media_dir = root / "media"
            releases_dir = root / "releases"
            releases_dir.mkdir()
            (releases_dir / "cmrg-latest.apk").write_bytes(b"APKGDATA")
            (releases_dir / "cmrg-windows.zip").write_bytes(b"WINDOWS")
            environment = os.environ.copy()
            environment.update({
                "DATABASE_URL": "sqlite:///" + (root / "routes.sqlite").as_posix(),
                "DATA_DIR": str(root / "data"),
                "UPLOAD_DIR": str(media_dir),
                "ENVIRONMENT": "development",
                "TEST_STATIC_DIR": str(static_dir),
                "PYTHONPATH": str(BACKEND_DIR),
            })
            result = subprocess.run(
                [sys.executable, "-c", script],
                cwd=BACKEND_DIR,
                env=environment,
                capture_output=True,
                text=True,
                check=False,
            )
        self.assertEqual(result.returncode, 0, result.stderr)


if __name__ == "__main__":
    unittest.main()
