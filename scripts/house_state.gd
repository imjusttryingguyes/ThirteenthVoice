class_name HouseState
extends RefCounted
## Authoritative narrative state. UI never changes world fields itself.
const STORY_PATH := "res://story/house.json"
var story: Dictionary = {}
var world: Dictionary = {}
var knowledge: Dictionary = {}
var dialogue_history: Dictionary = {}
var operations: Dictionary = {}
var commitments: Dictionary = {}
var observations: Array[String] = []
var traces: Array[Dictionary] = []

func _init() -> void:
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(STORY_PATH))
    if raw is Dictionary:
        story = raw
    reset()

func reset() -> void:
    world = {
        "day": 2, "period": 0, "desk_searched": false,
        "nor_status": "waiting", "nor_permission": false,
        "nor_copy_mode": "none", "marta_guard": false,
        "ruta_present": true, "ruta_delegate": false,
        "ruta_accompanied": false, "formal_refused": false,
        "room": "hall", "transition_done": false
    }
    knowledge = {"father_arrest": true, "letter_missing": true}
    dialogue_history = {}
    operations = {}
    commitments = {"ruta_tomorrow": false, "ruta_met": false}
    observations = []
    traces = []

func has_knowledge(id: String) -> bool:
    return bool(knowledge.get(id, false))

func name_for(id: String) -> String:
    if id == "nor" and not has_knowledge("met_nor") and not has_knowledge("nor_identity"):
        return "Посетитель"
    if id == "ruta" and not has_knowledge("met_ruta") and not has_knowledge("ruta_identity"):
        return "Посетительница"
    return {"nor": "Юстен Нор", "ruta": "Рута Вейл", "marta": "Марта"}.get(id, id)

func period_name() -> String:
    return ["Утро", "День", "Вечер", "Ночь"][int(world["period"])]

func period_label() -> String:
    return "День %s · %s" % [world["day"], period_name()]

static func elapsed_period_caption(previous_period: int) -> String:
    # Narrate the period that was spent, NOT the new period in the header.
    var forms: Array[String] = ["утра", "дня", "вечера", "ночи"]
    if previous_period < 0 or previous_period >= forms.size():
        return "Ты проводишь время без особых распоряжений."
    return "Ты проводишь остаток %s без особых распоряжений." % forms[previous_period]

func is_here(context: String) -> bool:
    if context == "nor":
        return str(world["nor_status"]) in ["waiting", "contested", "admitted"]
    if context == "ruta":
        return bool(world["ruta_present"])
    return true

func lookup(scope: String, key: String) -> Variant:
    match scope:
        "world": return world.get(key)
        "knowledge": return knowledge.get(key, false)
        "history": return dialogue_history.get(key, false)
        "operations": return operations.get(key, false)
        "commitments": return commitments.get(key, false)
    return null

func _condition_ok(cond: Dictionary) -> bool:
    var actual: Variant = lookup(str(cond.get("scope", "world")), str(cond.get("key", "")))
    var expected: Variant = cond.get("value", true)
    match str(cond.get("op", "eq")):
        "eq": return actual == expected
        "neq": return actual != expected
        "not_true": return actual != true
        "in": return actual in expected
        "not_in": return actual not in expected
    return false

func can_use(action: Dictionary) -> bool:
    if action.is_empty():
        return false
    var id: String = str(action.get("id", ""))
    var ctx: String = str(action.get("context", ""))
    if bool(action.get("once", false)) and bool(operations.get(id, false)):
        return false
    if ctx in ["marta", "ruta", "nor"]:
        if not is_here(ctx):
            return false
        if not has_knowledge("met_" + ctx):
            return false
    for condition: Dictionary in action.get("requires", []):
        if not _condition_ok(condition):
            return false
    return true

func actions_for(context: String) -> Array[Dictionary]:
    var found: Array[Dictionary] = []
    for value: Variant in story.get("actions", []):
        var action: Dictionary = value
        if str(action.get("context", "")) == context and can_use(action):
            found.append(action)
    found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("order", 0)) < int(b.get("order", 0)))
    return found

func find_action(id: String) -> Dictionary:
    for value: Variant in story.get("actions", []):
        var a: Dictionary = value
        if str(a.get("id", "")) == id:
            return a
    return {}

func meet(context: String) -> String:
    var k := "met_" + context
    if has_knowledge(k):
        return ""
    knowledge[k] = true
    return str(story.get("introductions", {}).get(context, ""))

