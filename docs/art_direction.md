# GHOSTBAND V3 Art Direction — 2XKO Graphic-Novel 2D/2.5D Specification

Era & Tone: Bold Hand-Drawn Graphic-Novel Tactical Thriller (2XKO / Fighting-Game Super Cut-In energy)

## V3 Canonical 2XKO Palette

| Role | Hex | Usage |
| --- | --- | --- |
| Deep Comic Ink | `#0B0E14` | Bold 3-5px tapered outlines, cast shadows, bezels |
| Matte Charcoal BG | `#131922` | Viewport backdrop, card frames, cut-in ribbons |
| Slate-Navy Tile Dark | `#1D2633` | Alternating 8x8 board cells |
| Slate-Navy Tile Light | `#243042` | Alternating 8x8 board cells |
| Grid Ink Line | `#36475E` | Tactical grid & topographic ink accents |
| P1 Tactical Teal | `#2EC4B6` | Allied primary fill (cel shadow `#166B63`) |
| P1 Gold Trim | `#F2B705` | Allied accents, confirm buttons, chevrons |
| P2 Stark Crimson | `#E63946` | Enemy primary fill (cel shadow `#7A1620`) |
| P2 Warm Ivory | `#F1EFE9` | Enemy accents, comic highlights |
| Acoustic Noise Amber | `#F4A261` | Noise boxes, warning LEDs |
| DF Sector Cyan | `#4CC9F0` | 45-degree Direction Finding radial wedges |
| Shrink Zone Crimson | `#9E1B28` | Diagonal hatched perimeter hazard zone |
| Impact Flash | `#FFF6D6` | 2-frame hitstop impact flashes, rim slashes |

## V3 Procedural 2D Asset Inventory

Built via `python tools/build_all_assets.py` (2x supersampling, `Image.LANCZOS`, zero non-ASCII source):
- `assets/sprites/units/`: 34 2.5D standees (`256x256` RGBA, `p1` teal/gold + `p2` crimson/ivory)
- `assets/sprites/portraits/`: 17 graphic-novel bust portraits (`256x256` RGBA)
- `assets/sprites/terrain/`: 7 terrain/prop sprites (`tile_dark`, `tile_light`, `wall_monolith`, `relay_tower`, `prop_mine`, `prop_decoy`, `prop_wreckage`)
- `assets/sprites/vfx/`: 8 comic VFX decals (`burst_star`, `burst_jagged`, `halftone_ring`, `smoke_puff_comic`, `electric_bolt`, `crosshair_comic`, `shield_hex`, `slash_smear`)
- `assets/cutins/`: 14 dramatic foreshortened Super Cut-In hero busts (`960x420` RGBA)
- `assets/ui/`: 10 hand-drawn tactical card art illustrations (`card_art_crd_01..10.png`, `240x160`) + 2XKO angled UI frames/stripes

---

# Legacy V1/V2 Reference Specification

Era & Tone: Cold War Nocturnal Tactical War-Room (1989-1996 NATO / Warsaw-Pact C4I Sandbox)

## 1. Core Aesthetic Pillars

1. **Matte Physicality Over Neon**: Every surface looks like painted cast resin, parkerized steel, brushed gunmetal, drab wool felt, matte concrete, or stenciled plotting paper under overhead warm-tungsten war-room lamps.
2. **0.5-Second Textless Silhouette Recognition**: Every unit figurine on the 8x8 sandtable must be identifiable by silhouette alone from both a 55-degree high-angle perspective view and a 90-degree top-down orthographic view.
3. **Disciplined Information Contrast**: The board stays quiet, dark, and low-contrast (`#18201C` to `#3E4C42`) so muted tactical intel overlays (crimson pings, amber acoustic noise boxes, cyan DF wedges, dark red shrink hatches) pop immediately without glowing or blooming.
4. **Zero Emission Spam**: Materials never rely on bloom, neon rims, or self-illuminated sci-fi strips.

## 2. Canonical Color Palette

