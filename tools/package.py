"""Reproducible release ZIP with the single addon folder at its root."""
from pathlib import Path
import re
import zipfile

from check import audit

audit()
root = Path("Zuber")
version = re.search(r"## Version: ([\d.]+)", (root / "Zuber.toc").read_text()).group(1)
filename = f"Zuber-{version}.zip"
# Path ordering and ZIP creator metadata differ on Windows and Linux.
paths = sorted(root.rglob("*"), key=lambda path: path.as_posix().casefold())
payload = {f.as_posix(): f.read_bytes() for f in paths if f.is_file()}
assert len({name.casefold() for name in payload}) == len(payload), "Case-insensitive filename collision"
with zipfile.ZipFile(filename, "w") as release:
    for name, data in payload.items():
        entry = zipfile.ZipInfo(name)
        entry.create_system = 0
        entry.external_attr = 0o100644 << 16
        release.writestr(entry, data, compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
with zipfile.ZipFile(filename) as release:
    assert release.testzip() is None
    assert set(release.namelist()) == set(payload)
    assert all(release.read(name) == data for name, data in payload.items())
print(f"Verified {filename} ({len(payload)} files).")
