class_name HouseNarrativeAdapter
extends RefCounted
## Compatibility bridge: legacy HouseState remains the ONLY writer of gameplay state.
## NarrativeEngine is a read-only shadow until action/time/intent parity is proven.
## Nothing here changes the Godot scene or the current HTML vertical slice.

const NPC_CONTEXTS := ["marta", "nor", "ruta"]
const INTENTS_PATH := "res://story/house_npc_intents.json"
const COMMIT_PREFIX := "__legacy_commitment_"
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
            # Dynamic context, not a frozen one-time lookup: the NPC may leave
            # after the new engine advances a period independently.
            conditions.append({"scope": "belief", "actor": "player",
                "key": "met_" + context, "op": "eq", "value": true})
            if context == "nor":
                conditions.append({"scope": "world", "key": "nor_status",
                    "op": "in", "value": ["waiting", "contested", "admitted"]})
            elif context == "ruta":
                conditions.append({"scope": "world", "key": "ruta_present",
                    "op": "eq", "value": true})
        action["requires"] = conditions
        var effects: Array[Dictionary] = []
        for e in original.get("effects", []):
            effects.append(_translate_effect(e))
        action["effects"] = effects
        # Keep stable IDs, topic IDs, order, once, and cost from story/house.json.
        translated.append(action)
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(INTENTS_PATH))
    if not (raw is Dictionary) or int(raw.get("schema_version", -1)) != 1:
        return {"schema_version": -1, "initial": {}, "actions": [], "intents": []}
    return {
        "schema_version": 1,
        "description": "HouseState parity fixture with authored NPC plans.",
        "initial": {"world": {}, "clock": {"day": 2, "period": 0}},
        "actions": translated,
        "actors": raw.get("actors", []),
        "intents": raw.get("intents", []),
        "period_rules": raw.get("period_rules", [])
    }

func sync_from_legacy() -> bool:
    if not bool(build_result.get("ok", false)):
        return false
    # Objective reality stays objective; context availability is a temporary
    # projection for old can_use's implicit 'met NPC / still present' checks.
    engine.world = legacy.world.duplicate(true)
    engine.clock = {"day": int(legacy.world.get("day", 2)), "period": int(legacy.world.get("period", 0))}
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
        return compare_temporal_dry_run(id)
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


func compare_temporal_dry_run(id: String) -> Dictionary:
    var action := legacy.find_action(id)
    if action.is_empty():
        return {"status": "unknown", "id": id}
    if int(action.get("cost", 0)) <= 0:
        return {"status": "not_temporal", "id": id}
    return _compare_temporal(true, id)


func compare_period_dry_run(cause: String = "wait") -> Dictionary:
    return _compare_temporal(false, cause)


