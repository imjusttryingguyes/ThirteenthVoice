class_name HouseNarrativeAdapter
extends RefCounted
## Compatibility bridge: legacy HouseState remains the ONLY writer of gameplay state.
## NarrativeEngine is a read-only shadow until action/time/intent parity is proven.
## Nothing here changes the Godot scene or the current HTML vertical slice.

const NPC_CONTEXTS := ["marta", "nor", "ruta"]
const COMMIT_PREFIX := "__legacy_commitment_"
const CONTEXT_PREFIX := "__legacy_context_available_"
const SOURCE_TAG := "legacy_unattributed" # Legacy booleans do NOT carry actual provenance.

var legacy: HouseState
var engine: NarrativeEngine
var build_result: Dictionary = {}
var sync_count: int = 0

func _init(existing: HouseState = null) -> void:
    legacy = existing if existing != null else HouseState.new()
    engine = NarrativeEngine.new()
    build_result = engine.configure(_make_compat_scenario())
    if bool(build_result.get("ok", false)):
        sync_from_legacy()

func _translate_condition(original: Dictionary) -> Dictionary:
    var c: Dictionary = original.duplicate(true)
    var scope := str(c.get("scope", "world"))
    match scope:
        "knowledge":
            c["scope"] = "belief"
            c["actor"] = "player"
        "commitments":
            # HouseState has old-style bool flags, not structured promises.
            c["scope"] = "world"
            c["key"] = COMMIT_PREFIX + str(c.get("key", ""))
        "history":
            c["actor"] = "player"
    return c

func _translate_effect(original: Dictionary) -> Dictionary:
    var e: Dictionary = original.duplicate(true)
    var scope := str(e.get("scope", "world"))
    match scope:
        "knowledge":
            e["scope"] = "belief"
            e["actor"] = "player"
            e["source"] = SOURCE_TAG
            e["confidence"] = "unverified"
        "commitments":
            e["scope"] = "world"
            e["key"] = COMMIT_PREFIX + str(e.get("key", ""))
        "history":
            e["actor"] = "player"
    return e

func _make_compat_scenario() -> Dictionary:
    var translated: Array[Dictionary] = []
    for raw in legacy.story.get("actions", []):
        var original: Dictionary = raw
        var action: Dictionary = original.duplicate(true)
        action["actor"] = "player"
        var conditions: Array[Dictionary] = []
        for c in original.get("requires", []):
            conditions.append(_translate_condition(c))
        var context := str(original.get("context", ""))
        if context in NPC_CONTEXTS:
            conditions.append({"scope": "world", "key": CONTEXT_PREFIX + context, "op": "eq", "value": true})
        action["requires"] = conditions
        var effects: Array[Dictionary] = []
        for e in original.get("effects", []):
            effects.append(_translate_effect(e))
        action["effects"] = effects
        # Keep stable IDs, topic IDs, order, once, and cost from story/house.json.
        translated.append(action)
    return {
        "schema_version": 1,
        "description": "Compatibility projection, not a replacement of HouseIntents.",
        "initial": {"world": {}, "clock": {"day": 2, "period": 0}},
        "actions": translated,
        "intents": []
    }

func sync_from_legacy() -> bool:
    if not bool(build_result.get("ok", false)):
        return false
    # Objective reality stays objective; context availability is a temporary
    # projection for old can_use's implicit 'met NPC / still present' checks.
    engine.world = legacy.world.duplicate(true)
    engine.clock = {"day": int(legacy.world.get("day", 2)), "period": int(legacy.world.get("period", 0))}
    for name in NPC_CONTEXTS:
        engine.world[CONTEXT_PREFIX + name] = legacy.is_here(name) and legacy.has_knowledge("met_" + name)
    for key in legacy.commitments.keys():
        engine.world[COMMIT_PREFIX + str(key)] = bool(legacy.commitments[key])
    engine.beliefs = {"player": {}}
    var player: Dictionary = {}
    # Every referenced legacy knowledge key needs explicit false: old get(...,
    # false) is not the same as unknown/null in the new epistemic model.
    for raw in legacy.story.get("actions", []):
        var action: Dictionary = raw
        for cond in action.get("requires", []):
            if str(cond.get("scope", "")) == "knowledge":
                var key := str(cond.get("key", ""))
                player[key] = {"value": bool(legacy.knowledge.get(key, false)),
                    "source": SOURCE_TAG, "confidence": "unverified"}
    for key in legacy.knowledge.keys():
        player[str(key)] = {"value": bool(legacy.knowledge[key]),
            "source": SOURCE_TAG, "confidence": "unverified"}
    engine.beliefs["player"] = player
    engine.history = {"player": legacy.dialogue_history.duplicate(true)}
    engine.operations = legacy.operations.duplicate(true)
    # Legacy commitments are simple flags, not deadlines; neither NPC intent
    # plans nor objective event traces are magically generated in the shadow.
    engine.commitments = {}
    engine.relations = {}
    engine.resources = {}
    engine.evidence = {}
    sync_count += 1
    return true

