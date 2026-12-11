# B18 character asset record

- `source/`: original approved full Meshy character sheet, losslessly preserved.
- `crop/transform.json`: measured geometric alignment from full-size sheet to gameplay sprite dimensions (SIFT/RANSAC from original to previous technical sprite), no new artwork.
- `crop/fullfigure_rgb.png`: unmasked artwork crop.
- `masks/mask_v001_seed.png`: snapshot of earlier technical alpha; **not approved**.
- `masks/mask_v002.png`: current *editable* segmentation candidate; **needs visual hairline review**.
- `exports/`: reconstructed static PNG and lossless WebP by script, not hand-altered.
- `qa/`: compositing on varied colors and zoomed hair/feet; failed regions must be repainted in `mask_v002.png`, not patched in WebP.

The exact source look and dimensions remain under `docs/art/B15_CHARACTER_CANON.md`.

## B18 final hair-edge microfix (2026-12-11)

A narrow patch of translucent paper near the right hairline was removed in the **editable alpha mask only** (approximately x=186–193, y=30–58 in the 306×1000 crop). All face and coat RGB pixels still come from the approved Meshy original. Rebuilt the PNG, lossless WebP, game sprite and QA boards from `export_character.py --character heir`. A regression test samples the cleared fringe edge and two unchanged opaque face/hair pixels. This is a tiny polish, not a new artistic design.
