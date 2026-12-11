class_name NarrativeEngine
extends RefCounted
## Data-driven narrative core. No UI, Godot scenes, or per-room conditionals.
## HouseState remains the production adapter until migration is validated.
const SCHEMA_VERSION := 1
const SCOPES := ["world", "clock", "turn", "belief", "history", "operations", "relation", "resource", "commitment", "evidence"]
const OPS := ["eq", "neq", "in", "not_in", "not_true", "gt", "gte", "lt", "lte"]

var scenario: Dictionary = {}
var actions: Dictionary = {}
var intentions: Array[Dictionary] = []
var period_rules: Array[Dictionary] = [] # Cross-cutting scheduled effects at named phases.
var turn_context: Dictionary = {} # Transient; set for each period, never part of a save.
var npc_roster: Array[String] = [] # Stable cast: everyone gets exactly one attempt/idle each period.
var world: Dictionary = {}
var clock: Dictionary = {"day": 2, "period": 0}
var beliefs: Dictionary = {}   # actor -> proposition -> {value, source, confidence}
var relations: Dictionary = {} # actor -> other actor -> axis -> number
var resources: Dictionary = {} # actor -> resource -> number
var commitments: Dictionary = {} # id -> {owner, due_day, due_period, status, ...}
var evidence: Dictionary = {}  # id -> {source, observed_by, ...}
var history: Dictionary = {}   # actor -> topic_id -> true
var operations: Dictionary = {} # action ID -> true (only if once)
var intent_fired: Dictionary = {}
var event_log: Array[Dictionary] = [] # objective log; NEVER show directly to player

func configure(source: Dictionary) -> Dictionary:
    var errors: Array[String] = validate_schema(source)
    if not errors.is_empty():
        return {"ok": false, "errors": errors}
    scenario = source.duplicate(true)
    actions.clear()
    intentions.clear()
    period_rules.clear()
    npc_roster.clear()
    for raw in scenario.get("actors", []):
        var actor_id := str(raw.get("id", ""))
        if not npc_roster.has(actor_id):
            npc_roster.append(actor_id)
    for raw in scenario.get("actions", []):
        var action: Dictionary = raw
        actions[str(action["id"])] = action
    for raw in scenario.get("intents", []):
        var intent: Dictionary = raw
        intentions.append(intent)
        var actor_id := str(intent.get("actor", ""))
        if not npc_roster.has(actor_id):
            npc_roster.append(actor_id)
    for raw in scenario.get("period_rules", []):
        period_rules.append(raw)
    period_rules.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        if int(a.get("priority", 0)) == int(b.get("priority", 0)):
            return str(a["id"]) < str(b["id"])
        return int(a.get("priority", 0)) > int(b.get("priority", 0))
    )
    npc_roster.sort() # Deterministic resolution of conflicts; NOT a hidden random initiative.
    intentions.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        if int(a.get("priority", 0)) == int(b.get("priority", 0)):
            return str(a["id"]) < str(b["id"])
        return int(a.get("priority", 0)) > int(b.get("priority", 0))
    )
    reset()
    return {"ok": true, "actions": actions.size(), "intents": intentions.size()}

func reset() -> void:
    var initial: Dictionary = scenario.get("initial", {})
    world = initial.get("world", {}).duplicate(true)
    clock = initial.get("clock", {"day": 2, "period": 0}).duplicate(true)
    clock["day"] = int(clock.get("day", 2))
    clock["period"] = int(clock.get("period", 0))
    beliefs = initial.get("beliefs", {}).duplicate(true)
    relations = initial.get("relations", {}).duplicate(true)
    resources = initial.get("resources", {}).duplicate(true)
    commitments = initial.get("commitments", {}).duplicate(true)
    evidence = initial.get("evidence", {}).duplicate(true)
    history = {}
    operations = {}
    intent_fired = {}
    turn_context.clear()
    event_log.clear()