func availability_report() -> Dictionary:
    var failures: Array[Dictionary] = []
    var total := 0
    for raw in legacy.story.get("actions", []):
        var action: Dictionary = raw
        var id := str(action.get("id", ""))
        var expected := legacy.can_use(action)
        var result := engine.can_use(id)
        var actual := bool(result.get("ok", false))
        total += 1
        if expected != actual:
            failures.append({"id": id, "context": action.get("context", ""),
                "legacy": expected, "shadow": actual, "reason": result.get("reason", "")})
    return {"ok": failures.is_empty(), "checked": total,
        "matching": total - failures.size(), "mismatches": failures}

func actions_for(context: String) -> Array[Dictionary]:
    # Returns the legacy authoring records, not the adapter's translated schema.
    return legacy.actions_for(context)

func actor_view(actor: String = "player") -> Dictionary:
    # Privacy-safe projection; absolutely never send legacy.world or traces to UI.
    return engine.actor_view(actor)

func meet(context: String) -> String:
    var answer := legacy.meet(context)
    sync_from_legacy()
    return answer

func use_action(id: String) -> Dictionary:
    # Existing HouseState remains authoritative; a mismatch is a BLOCKER,
    # not permission for the shadow to silently change gameplay.
    sync_from_legacy()
    var parity := availability_report()
    if not bool(parity["ok"]):
        return {"error": "narrative adapter availability mismatch",
            "mismatches": parity["mismatches"]}
    var result := legacy.use_action(id)
    sync_from_legacy()
    return result

func advance_period(cause: String) -> Array[String]:
    var scenes := legacy.advance_period(cause)
    sync_from_legacy()
    return scenes

func compare_action_dry_run(id: String) -> Dictionary:
    # Genuine independent execution of the SAME free action in HouseState and
    # NarrativeEngine clones. Does NOT mutate the actual playthrough.
    var action := legacy.find_action(id)
    if action.is_empty():
        return {"status": "unknown"}
    if int(action.get("cost", 0)) > 0:
        return {"status": "unsupported", "reason": "temporal_NPC_intents_not_migrated", "id": id}
    if id.begins_with("marta_after_"):
        return {"status": "unsupported", "reason": "dynamic_witness_testimony_not_migrated", "id": id}
    sync_from_legacy()
    var allowed := availability_report()
    if not bool(allowed.get("ok", false)):
        return {"status": "blocked_by_parity", "mismatches": allowed.get("mismatches", [])}
    if not legacy.can_use(action):
        return {"status": "unavailable", "id": id}
    var expected := HouseState.new()
    expected.story = legacy.story
    expected.world = legacy.world.duplicate(true)
    expected.knowledge = legacy.knowledge.duplicate(true)
    expected.dialogue_history = legacy.dialogue_history.duplicate(true)
    expected.operations = legacy.operations.duplicate(true)
    expected.commitments = legacy.commitments.duplicate(true)
    expected.observations = legacy.observations.duplicate()
    expected.traces = legacy.traces.duplicate(true)
    var shadow := NarrativeEngine.new()
    var configured := shadow.configure(engine.scenario)
    if not bool(configured.get("ok", false)) or not shadow.restore(engine.snapshot()):
        return {"status": "shadow_setup_error", "id": id}
    var old_result := expected.use_action(id)
    var new_result := shadow.perform(id)
    if old_result.has("error") or not bool(new_result.get("ok", false)):
        return {"status": "execute_error", "id": id}
    var mismatches: Array[String] = []
    for key in expected.world.keys():
        if expected.world[key] != shadow.world.get(key):
            mismatches.append("world." + str(key))
    for key in expected.knowledge.keys():
        if bool(expected.knowledge[key]) != shadow.fact("belief", str(key)):
            mismatches.append("knowledge." + str(key))
    for key in expected.dialogue_history.keys():
        if bool(expected.dialogue_history[key]) != shadow.fact("history", str(key)):
            mismatches.append("history." + str(key))
    for key in expected.operations.keys():
        if bool(expected.operations[key]) != shadow.fact("operations", str(key)):
            mismatches.append("operations." + str(key))
    for key in expected.commitments.keys():
        if bool(expected.commitments[key]) != bool(shadow.world.get(COMMIT_PREFIX + str(key), false)):
            mismatches.append("commitments." + str(key))
    return {"status": "match" if mismatches.is_empty() else "diverged",
        "id": id, "mismatches": mismatches}
