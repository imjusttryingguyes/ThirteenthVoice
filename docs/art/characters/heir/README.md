# B18 character asset record

- `source/`: original approved full Meshy character sheet, losslessly preserved.
- `crop/transform.json`: measured geometric alignment from full-size sheet to gameplay sprite dimensions (SIFT/RANSAC from original to previous technical sprite), no new artwork.
- `crop/fullfigure_rgb.png`: unmasked artwork crop.
- `masks/mask_v001_seed.png`: snapshot of earlier technical alpha; **not approved**.
- `masks/mask_v002.png`: current *editable* segmentation candidate; **needs visual hairline review**.
- `exports/`: reconstructed static PNG and lossless WebP by script, not hand-altered.
- `qa/`: compositing on varied colors and zoomed hair/feet; failed regions must be repainted in `mask_v002.png`, not patched in WebP.

The exact source look and dimensions remain under `docs/art/B15_CHARACTER_CANON.md`.