func _compare_temporal(is_action: bool, id_or_cause: String) -> Dictionary:
    # Each implementation starts from its own deep clone. No sync after either
    # advances time; otherwise we'd compare a shadow copy against itself.
    sync_from_legacy()
    var available := availability_report()
    if not bool(available.get("ok", false)):
        return {"status": "blocked_by_parity", "mismatches": available.get("mismatches", [])}
    if is_action and not legacy.can_use(legacy.find_action(id_or_cause)):
        return {"status": "unavailable", "id": id_or_cause}

    var old := HouseState.new()
    old.story = legacy.story
    old.world = legacy.world.duplicate(true)
    old.knowledge = legacy.knowledge.duplicate(true)
    old.dialogue_history = legacy.dialogue_history.duplicate(true)
    old.operations = legacy.operations.duplicate(true)
    old.commitments = legacy.commitments.duplicate(true)
    old.observations = legacy.observations.duplicate()
    old.traces = legacy.traces.duplicate(true)
    var trace_start := old.traces.size()
    var observation_start := old.observations.size()

    var fresh := NarrativeEngine.new()
    if not bool(fresh.configure(engine.scenario).get("ok", false)):
        return {"status": "shadow_setup_error", "id": id_or_cause}
    if not fresh.restore(engine.snapshot()):
        return {"status": "shadow_restore_error", "id": id_or_cause}

    var expected_scenes: Array[String] = []
    var generated: Array[Dictionary] = []
    if is_action:
        var old_result := old.use_action(id_or_cause)
        var new_result := fresh.perform(id_or_cause)
        if old_result.has("error") or not bool(new_result.get("ok", false)):
            return {"status": "execute_error", "id": id_or_cause}
        expected_scenes.assign(old_result.get("scenes", []))
        generated.assign(new_result.get("period_events", []))
    else:
        expected_scenes = old.advance_period(id_or_cause)
        generated = fresh.advance_period(id_or_cause)

    var mismatches: Array[String] = []
    for key in old.world.keys():
        if str(key) in ["day", "period"]:
            continue # clock is canonical in the new engine, not duplicated.
        if old.world[key] != fresh.world.get(key):
            mismatches.append("world." + str(key))
    if int(old.world.get("day", 0)) != int(fresh.clock.get("day", -1)):
        mismatches.append("clock.day")
    if int(old.world.get("period", -1)) != int(fresh.clock.get("period", -1)):
        mismatches.append("clock.period")
    for key in old.knowledge.keys():
        if old.knowledge[key] != fresh.fact("belief", str(key)):
            mismatches.append("knowledge." + str(key))
    for key in fresh.beliefs.get("player", {}).keys():
        if fresh.fact("belief", str(key)) == true and not old.has_knowledge(str(key)):
            mismatches.append("unexpected_player_knowledge." + str(key))
    if old.dialogue_history != fresh.history.get("player", {}):
        mismatches.append("history")
    if old.operations != fresh.operations:
        mismatches.append("operations")
    for key in old.commitments.keys():
        if bool(old.commitments[key]) != bool(fresh.world.get(COMMIT_PREFIX + str(key), false)):
            mismatches.append("commitments." + str(key))

    var scene_entries: Array[Dictionary] = []
    var trace_entries: Array[Dictionary] = []
    var new_observations: Array[String] = []
    for event in generated:
        var payload: Dictionary = event.get("payload", {})
        if payload.has("scene_lines"):
            scene_entries.append({"order": int(payload.get("scene_order", 0)),
                "seq": int(event.get("seq", 0)), "lines": payload["scene_lines"]})
        if payload.has("trace"):
            trace_entries.append({"order": int(payload.get("trace_order", 0)),
                "seq": int(event.get("seq", 0)), "value": payload["trace"]})
        if payload.has("observation_line"):
            new_observations.append(str(payload["observation_line"]))
    scene_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        if int(a["order"]) == int(b["order"]):
            return int(a["seq"]) < int(b["seq"])
        return int(a["order"]) < int(b["order"])
    )
    trace_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        if int(a["order"]) == int(b["order"]):
            return int(a["seq"]) < int(b["seq"])
        return int(a["order"]) < int(b["order"])
    )
    var actual_scenes: Array[String] = []
    for entry in scene_entries:
        for line in entry["lines"]:
            actual_scenes.append(str(line))
    if expected_scenes != actual_scenes:
        mismatches.append("scene_lines")

    var new_traces: Array[Dictionary] = []
    for entry in trace_entries:
        new_traces.append(entry["value"])
    var old_traces := old.traces.slice(trace_start)
    if old_traces != new_traces:
        mismatches.append("objective_traces")

    var old_observations := old.observations.slice(observation_start)
    if old_observations != new_observations:
        mismatches.append("observations")

    # Re-validate action eligibility *after* the independently simulated tick.
    # Some characters have left the house and their dialogue must disappear.
    for action in old.story.get("actions", []):
        var action_id := str(action.get("id", ""))
        if old.can_use(action) != bool(fresh.can_use(action_id).get("ok", false)):
            mismatches.append("post_tick_availability." + action_id)

    return {"status": "match" if mismatches.is_empty() else "diverged",
        "id": id_or_cause, "mismatches": mismatches,
        "expected_scenes": expected_scenes, "actual_scenes": actual_scenes,
        "expected_traces": old_traces, "actual_traces": new_traces,
        "expected_observations": old_observations, "actual_observations": new_observations}
