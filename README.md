# Snap2STL Slicer & Watertight Mesh Benchmarks

Public, reproducible 3D printing mesh verification benchmarks and slicer test data for [Snap2STL](https://snap2stl.com) — a 100% browser-local (zero file upload) 2D-to-3D printable `.STL` and `.3MF` generator.

Every claim in this repository is backed by reproducible geometry checks (half-edge manifold audit, Euler characteristic `V − E + F = 2`, bounding box millimeter alignment `Z = 0.000 mm`) and real Bambu Studio slicing runs.

---

## 1. Verified Benchmark Results (Dec 2026)

Tested in **Bambu Studio** (default 0.4 mm nozzle PLA profiles) and verified with the zero-dependency half-edge topology scripts included in this repository.

| Sample & Mode | Tool Page | Dimensions (mm) | Slicer / Topology Result | Watertight Status | Test Date |
|---|---|---|---|---|---|
| **SVG Hex Logo Keychain** | [/svg-to-stl](https://snap2stl.com/svg-to-stl) | `65 × 65 × 6.00 mm` | **30 layers / 6.00 mm** · `Z = 0.0 mm` | **0 errors**, 0 repair warnings | 2026-12-22 |
| **90° Curved Standing Lithophane** | [/lithophane-generator](https://snap2stl.com/lithophane-generator) | `100 mm` upright arc | **500 layers / 100.00 mm** · auto-upright | **0 errors**, 0 repair warnings | 2026-12-22 |
| **PNG Star Keychain** | [/png-to-3d-keychain](https://snap2stl.com/png-to-3d-keychain) | `65 mm` wide (`4.5 mm` loop) | **22 layers / 4.40 mm** · flat first layer | **0 errors**, 0 repair warnings | 2026-12-22 |
| **PNG Star Cookie Cutter** | [/png-to-3d-keychain](https://snap2stl.com/png-to-3d-keychain) | `14 mm` blade + `3 mm` flange | **1.74 m / 5.2 g PLA** · **27m 17s** print (`35m 28s` total) | **0 errors**, 0 repair warnings | 2026-12-26 |
| **4-Color Stepped 3MF Paw** (`samples/sample-paw-4color.3mf`) | [/image-to-3mf](https://snap2stl.com/image-to-3mf) | `80.0 × 80.0 × 3.40 mm` | **30,838 verts / 61,672 tris** · 4-color `<basematerials>` · 17 layers | **0 open edges**, **0 non-manifold**, `V − E + F = 2` | 2026-12-25 |

---

## 2. Engineering Case Study: Eliminating 888 T-Junction Open Edges in Stepped Multi-Color 3MF

During an independent mesh audit by SkipTheCAD on **December 25, 2026**, our earlier stepped-height voxel mesher passed on 2-height models (keychains, flat reliefs, lithophanes) but produced **888 open edges** on 4-height stepped `.3MF` models (`1.6 / 2.2 / 2.8 / 3.4 mm`).

### Root Cause
When a tall voxel column (e.g., `3.4 mm`) stood adjacent to a low base column (`1.6 mm`) while a diagonal/neighboring column met at intermediate step heights (`2.2 mm` or `2.8 mm`), emitting a single tall wall quad from `1.6 → 3.4 mm` skipped the shared vertices at `2.2 mm` and `2.8 mm`, creating **T-junction open edges**.

### Fix Verified
1. Precompute exact shared grid coordinates (`xs[0..cols]`, `ys[0..rows]`) to remove floating-point rounding drift.
2. Collect the global sorted unique Z height array `zLevels` across the mesh and **subdivide every vertical step wall across all intermediate `zLevels`** so neighboring faces always share identical edge endpoints.
3. Embed per-band colors in 3MF Core Spec `<basematerials>` with per-triangle `pid="1" p1="k"` material indices.

### Stress Test Comparison (Worst-Case Random 5-Level Heightfield)
- **Before (unsubdivided vertical walls):** `7,038` open edges
- **After (global `zLevels` wall subdivision):** **`0` open edges**

---

## 3. Reproduce the Verification Yourself (Zero Dependencies)

You can verify `samples/sample-paw-4color.3mf` locally in under 2 seconds without installing any third-party packages.

### Python 3 (macOS / Linux / Windows)
```bash
python3 verify_3mf_manifold.py samples/sample-paw-4color.3mf
```

### PowerShell (Windows — No Python Required)
```powershell
powershell -ExecutionPolicy Bypass -File .\verify_3mf_manifold.ps1 .\samples\sample-paw-4color.3mf
```

### Expected Output
```text
UNIT=millimeter
BASE_MATERIALS_COUNT=4
  base name="Color 1 (Base)" color=#E1E4E8FF
  base name="Color 2 (Layer 2)" color=#9AA0ABFF
  base name="Color 3 (Layer 3)" color=#555D69FF
  base name="Color 4 (Layer 4)" color=#202A38FF
BBOX=(-40.000..40.000, -40.000..40.000, 0.000..3.400)
VERTS=30838, TRIS=61672, DEGEN=0, OPEN_EDGES=0, DUP_DIRECTED=0, EULER=2
```

---

## 4. Recommended Slicer Baseline (0.4 mm Nozzle)

| Print Type | Layer Height | Walls / Infill | Key Tip |
|---|---|---|---|
| **Logos, Badges & Keychains** | `0.16–0.20 mm` | `2–3` walls · `15%` gyroid | Enable **Arachne** wall generator if fine strokes are `0.6–0.8 mm` |
| **Standing 90° Lithophanes** | `0.12 mm` | `6+` walls or **`100%` infill** | Print vertically in Cool/Warm White PLA with an `8 mm` outer brim |
| **Multi-Color Stepped 3MF** | `0.20 mm` | `2–3` walls · `15%` gyroid | `0.60 mm` step height = exact 3 solid layers per filament swap (AMS or `M600`) |

Hit a slicing error like disappearing thin lines, floating regions, or wrong SVG import scale? Use the free interactive [STL & 3MF Slicer Troubleshooter](https://snap2stl.com/slicer-troubleshooter) (covers Bambu Studio, OrcaSlicer, UltiMaker Cura, and PrusaSlicer).

---

## 5. Free Browser-Local Tools & Live Slicer Walkthroughs

All tools run **100% client-side in your browser** (Three.js + fflate) with zero file uploads, no signup, and free commercial printing rights for your own or licensed artwork:

- **Image to STL (Reliefs & Plaques):** https://snap2stl.com/
- **SVG to STL (Vector Logos & Keychains):** https://snap2stl.com/svg-to-stl
- **Photo to Lithophane Generator (90° Curved + Backlight):** https://snap2stl.com/lithophane-generator
- **PNG to 3D Keychain, Fridge Magnet & Cookie Cutter:** https://snap2stl.com/png-to-3d-keychain
- **Image to Multi-Color 3MF (Bambu Studio / OrcaSlicer):** https://snap2stl.com/image-to-3mf
- **Interactive Slicer Troubleshooter:** https://snap2stl.com/slicer-troubleshooter

### Live Bambu Studio Slicing Videos
- [SVG to STL Keychain Walkthrough (1:45)](https://youtu.be/BVSfqaUW860)
- [3 Free Image-to-STL Browser Methods Tested in Bambu Studio (1:38)](https://www.youtube.com/watch?v=mIVrRS5m7UA)
- [PNG to 3D Keychain, Fridge Magnet & Cookie Cutter STL (1:01)](https://www.youtube.com/watch?v=Q3hFdgBsZdk)

---

## License

Verification scripts and benchmark documentation in this repository are released under the [MIT License](LICENSE).
