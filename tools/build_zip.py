"""Builds the release ZIP of Totemruf.

Usage (from the repository root):
    python tools/build_zip.py

Creates dist/Totemruf-<version>.zip with the addon folder `Totemruf/` at the
archive root, as WoW and CurseForge expect it. The version is read from
`## Version:` in Totemruf/Totemruf.toc. Only the addon folder is packed: no
tests, tools, docs or development files.
"""
import os
import re
import sys
import zipfile

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
ADDON = "Totemruf"
SKIP_DIRS = {"__pycache__"}
SKIP_FILES = {".DS_Store", "Thumbs.db", "desktop.ini"}


def read_version():
    """Version from the addon's TOC file."""
    with open(os.path.join(ROOT, ADDON, ADDON + ".toc"), encoding="utf-8") as toc:
        for line in toc:
            match = re.match(r"##\s*Version:\s*(\S+)", line)
            if match:
                return match.group(1)
    sys.exit("No '## Version:' line in the TOC file")


def addon_files():
    """All files of the addon folder, as (path on disk, path in the archive)."""
    base = os.path.join(ROOT, ADDON)
    for folder, dirs, files in os.walk(base):
        dirs[:] = sorted(d for d in dirs if d not in SKIP_DIRS and not d.startswith("."))
        for name in sorted(files):
            if name in SKIP_FILES or name.startswith("."):
                continue
            path = os.path.join(folder, name)
            arcname = os.path.relpath(path, ROOT).replace(os.sep, "/")
            yield path, arcname


def main():
    version = read_version()
    os.makedirs(os.path.join(ROOT, "dist"), exist_ok=True)
    target = os.path.join(ROOT, "dist", f"{ADDON}-{version}.zip")
    count = 0
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as archive:
        for path, arcname in addon_files():
            archive.write(path, arcname)
            count += 1
    size = os.path.getsize(target) / 1024
    print(f"{os.path.relpath(target, ROOT)}: {count} files, {size:.0f} KiB")


if __name__ == "__main__":
    main()