| Role | Hex | sRGB (0-1) | Usage |
| --- | --- | --- | --- |
| War-Room Board Slate | `#18201C` | `(0.094, 0.125, 0.110)` | Outer table shadow, dark recessed trim |
| Tactical Felt Surface | `#26312A` | `(0.149, 0.192, 0.165)` | Playable 8x8 sandtable grid cells |
| Vector Grid Line | `#3E4C42` | `(0.243, 0.298, 0.259)` | Muted coordinate grid & contour etching |
| Concrete Wall Pillar | `#5C6158` | `(0.361, 0.380, 0.345)` | Urban bunker obstacle pillars |
| P1 NATO Olive Drab | `#58634B` | `(0.345, 0.388, 0.294)` | Friendly / Player 1 primary figurine body |
| P1 NATO Brass Accent | `#A28C54` | `(0.635, 0.549, 0.329)` | P1 collar rings, command chevrons, optics |
| P2 OpFor Warsaw Slate | `#495054` | `(0.286, 0.314, 0.329)` | Enemy / Player 2 primary figurine body |
| P2 OpFor Crimson Accent | `#8C3B32` | `(0.549, 0.231, 0.196)` | P2 trim bands, identification markings |
| Ping / Alert Crimson | `#B84233` | `(0.722, 0.259, 0.200)` | Confirmed pings, dual-ring attached pings |
| Acoustic Noise Amber | `#C88A2E` | `(0.784, 0.541, 0.180)` | 3x3 / 5x5 noise boxes, radio warning LEDs |
| DF Sector Cyan | `#589BA6` | `(0.345, 0.608, 0.651)` | 45-degree Direction Finding radial wedges |
| Shrink Zone Dark Red | `#6E2323` | `(0.431, 0.137, 0.137)` | Diagonal hatched perimeter hazard zone |
| Stencil Off-White Ink | `#D5D1C5` | `(0.835, 0.820, 0.773)` | Coordinates (A-H, 1-8), callsigns, UI ink |
| Aged Table Oak | `#473626` | `(0.278, 0.212, 0.149)` | Sandtable perimeter frame woodwork |
| Gunmetal Steel | `#363A38` | `(0.212, 0.227, 0.220)` | Tripod legs, barrels, sandtable brackets |

## 3. Anti-Glow Matte PBR Material Rules

- **Base Roughness**: `0.72 - 0.92` for all terrain, concrete, resin figurines, felt, wood, and painted armor.
- **Brushed Metal / Brass**: `roughness 0.52 - 0.74`, `metallic 0.35 - 0.72` (never mirror-chrome `roughness < 0.45`).
- **Emission**: Strictly `[0, 0, 0]` on all exported GLB materials. Tactical highlights are rendered via dedicated matte translucent shader overlays (`tactical_overlay.gdshader`, `df_sector.gdshader`, `shrink_hatch.gdshader`).
- **Normals**: All generated GLB meshes include explicit unit-length outward face/vertex normals and UV0 coordinates in `[0, 1]`.

## 4. 3D Silhouette Guide (V2 Upgrade — 17 Units + Environment)

Every unit stands cleanly at `y = 0.0` on a standardized **stepped octagonal tactical plinth** (`radius = 0.38`, `height = 0.09`) with a raised front-facing directional chevron (`+Z`). Total figurine height spans `0.55 - 0.95` world units (where 1 grid cell = `1.0 x 1.0`). The recessed 8x8 sandtable map tray top sits at exact `y = 0.12` (`ViewContracts.BOARD_SURFACE_Y`).

All unit `.glb` models expose canonical faction-paintable sub-mesh material slots:
- `body_matte`: Primary painted resin/armor body (roughness `0.82`)
- `accent_faction`: Chevron, trim bands, antenna caps, capacitor arcs (roughness `0.60`)
- `metal_dark`: Parkered steel plinth, tripods, barrels, shields (roughness `0.68`)
- `optic_accent`: Radar dishes, visors, thermal hoods, EW coils (roughness `0.72`)