func validate_schema(source: Dictionary) -> Array[String]:
    var errors: Array[String] = []
    if int(source.get("schema_version", -1)) != SCHEMA_VERSION:
        errors.append("Unsupported schema_version: expected 1")
    if not (source.get("actions", null) is Array):
        errors.append("actions must be an array")
    if not (source.get("intents", []) is Array):
        errors.append("intents must be an array")
    if not (source.get("period_rules", []) is Array):
        errors.append("period_rules must be an array")
    if not (source.get("actors", []) is Array):
        errors.append("actors must be an array")
    if not (source.get("initial", {}) is Dictionary):
        errors.append("initial must be an object")
    if not errors.is_empty():
        return errors
    var seen_actors: Dictionary = {}
    for raw in source.get("actors", []):
        if not (raw is Dictionary):
            errors.append("actors: entry is not an object")
            continue
        var actor_id := str(raw.get("id", ""))
        if actor_id.is_empty() or actor_id in ["player", "system"]:
            errors.append("actors: invalid NPC id " + actor_id)
        elif seen_actors.has(actor_id):
            errors.append("actors: duplicate NPC id " + actor_id)
        seen_actors[actor_id] = true
    var seen: Dictionary = {}
    for kind in ["actions", "intents", "period_rules"]:
        for raw in source.get(kind, []):
            if not (raw is Dictionary):
                errors.append(kind + ": entry is not an object")
                continue
            var node: Dictionary = raw
            var id := str(node.get("id", ""))
            if id.is_empty():
                errors.append(kind + ": missing stable ID")
            elif seen.has(id):
                errors.append("Duplicate ID: " + id)
            seen[id] = true
            if kind == "intents" and str(node.get("actor", "")).is_empty():
                errors.append(id + ": NPC intent requires actor")
            if kind == "period_rules" and not str(node.get("phase", "")) in ["before_intents", "after_intents", "after_clock"]:
                errors.append(id + ": invalid period rule phase")
            if int(node.get("cost", 0)) < 0 or int(node.get("cost", 0)) > 4:
                errors.append(id + ": invalid time cost (0..4)")
            if not (node.get("requires", []) is Array):
                errors.append(id + ": requires must be an array")
            else:
                for cond in node.get("requires", []):
                    _validate_condition(cond, id, errors)
            if not (node.get("effects", []) is Array):
                errors.append(id + ": effects must be an array")
            else:
                for effect in node.get("effects", []):
                    _validate_effect(effect, id, errors)
    var initial: Dictionary = source.get("initial", {})
    var promises: Variant = initial.get("commitments", {})
    if promises is Dictionary:
        for key in promises.keys():
            var record: Variant = promises[key]
            if not (record is Dictionary):
                errors.append("commitment " + str(key) + ": must be an object")
                continue
            for effect in record.get("on_miss", []):
                _validate_effect(effect, "commitment:" + str(key), errors)
    return errors

func _validate_condition(raw: Variant, context: String, errors: Array[String]) -> void:
    if not (raw is Dictionary):
        errors.append(context + ": condition is not an object")
        return
    var c: Dictionary = raw
    if c.has("all") or c.has("any"):
        var key := "all" if c.has("all") else "any"
        if not (c[key] is Array) or c[key].is_empty():
            errors.append(context + ": " + key + " needs nonempty array")
        else:
            for nested in c[key]:
                _validate_condition(nested, context, errors)
        return
    if c.has("not"):
        _validate_condition(c["not"], context, errors)
        return
    if not (str(c.get("scope", "world")) in SCOPES):
        errors.append(context + ": unknown condition scope")
    if not (str(c.get("op", "eq")) in OPS):
        errors.append(context + ": unknown condition operator")
    if str(c.get("key", "")).is_empty():
        errors.append(context + ": missing condition key")
    if str(c.get("op", "eq")) in ["in", "not_in"] and not (c.get("value", null) is Array):
        errors.append(context + ": membership condition requires array")

