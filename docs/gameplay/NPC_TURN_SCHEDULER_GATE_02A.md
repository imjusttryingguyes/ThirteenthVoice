# NPC turn scheduler — one intention per actor per period (Gate 2a)

Status: experimental core scheduler, not a switch of playable scenes or a claim of full HouseState parity.

## Rule
There are four periods per day: morning (0), daytime (1), evening (2), night (3).
Each registered NPC independently selects **exactly one intention** on every period advance, including advances caused by player actions with a time cost.

- **Roster:** `actors: [{ "id": "marta" }, ...]` is an optional explicit cast. Actors referenced only in `intents` are included automatically for backward compatibility.
- **Plan:** each actor chooses the first eligible intention by priority descending, then ID ascending. All actors choose from the **same world snapshot** before any NPC effects execute. An NPC with no eligible intention chooses implicit `system.idle:<actor>`.
- **Resolve:** actors attempt their chosen intention in stable actor-ID order. Preconditions are rechecked because another actor may have changed the world. If blocked, the attempt is recorded with `outcome: blocked` but no effects; the actor cannot instantly replan and attempt a second task in the same period. `once` is consumed only on success.
- **Tick:** afterwards the clock advances by one period; deadlines resolve once. The entire turn advances even when all NPCs are idle. The complete objective event log is internal; UI uses only `actor_view` and `observed_events`.

One *intention* is not necessarily one successful *action*. Repeated idle turns are permitted and should be supplied with meaningful authored activities as more of the 21-day game is produced. The scheduler has no scene-specific Nor/Ruta logic.

## Conflict semantics
When Nor and Ruta both intend to claim the same resource from the same initial state, they both select the action. Nor resolves first if his ID sorts first; Ruta's attempt is blocked after revalidation. In the following period Marta can choose an intention based on the new world state. This is a deliberate deterministic tie-breaker for the prototype, **not** a settled initiative/political-power game design.

## Testing
`godot --headless --path . --script res://tests/narrative_turn_scheduler_headless.gd`

Tests cover simultaneous intentions, blocked outcomes, idle fallback, delayed reactions, invisible off-screen NPC decisions, all four periods, 21 days of ticks, save/restore and deterministic replay.

## Next gates
**Gate 2b:** encode canonical HouseIntents (Nor/Ruta) as data, then compare both implementations on time-cost actions and across day boundaries *without synchronizing results from HouseState*.

**Gate 2c:** data-driven conditional Marta witness testimony, source attribution, relationship/commitment outcomes, independent dry-run parity and save migration.

Until those gates are green, HouseState stays authoritative and the B18 / slice01 scenes remain unchanged.