| Asset | Callsign / Role | Distinct Silhouette Cues |
| --- | --- | --- |
| `sandtable_base.glb` | Terrain | Chamfered oak-and-steel frame, recessed 8x8 playing deck, corner bolts, coordinate bezel |
| `wall_pillar.glb` | Cover | Reinforced bunker block, stepped chamfer cap, vertical steel ribs, corner rebar nubs |
| `relay_beacon.glb` | Objective | 3-leg tripod tower, central lattice mast, tilted parabolic dish, base battery pack |
| `prop_mine.glb` | M18 Mine | Curved directional Claymore body on twin scissor legs, front bezel ribs |
| `prop_decoy.glb` | Acoustic Decoy | Compact cylindrical emitter drum, slotted speaker vents, stubby whip antenna |
| `prop_wreckage.glb` | Wreckage | Tilted cracked radio chassis, bent antenna rod, scattered armor plate |
| `unit_cmd_01.glb` | CMD-01 Commander | Low armored command pedestal, twin tall whip antennas, chevron roof bar |
| `unit_reg_01.glb` | REG-01 Jammer Trooper | Compact operator torso, backpack EW disc dish, vertical dipole mast |
| `unit_reg_02.glb` | REG-02 Field Medic | Operator figure, rear medkit pack, raised extruded relief cross disc |
| `unit_reg_03.glb` | REG-03 Ballistic Shield | Broad angled riot shield slab with recessed horizontal viewport bar |
| `unit_reg_04.glb` | REG-04 Recon Sapper | Low crouched chassis, compact tripod short-range radar drum |
| `unit_ast_01.glb` | AST-01 Siege Mortar | Heavy circular baseplate, steeply angled thick mortar tube, side ammo crate |
| `unit_ast_02.glb` | AST-02 AP Sniper | Prone/low turret body, extra-long cantilevered fluted barrel, muzzle brake, bipod |
| `unit_ast_03.glb` | AST-03 Breacher | Broad armored shoulders, bullpup carbine, heavy front breaching ram |
| `unit_def_01.glb` | DEF-01 Heavy Riot Shield | Wide double-layered curved ballistic shield, dual side capacitor coils |
| `unit_def_02.glb` | DEF-02 EW Jammer Vehicle | Boxy 6-wheel APC hull, roof-mounted phased-array rotating radar bar |
| `unit_def_03.glb` | DEF-03 APS Turret | Wide triangular heavy tripod, domed radar head, twin side interceptor pods |
| `unit_sup_01.glb` | SUP-01 Field Engineer | Operator body, mine-laying rack pack, long angled metal detector wand |
| `unit_sup_02.glb` | SUP-02 Tactical Drone Op | Control rig pedestal, thin vertical support pin, X-frame quad-rotor mini-drone above |
| `unit_sup_03.glb` | SUP-03 Rappel Coord. | Compact harness chassis, coiled grappling winch reel, signal flare mast |
| `unit_rcn_01.glb` | RCN-01 DF Operator | Mast pedestal topped with rotating H-Adcock cross-dipole Yagi antenna array |
| `unit_rcn_02.glb` | RCN-02 SAR Operator | Wide rectangular side-looking synthetic aperture radar bar on swivel pedestal |
| `unit_rcn_03.glb` | RCN-03 Signal Tracker | Narrow directional horn emitter paired with parabolic sighting scope |

## 5. Audio Direction (Analog Military Radio & Foley)

All `.wav` assets are 44.1 kHz, 16-bit PCM mono, peak-normalized to `-1.5 dBFS` (ambience quieter at `-12 dBFS`) with zero clipping. The 5 blind-fire cues occupy distinct frequency bands and envelopes so players can identify hit outcomes by ear alone:

- `sfx_wall_ricochet.wav`: Sharp high-Q metallic ping + descending pitch-sweep whine.
- `sfx_empty_whiff.wav`: Soft band-passed air swoosh + muted low-end hollow thump.
- `sfx_enemy_thud.wav`: Dense low-mid kevlar/body impact punch + short gritty burst.
- `sfx_shield_shatter.wav`: High-voltage capacitor crack + bright electric arc scatter.
- `sfx_kill_static.wav`: Dead-carrier squelch click + 400ms VHF static dropout + muted flatline tone.
