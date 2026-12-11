# House Narrative Migration — Gate 2b: Nor and Ruta, independent period execution

Status: **independent shadow execution and parity tests**, not yet live UI replacement. B18 and `playtest/slice01` unchanged. HouseState remains authoritative for published gameplay and saves.

## Canonical content and simulation

- `story/house.json` remains the sole source of **player-authored actions** and dialogue option IDs.
- `story/house_npc_intents.json` adds 11 conditionally eligible NPC intentions for Nor and Ruta plus 3 period rules. Intent choice is independent, priority-ordered, one per actor per period with an explicit idle when no plan is eligible.
- The scenario defines outcome as **preconditions → effects**. Nothing in `NarrativeEngine` branches on the string 'nor', 'ruta', or a room ID.
- `turn.cause` is transient context (`action:desk_search`, `action:ruta_go`, `wait`, etc.). It does not overwrite a world fact or persist to saves.
- `period_rules` support `before_intents`, `after_intents`, `after_clock` for global time-triggered consequences, such as quiet late periods, a one-time transition marker and a missed next-day meeting.
- Per-NPC intentions carry `trace`, `scene_lines` and a presentation order. Hidden outcomes have `visible_to: []` and do not surface in `actor_view(player)`. Directly heard or witnessed facts have explicit player beliefs; objective traces remain separate.
- New optional actor roster and period scheduler from Gate 2a applies. This bridge intentionally reproduces legacy's one-time visitor plan by a data condition on `transition_done`. Future long-running NPC storylines can simply omit that condition and provide ongoing plans. This is **not** a global one-tick cap.

## Exact legacy cases carried over

**Ruta:** departure accompanied by the hero; next-day promise and spoken reminder; delegated letter collection; disappointed departure. Her action is independent of Nor's plan.

**Nor:** formal refusal; blocked by Marta, heard or unheard depending on the player's location; copying under supervision; copying unattended with papers heard, general farewell heard, or nothing overheard when player accompanies Ruta.

**Cross-day:** four periods per day; a missed meeting at next-day daytime (day 3, period 1) establishes knowledge and an observation. Old Boolean flags remain a compatibility projection, **not** yet a general structured promise contract.

## Gate 2b parity definition

`HouseNarrativeAdapter.compare_temporal_dry_run(id)` and `compare_period_dry_run(cause)`:

1. Clone legacy state and an independent NarrativeEngine state **before** the action. Never sync results after the action.
2. Apply the same action/tick to each implementation.
3. Compare world facts (clock separately), player knowledge without leaked extra facts, all topic history, one-time actions, legacy Boolean promises, scenes, objective traces, observations, and all 28 post-period action availabilities.
4. Return explicit `diverged` with field names and the two narrations if anything disagrees.

Run `godot --headless --path . --script res://tests/house_intents_parity_headless.gd` alongside existing `tests/house_narrative_adapter_headless.gd` (both workflows enforce this).

## Still outstanding

- Marta's three `marta_after_*` dynamic replies. Static conditions are equivalent, but **knowledge acquired during testimony and word-for-word response are not yet migrated independently**.
- Legacy saves cannot yet load as canonical NarrativeEngine saves; boolean commitments remain a staging projection. Do not enable engine-owned gameplay in scenes until this and Marta parity are resolved.
- Multi-period NPC plans beyond the compact visitor vignette need authored rules and separate conflict/visibility playtests.

No canonical plot events are introduced in this gate.
