"""Master idempotent asset build script for GHOSTBAND V3 (2D/2.5D 2XKO pivot).

Runs:
  - build_2d_sprites.py (34 unit standees, 17 portraits, 7 terrain/props, 8 VFX decals)
  - build_cutin_art.py  (14 dramatic 960x420 Super Cut-In hero illustrations)
  - build_2d_ui.py      (10 tactical card illustrations + 2XKO UI frames)
  - build_fonts.py      (CJK & monospaced HUD fonts)
  - build_audio.py      (16 analog radio & Foley WAV files)
Optional: pass --with-legacy-3d to also rebuild legacy .glb/PBR assets.
"""

import json
import os
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_DIR = os.path.dirname(SCRIPT_DIR)
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_2d_sprites
import build_cutin_art
import build_2d_ui
import build_fonts
import build_audio


def main():
    with_legacy = "--with-legacy-3d" in sys.argv[1:]
    sprites = build_2d_sprites.build_all()
    cutins = build_cutin_art.build_all()
    ui_2d = build_2d_ui.build_all()
    fonts = build_fonts.build_all()
    audio = build_audio.build_all()

    manifest = {
        "pipeline_version": "v3_2xko_2d",
        "sprites_units_count": sprites["units"],
        "sprites_portraits_count": sprites["portraits"],
        "sprites_terrain_count": sprites["terrain"],
        "sprites_vfx_count": sprites["vfx"],
        "cutins_count": len(cutins),
        "cutins": [os.path.basename(p) for p in cutins],
        "ui_2d_count": len(ui_2d),
        "ui_2d": [os.path.basename(p) for p in ui_2d],
        "fonts_count": len(fonts),
        "fonts": [os.path.basename(p) for p in fonts],
        "audio_count": len(audio),
        "audio": [os.path.basename(p) for p in audio],
    }

    if with_legacy:
        import build_models
        import build_textures
        import ui_textures
        manifest["legacy_models_count"] = len(build_models.build_all())
        manifest["legacy_textures_count"] = len(build_textures.build_all())
        manifest["legacy_ui_count"] = len(ui_textures.build_all())

    manifest_path = os.path.join(PROJECT_DIR, "assets", "asset_manifest.json")
    os.makedirs(os.path.dirname(manifest_path), exist_ok=True)
    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)

    print("[build_all_assets] V3 Complete:")
    print(f"  Unit Standees:   {manifest['sprites_units_count']}")
    print(f"  Portraits:       {manifest['sprites_portraits_count']}")
    print(f"  Terrain/Props:   {manifest['sprites_terrain_count']}")
    print(f"  VFX Decals:      {manifest['sprites_vfx_count']}")
    print(f"  Super Cut-Ins:   {manifest['cutins_count']}")
    print(f"  2XKO UI/Cards:   {manifest['ui_2d_count']}")
    print(f"  Fonts:           {manifest['fonts_count']}")
    print(f"  Audio (.wav):    {manifest['audio_count']}")
    print(f"  Manifest:        {manifest_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
