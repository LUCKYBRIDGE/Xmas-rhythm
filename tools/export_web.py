#!/usr/bin/env python3
"""Rebuild the GitHub Pages menu and the individual Godot game packages."""

import json
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory


ROOT = Path(__file__).resolve().parent.parent
DOCS = ROOT / "docs"
PRESETS = {"delivery": "Web Delivery", "punch": "Web Punch"}


def godot(*args):
    subprocess.run(["godot", "--headless", *map(str, args)], cwd=ROOT, check=True)


def main():
    engine = DOCS / "index.wasm"
    if not engine.is_file() or not (DOCS / "index.js").is_file():
        raise SystemExit("Restore the shared Godot Web runtime in docs/ before packaging.")
    godot("--editor", "--import", "--quit")
    with TemporaryDirectory() as temp:
        stage = Path(temp)
        sizes = {engine.name: engine.stat().st_size}
        for mode, preset in PRESETS.items():
            pack = stage / f"{mode}.pck"
            godot("--export-pack", preset, pack)
            check = subprocess.run(
                ["godot", "--headless", "--path", str(stage), "--main-pack", str(pack), "--quit-after", "3"],
                check=True,
                capture_output=True,
                text=True,
            )
            if "ERROR:" in check.stderr:
                raise SystemExit(f"{preset} did not start from its exported files:\n{check.stderr}")
            sizes[pack.name] = pack.stat().st_size

        shell = (ROOT / "web/shell.html").read_text(encoding="utf-8")
        (stage / "index.html").write_text(
            shell.replace("$MODE_FILE_SIZES", json.dumps(sizes, separators=(",", ":"))),
            encoding="utf-8",
        )
        for path in stage.iterdir():
            shutil.copyfile(path, DOCS / path.name)
    shutil.copyfile(ROOT / "assets/art/winter-sky.webp", DOCS / "menu-sky.webp")
    shutil.copyfile(ROOT / "assets/fonts/music.ttf", DOCS / "music.ttf")
    shutil.copyfile(ROOT / "assets/fonts/OFL.txt", DOCS / "OFL.txt")
    (DOCS / "index.pck").unlink(missing_ok=True)


if __name__ == "__main__":
    main()