func _validate_effect(raw: Variant, context: String, errors: Array[String]) -> void:
    if not (raw is Dictionary):
        errors.append(context + ": effect is not an object")
        return
    var e: Dictionary = raw
    var scope := str(e.get("scope", "world"))
    var op := str(e.get("op", "set"))
    if not (scope in SCOPES) or scope in ["clock", "turn", "operations"]:
        errors.append(context + ": unsupported effect scope " + scope)
    if not (op in ["set", "delta", "patch"]):
        errors.append(context + ": unsupported effect operation " + op)
    if op == "delta" and not (scope in ["relation", "resource"]):
        errors.append(context + ": delta only for relation/resource")
    if op == "patch" and scope != "commitment":
        errors.append(context + ": patch only for commitment")
    if str(e.get("key", "")).is_empty():
        errors.append(context + ": missing effect key")
    if op == "patch" and not (e.get("value", null) is Dictionary):
        errors.append(context + ": patch requires object value")
    if scope == "evidence" and not (e.get("value", null) is Dictionary):
        errors.append(context + ": evidence requires provenance object")

func fact(scope: String, key: String, actor: String = "player", target: String = "") -> Variant:
    match scope:
        "world": return world.get(key)
        "clock": return clock.get(key)
        "turn": return turn_context.get(key)
        "belief":
            var belief: Dictionary = beliefs.get(actor, {}).get(key, {})
            return belief.get("value")
        "history": return bool(history.get(actor, {}).get(key, false))
        "operations": return bool(operations.get(key, false))
        "relation": return relations.get(actor, {}).get(target, {}).get(key, 0)
        "resource": return resources.get(actor, {}).get(key, 0)
        "commitment": return commitments.get(key, {}).get("status")
        "evidence":
            var item: Dictionary = evidence.get(key, {})
            return item.get("observed_by", []).has(actor)
    return null

func condition_ok(c: Dictionary, acting: String = "player") -> bool:
    if c.has("all"):
        for nested in c["all"]:
            if not condition_ok(nested, acting): return false
        return true
    if c.has("any"):
        for nested in c["any"]:
            if condition_ok(nested, acting): return true
        return false
    if c.has("not"):
        return not condition_ok(c["not"], acting)
    var actor := str(c.get("actor", acting))
    var actual: Variant = fact(str(c.get("scope", "world")), str(c.get("key", "")), actor, str(c.get("target", "")))
    var expected: Variant = c.get("value", true)
    match str(c.get("op", "eq")):
        "eq": return actual == expected
        "neq": return actual != expected
        "not_true": return actual != true
        "in": return actual in expected
        "not_in": return not (actual in expected)
        "gt": return (actual is int or actual is float) and actual > expected
        "gte": return (actual is int or actual is float) and actual >= expected
        "lt": return (actual is int or actual is float) and actual < expected
        "lte": return (actual is int or actual is float) and actual <= expected
    return false

func can_use(id: String) -> Dictionary:
    if not actions.has(id):
        return {"ok": false, "reason": "unknown_action"}
    var action: Dictionary = actions[id]
    if bool(action.get("once", false)) and bool(operations.get(id, false)):
        return {"ok": false, "reason": "already_used"}
    var actor := str(action.get("actor", "player"))
    for c in action.get("requires", []):
        if not condition_ok(c, actor):
            return {"ok": false, "reason": "condition_not_met"}
    return {"ok": true}

func actions_for(context: String, actor: String = "player") -> Array[Dictionary]:
    var out: Array[Dictionary] = []
    for action in actions.values():
        if str(action.get("context", "")) == context and str(action.get("actor", "player")) == actor and bool(can_use(str(action["id"])).get("ok", false)):
            out.append(action)
    out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("order", 0)) < int(b.get("order", 0)))
    return out

func has_seen(actor: String, topic_id: String) -> bool:
    return bool(history.get(actor, {}).get(topic_id, false))

