"""Font bundler for GHOSTBAND.

Copies Windows CJK fonts (Microsoft JhengHei) and crisp monospaced ASCII fonts
(Consolas) into assets/fonts/ so Traditional Chinese and NATO callsigns render
cleanly without missing glyphs.
"""

import os
import shutil

OUT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "assets",
    "fonts",
)

FONT_CANDIDATES = [
    ("msjh.ttc", [r"C:\Windows\Fonts\msjh.ttc", r"C:\Windows\Fonts\mingliu.ttc"]),
    ("msjhbd.ttc", [r"C:\Windows\Fonts\msjhbd.ttc", r"C:\Windows\Fonts\msjh.ttc"]),
    ("hud_mono.ttf", [r"C:\Windows\Fonts\consola.ttf", r"C:\Windows\Fonts\cour.ttf"]),
    ("hud_mono_bold.ttf", [r"C:\Windows\Fonts\consolab.ttf", r"C:\Windows\Fonts\consola.ttf"]),
]


def build_all():
    os.makedirs(OUT_DIR, exist_ok=True)
    copied = []
    for dest_name, sources in FONT_CANDIDATES:
        dest_path = os.path.join(OUT_DIR, dest_name)
        src_path = next((p for p in sources if os.path.isfile(p)), None)
        if src_path is None:
            print(f"[build_fonts] WARNING: no source found for {dest_name}")
            continue
        if (
            os.path.isfile(dest_path)
            and os.path.getsize(dest_path) == os.path.getsize(src_path)
        ):
            copied.append(dest_path)
            continue
        shutil.copy2(src_path, dest_path)
        copied.append(dest_path)
    return copied


if __name__ == "__main__":
    res = build_all()
    print(f"[build_fonts] Packaged {len(res)} font files in {OUT_DIR}")
    for p in res:
        print(f"  {os.path.basename(p)}: {os.path.getsize(p):,} bytes")
