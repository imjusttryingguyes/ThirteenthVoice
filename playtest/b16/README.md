# B16 — Character-first art playtest

This separate art playtest keeps the approved B11 background and table WebP unchanged, and the B15 original Meshy character identities and costumes unchanged.

- Removes beige ground remnants and fixes Marta's cut-out apron/dress gap.
- Larger character heights: world height base 420 → 600; Marta remains 94% of the hero's height at a matching depth.
- Desk width 460 → 365 and matching collision adjustments, giving characters compositional priority.
- **Wide camera is the default**, in exploration and contextual dialogues; user can toggle between wide and close to compare. On 16:9 screens, only the side gutters may show blurred copies of the SAME B11 approved painting. No background regeneration.
- The right panel still appears only on interaction.
- This remains an HTML art study, not the Godot game and not a completed walking animation.
- New father and king concept files are **archived in docs/art/references/archived_npcs_2026_12**, not used here.

Sprites: `assets/heir.webp`, `assets/marta.webp` — cut from the approved Meshy sources. Transparent PNG backups are in the downloadable B16 local package, rather than duplicated in the browser build.

## CI and review
`tests/b16_art_smoke.mjs` must pass before treating B16 as playable and ready for the separate `/playtest/b16/` Pages URL.