func record_seen(actor: String, topic_id: String) -> void:
    var topics: Dictionary = history.get(actor, {})
    topics[topic_id] = true
    history[actor] = topics

func belief_record(actor: String, key: String) -> Dictionary:
    return beliefs.get(actor, {}).get(key, {}).duplicate(true)

func _apply_effect(effect: Dictionary, actor: String) -> void:
    var scope := str(effect.get("scope", "world"))
    var key := str(effect.get("key", ""))
    var owner := str(effect.get("actor", actor))
    var target := str(effect.get("target", ""))
    var operation := str(effect.get("op", "set"))
    var value: Variant = effect.get("value", true)
    match scope:
        "world":
            world[key] = value
        "belief":
            var person: Dictionary = beliefs.get(owner, {})
            person[key] = {"value": value, "source": str(effect.get("source", "unspecified")), "confidence": str(effect.get("confidence", "reported"))}
            beliefs[owner] = person
        "history":
            if bool(value):
                record_seen(owner, key)
            else:
                var person: Dictionary = history.get(owner, {})
                person.erase(key)
                history[owner] = person
        "relation":
            var actor_relations: Dictionary = relations.get(owner, {})
            var axes: Dictionary = actor_relations.get(target, {})
            axes[key] = clampi(int(axes.get(key, 0)) + int(value), -100, 100) if operation == "delta" else clampi(int(value), -100, 100)
            actor_relations[target] = axes
            relations[owner] = actor_relations
        "resource":
            var available: Dictionary = resources.get(owner, {})
            available[key] = int(available.get(key, 0)) + int(value) if operation == "delta" else int(value)
            resources[owner] = available
        "commitment":
            if operation == "patch":
                var promise: Dictionary = commitments.get(key, {}).duplicate(true)
                for field in value.keys():
                    promise[field] = value[field]
                commitments[key] = promise
            else:
                commitments[key] = value.duplicate(true) if value is Dictionary else {"status": str(value)}
        "evidence":
            var item: Dictionary = value.duplicate(true)
            if not item.has("observed_by"): item["observed_by"] = [owner]
            if not item.has("source"): item["source"] = "unspecified"
            evidence[key] = item

func _apply_effects(effects: Array, actor: String) -> void:
    for raw in effects:
        _apply_effect(raw, actor)

func _record(kind: String, id: String, actor: String, visible_to: Array, payload: Dictionary = {}) -> Dictionary:
    var event: Dictionary = {"seq": event_log.size() + 1, "kind": kind, "id": id, "actor": actor,
        "day": int(clock.get("day", 2)), "period": int(clock.get("period", 0)),
        "visible_to": visible_to.duplicate(), "payload": payload.duplicate(true)}
    event_log.append(event)
    return event

func perform(id: String) -> Dictionary:
    var allowed := can_use(id)
    if not bool(allowed["ok"]): return allowed
    var action: Dictionary = actions[id]
    var actor := str(action.get("actor", "player"))
    if bool(action.get("once", false)):
        operations[id] = true
    if bool(action.get("topic", false)):
        record_seen(actor, str(action.get("topic_id", id)))
    _apply_effects(action.get("effects", []), actor)
    var visible: Array = action.get("visible_to", [actor])
    var entry := _record("action", id, actor, visible)
    var progressed: Array[Dictionary] = []
    for i in range(int(action.get("cost", 0))):
        progressed.append_array(advance_period("action:" + id))
    return {"ok": true, "action": id, "event": entry, "period_events": progressed}

func _intent_eligible(intent: Dictionary) -> bool:
    if bool(intent.get("once", false)) and bool(intent_fired.get(str(intent.get("id", "")), false)):
        return false
    var actor := str(intent.get("actor", ""))
    for cond in intent.get("requires", []):
        if not condition_ok(cond, actor):
            return false
    return true