func _apply_effect(effect: Dictionary) -> void:
    var scope: String = str(effect.get("scope", "world"))
    var key: String = str(effect.get("key", ""))
    var value: Variant = effect.get("value", true)
    match scope:
        "world": world[key] = value
        "knowledge": knowledge[key] = value
        "commitments": commitments[key] = value
        "history": dialogue_history[key] = value

func use_action(id: String) -> Dictionary:
    var action: Dictionary = find_action(id)
    if not can_use(action):
        return {"error": "Мир изменился: это действие больше нельзя выполнить."}
    if bool(action.get("once", false)):
        operations[id] = true
    if bool(action.get("topic", false)):
        dialogue_history[id] = true
    # Compose the spoken witness testimony while the hero still lacks
    # knowledge that the testimony itself is supposed to establish.
    var response: String = str(action.get("response", ""))
    if id.begins_with("marta_after_"):
        response = _marta_witness_answer()
        # Different variants describe the same topic after knowledge changes.
        for sibling in ["marta_after_stranger", "marta_after_known", "marta_after_met"]:
            dialogue_history[sibling] = true
    for e: Dictionary in action.get("effects", []):
        _apply_effect(e)
    var cost: int = int(action.get("cost", 0))
    var scenes: Array[String] = []
    if cost > 0:
        scenes = advance_period(id)
    return {"response": response, "scenes": scenes, "cost": cost, "action": id}

func _marta_witness_answer() -> String:
    var lines: Array[String] = []
    # The spoken witness statement precedes the knowledge flags.
    if not has_knowledge("met_nor") and not has_knowledge("nor_identity"):
        lines.append("«Мужчину зовут Юстен Нор. Я помню его по прежним визитам к вашему отцу. Он служил в архивном управлении».")
        knowledge["nor_identity"] = true
    if str(world["nor_status"]) == "copied":
        lines.append("«Я видела, как Нор переписал часть реестра. Он сказал, что получил всё необходимое. Кому он понесёт бумаги — не знаю».")
        knowledge["nor_copy_witnessed"] = true
    elif str(world["nor_status"]) == "blocked":
        lines.append("«Я не пустила Нора к шкафам. Он ушёл сердитый и грозился жалобой. Надеюсь, вы подтвердите, что это был ваш приказ».")
        knowledge["nor_blocked_witnessed"] = true
    if not bool(world["ruta_present"]) and not has_knowledge("met_ruta") and not has_knowledge("ruta_identity"):
        lines.append("«Ещё была девушка. Представилась Рутой Вейл. Брата держат в тюрьме. Она ждала вас и ушла искать помощь в другом месте».")
        knowledge["ruta_identity"] = true
    return "\n\n".join(PackedStringArray(lines))

func advance_period(cause: String) -> Array[String]:
    if bool(world["transition_done"]):
        # Subsequent periods in this compact demo don't replay the same NPC plan.
        var later: Array[String] = ["Дом постепенно затихает. Сегодняшние посетители не вернулись, и у каждого из них теперь свои планы."]
        _tick_clock()
        return later
    var resolver := HouseIntents.new()
    var scenes: Array[String] = resolver.resolve(self, cause)
    world["transition_done"] = true
    _tick_clock()
    return scenes

func _tick_clock() -> void:
    world["period"] = int(world["period"]) + 1
    if int(world["period"]) >= 4:
        world["period"] = 0
        world["day"] = int(world["day"]) + 1
    if int(world["day"]) == 3 and int(world["period"]) == 1 and bool(commitments["ruta_tomorrow"]) and not bool(commitments["ruta_met"]):
        knowledge["ruta_missed"] = true
        observations.append("Ты не пришёл на обещанную встречу у тюрьмы. Рута не стала ждать весь день.")

func save_game() -> void:
    var f := FileAccess.open("user://varen_demo_save.json", FileAccess.WRITE)
    if f != null:
        f.store_string(JSON.stringify({"world":world, "knowledge":knowledge, "dialogue_history":dialogue_history, "operations":operations, "commitments":commitments, "observations":observations, "traces":traces}))
        f.close()

func load_game() -> bool:
    if not FileAccess.file_exists("user://varen_demo_save.json"):
        return false
    var v: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://varen_demo_save.json"))
    if not v is Dictionary:
        return false
    for field in ["world", "knowledge", "dialogue_history", "operations", "commitments"]:
        if not v.has(field):
            return false
    world = v["world"]
    knowledge = v["knowledge"]
    dialogue_history = v["dialogue_history"]
    operations = v["operations"]
    commitments = v["commitments"]
    observations.assign(v.get("observations", []))
    traces.assign(v.get("traces", []))
    return true
