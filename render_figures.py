"""Rebuild all figures outside the reference folders using only archived summaries."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parent
art = root / "Artwork"
paper = next(k for k in ("A", "B") if (art / k / "data").is_dir())
fonts = Path(os.environ.get("FIG_FONTS", "/System/Library/Fonts/Supplemental")).expanduser().resolve()
if not all((fonts / f).is_file() for f in ("Arial.ttf", "Arial Bold.ttf")):
    raise SystemExit("Set FIG_FONTS to the directory containing Arial.ttf and Arial Bold.ttf.")
dest = root / "build/figures"
dest.mkdir(exist_ok=True, parents=True)
with TemporaryDirectory() as temp:
    path = Path(temp)
    shutil.copytree(art / paper / "data", path / paper / "data")
    subprocess.run([sys.executable, str(art / "draw.py")], cwd=path,
                   env=dict(os.environ, FIG_FONTS=str(fonts)), check=True)
    for ref in sorted((root / "figures").glob("Fig*.svg")):
        new = path / paper / ref.name
        if new.read_bytes() != ref.read_bytes():
            print("SVG differs from reference. Check fonts and library versions:", ref.name)
        for ext in (".svg", ".pdf", ".jpg"):
            shutil.copy2(new.with_suffix(ext), dest)
    assert len(list((path / paper).glob("Fig*.svg"))) == 6
print("Six figures written to", dest)