func _event_payload(node: Dictionary, cause: String, outcome: String = "completed") -> Dictionary:
    var payload: Dictionary = {"cause": cause, "outcome": outcome}
    # Static authored presentation/diagnostic metadata; never inferred from
    # objective truth. Event visibility determines whether a player may read it.
    for field in ["scene_lines", "scene_order", "trace", "trace_order", "observation_line"]:
        if node.has(field):
            payload[field] = node[field].duplicate(true) if node[field] is Dictionary or node[field] is Array else node[field]
    return payload


func _run_period_rules(phase: String, cause: String, generated: Array[Dictionary]) -> void:
    for rule in period_rules:
        if str(rule.get("phase", "")) != phase or not _intent_eligible(rule):
            continue
        _apply_effects(rule.get("effects", []), "system")
        var id := str(rule.get("id", ""))
        if bool(rule.get("once", false)):
            intent_fired[id] = true
        var visible: Array = rule.get("visible_to", [])
        generated.append(_record("period_rule", id, "system", visible,
            _event_payload(rule, cause)))


func advance_period(cause: String = "wait") -> Array[Dictionary]:
    turn_context = {"cause": cause}
    # PLAN: choose one intended action per NPC from a shared, unmodified world.
    # RESOLVE: attempted actions can fail if another NPC changed the prerequisites.
    # This prevents earlier actors from silently influencing later actors' CHOICES.
    var generated: Array[Dictionary] = []
    var plans: Dictionary = {}
    _run_period_rules("before_intents", cause, generated)
    for actor in npc_roster:
        var chosen: Dictionary = {}
        for intent in intentions:
            if str(intent.get("actor", "")) == actor and _intent_eligible(intent):
                chosen = intent
                break # pre-sorted by priority, then stable ID
        plans[actor] = chosen

    for actor in npc_roster:
        var chosen: Dictionary = plans[actor]
        if chosen.is_empty():
            generated.append(_record("intent", "system.idle:" + actor, actor, [],
                {"cause": cause, "outcome": "idle"}))
            continue
        var id := str(chosen.get("id", ""))
        if not _intent_eligible(chosen):
            # Still ONE attempt this period; no magical replacement action.
            generated.append(_record("intent", id, actor, [],
                {"cause": cause, "outcome": "blocked"}))
            continue
        _apply_effects(chosen.get("effects", []), actor)
        intent_fired[id] = true
        var visible: Array = chosen.get("visible_to", [])
        generated.append(_record("intent", id, actor, visible,
            _event_payload(chosen, cause)))

    _run_period_rules("after_intents", cause, generated)
    clock["period"] = int(clock.get("period", 0)) + 1
    if int(clock["period"]) >= 4:
        clock["period"] = 0
        clock["day"] = int(clock.get("day", 2)) + 1
    _settle_commitments(generated)
    _run_period_rules("after_clock", cause, generated)
    generated.append(_record("time", "period_advanced", "system", ["player"], {"cause": cause}))
    turn_context.clear()
    return generated


func _settle_commitments(generated: Array[Dictionary]) -> void:
    for id in commitments.keys():
        var promise: Dictionary = commitments[id]
        if str(promise.get("status", "pending")) != "pending":
            continue
        var due := int(promise.get("due_day", 9999)) * 4 + int(promise.get("due_period", 3))
        var now := int(clock.get("day", 2)) * 4 + int(clock.get("period", 0))
        if now <= due: continue
        promise["status"] = "missed"
        commitments[id] = promise
        _apply_effects(promise.get("on_miss", []), "system")
        generated.append(_record("commitment", str(id), str(promise.get("owner", "player")),
            promise.get("visible_to", []), {"status": "missed"}))

func observed_events(actor: String = "player") -> Array[Dictionary]:
    var visible: Array[Dictionary] = []
    for event in event_log:
        if event.get("visible_to", []).has(actor):
            visible.append(event.duplicate(true))
    return visible

