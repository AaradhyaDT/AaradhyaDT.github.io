import hashlib
import runpy
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DIRECTORY = "assets/images/og"
URL = b"https://aaradhyadt.github.io/assets/images/og/"
publish = runpy.run_path(str(ROOT / "scripts/fingerprint_og.py"))["publish"]


def test_versioning(tmp_path):
    folder = tmp_path / DIRECTORY
    folder.mkdir(parents=True)
    master = folder / "og-master.png"
    master.write_bytes(b"first")
    page = tmp_path / "index.html"
    page.write_bytes(b'<meta property="og:image" content="' + URL + b'og-master.png">')
    first = publish(tmp_path)
    assert publish(tmp_path) == first
    master.write_bytes(b"second")
    second = publish(tmp_path)
    assert first != second
    assert (folder / first).read_bytes() == b"first"
    assert (folder / second).read_bytes() == b"second"
    assert second.encode() in page.read_bytes()


def test_published_cards():
    folder = ROOT / DIRECTORY
    data = (folder / "og-master.png").read_bytes()
    name = f"og-master.{hashlib.sha256(data).hexdigest()[:12]}.png"
    assert (folder / name).read_bytes() == data
    for page in ROOT.glob("*.html"):
        html = page.read_bytes()
        if URL + b"og-master" in html or page.name == "index.html":
            assert html.count(URL + name.encode()) == 2, page
