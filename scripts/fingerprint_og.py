"""Publish immutable social cards while keeping the original PNG available."""

import hashlib
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DIRECTORY = "assets/images/og"
URL = b"https://aaradhyadt.github.io/assets/images/og/"
MASTER = re.compile(re.escape(URL) + rb"og-master(?:\.[0-9a-f]{12})?\.png(?=[\"'])")
META = re.compile(rb"""<meta\b(?=[^>]*\b(?:property|name)=["'](?:og|twitter):image["'])[^>]*>""", re.IGNORECASE)


def publish(root: Path = ROOT) -> str:
    """Update only master social tags. Retain previous URLs for cached HTML."""
    folder = root / DIRECTORY
    data = (folder / "og-master.png").read_bytes()
    digest = hashlib.sha256(data).hexdigest()[:12]
    target = folder / f"og-master.{digest}.png"
    url = URL + target.name.encode()
    if target.exists():
        if target.read_bytes() != data:
            raise ValueError(f"Fingerprint conflict at {target}")
    else:
        target.write_bytes(data)
    for page in root.glob("*.html"):
        original = page.read_bytes()
        updated = META.sub(lambda tag: MASTER.sub(url, tag[0]), original)
        if updated != original:
            page.write_bytes(updated)
    return target.name


if __name__ == "__main__":
    print(publish())