func actor_view(actor: String = "player") -> Dictionary:
    # Never expose world, hidden intent outcomes or other people's beliefs.
    var observed: Dictionary = {}
    for id in evidence.keys():
        var item: Dictionary = evidence[id]
        if item.get("observed_by", []).has(actor):
            observed[id] = item.duplicate(true)
    return {"clock": clock.duplicate(true), "beliefs": beliefs.get(actor, {}).duplicate(true),
        "history": history.get(actor, {}).duplicate(true), "evidence": observed,
        "resources": resources.get(actor, {}).duplicate(true), "events": observed_events(actor)}

func snapshot() -> Dictionary:
    # INTERNAL/SAVE ONLY. Never pass this into the player UI; includes objective truth.
    return {"schema_version": SCHEMA_VERSION, "world": world.duplicate(true), "clock": clock.duplicate(true),
        "beliefs": beliefs.duplicate(true), "relations": relations.duplicate(true),
        "resources": resources.duplicate(true), "commitments": commitments.duplicate(true),
        "evidence": evidence.duplicate(true), "history": history.duplicate(true),
        "operations": operations.duplicate(true), "intent_fired": intent_fired.duplicate(true),
        "event_log": event_log.duplicate(true)}

func restore(raw: Variant) -> bool:
    if not (raw is Dictionary) or int(raw.get("schema_version", -1)) != SCHEMA_VERSION:
        return false
    for field in ["world", "clock", "beliefs", "relations", "resources", "commitments", "evidence", "history", "operations", "intent_fired"]:
        if not (raw.get(field, null) is Dictionary): return false
    if not (raw.get("event_log", null) is Array): return false
    if int(raw["clock"].get("day", -1)) < 1 or int(raw["clock"].get("period", -1)) not in [0,1,2,3]:
        return false
    # Godot JSON parses all numbers as floats; recover integer gameplay fields.
    # Construct the whole candidate snapshot first so invalid saves never partly restore.
    var next_clock: Dictionary = raw["clock"].duplicate(true)
    next_clock["day"] = int(next_clock["day"])
    next_clock["period"] = int(next_clock["period"])
    var next_relations: Dictionary = raw["relations"].duplicate(true)
    for owner in next_relations.keys():
        if not (next_relations[owner] is Dictionary): return false
        for target in next_relations[owner].keys():
            var axes: Variant = next_relations[owner][target]
            if not (axes is Dictionary): return false
            for axis in axes.keys():
                if not (axes[axis] is int or axes[axis] is float): return false
                axes[axis] = int(axes[axis])
    var next_resources: Dictionary = raw["resources"].duplicate(true)
    for owner in next_resources.keys():
        if not (next_resources[owner] is Dictionary): return false
        for resource in next_resources[owner].keys():
            if not (next_resources[owner][resource] is int or next_resources[owner][resource] is float): return false
            next_resources[owner][resource] = int(next_resources[owner][resource])
    var next_commitments: Dictionary = raw["commitments"].duplicate(true)
    for id in next_commitments.keys():
        if not (next_commitments[id] is Dictionary): return false
        for k in ["due_day", "due_period"]:
            if next_commitments[id].has(k):
                next_commitments[id][k] = int(next_commitments[id][k])
    var next_events: Array[Dictionary] = []
    for raw_event in raw["event_log"]:
        if not (raw_event is Dictionary): return false
        var event: Dictionary = raw_event.duplicate(true)
        for k in ["seq", "day", "period"]:
            if not (event.get(k) is int or event.get(k) is float): return false
            event[k] = int(event[k])
        next_events.append(event)
    # Atomic swap only after the full snapshot is validated and normalized.
    world = raw["world"].duplicate(true)
    clock = next_clock
    beliefs = raw["beliefs"].duplicate(true)
    relations = next_relations
    resources = next_resources
    commitments = next_commitments
    evidence = raw["evidence"].duplicate(true)
    history = raw["history"].duplicate(true)
    operations = raw["operations"].duplicate(true)
    intent_fired = raw["intent_fired"].duplicate(true)
    event_log = next_events
    return true
