extends SceneTree
## Run: godot --headless --path . --script res://tests/narrative_engine_headless.gd
## Three unrelated situations validate the system without reusing a room-specific script.
var passed: int = 0
var failed: Array[String] = []

func check(condition: bool, label: String) -> void:
    if condition:
        passed += 1
    else:
        failed.append(label)
        push_error("NARRATIVE ENGINE FAIL: " + label)

func make_engine(data: Dictionary) -> NarrativeEngine:
    var engine := NarrativeEngine.new()
    var result: Dictionary = engine.configure(data)
    check(bool(result.get("ok", false)), "valid schema loads: " + str(data.get("initial", {}).get("world", {})))
    return engine

func _initialize() -> void:
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://story/narrative_engine_fixtures.json"))
    check(raw is Dictionary, "fixtures readable")
    if not (raw is Dictionary):
        quit(1)
        return
    var fixtures: Dictionary = raw["cases"]

    # 1 — objective truth / mistaken NPC belief / player evidence / contextual dialogue history
    var study := make_engine(fixtures["study"])
    check(study.fact("world", "letter_holder") == "royal_archive", "objective location held by engine")
    check(study.fact("belief", "suspect", "marta") == "a_royal_guard", "Marta may believe something different")
    check(study.fact("belief", "suspect") == null, "player not gifted Marta's private belief")
    check(not study.actor_view("player").has("world"), "actor view does not expose objective hidden world")
    check(not bool(study.can_use("study.open_secret")["ok"]), "unseen inventory locks investigation")
    check(bool(study.perform("study.read_inventory").get("ok", false)), "study inventory usable")
    check(study.fact("evidence", "inventory"), "source-backed evidence visible to player")
    check(not bool(study.can_use("study.confront_marta")["ok"]), "no confrontation before additional clues")
    check(bool(study.perform("study.open_secret").get("ok", false)), "hidden compartment accessible after inventory")
    check(study.fact("evidence", "envelope_imprint"), "imprint evidence recorded")
    check(study.fact("world", "letter_holder") == "royal_archive", "investigation cannot rewrite truth")
    check(not bool(study.can_use("study.confront_marta")["ok"]), "Marta must first reveal her position")
    check(bool(study.perform("study.ask_marta").get("ok", false)), "conversation can be heard")
    check(study.has_seen("player", "marta.raid"), "topic history tracks stable ID")
    check(study.fact("belief", "marta_suspects_guard"), "reported testimony becomes player's belief")
    check(study.belief_record("player", "marta_suspects_guard").get("source") == "marta_testimony", "testimony provenance retained")
    check(study.can_use("study.ask_marta")["ok"], "seen topic stays repeatable")
    check(study.can_use("study.confront_marta")["ok"], "confrontation unlocks through combined evidence")
    study.perform("study.confront_marta")
    check(int(study.fact("relation", "trust", "marta", "player")) == -2, "relation consequence is separate from knowledge")
    check(not study.can_use("study.confront_marta")["ok"], "once action cannot be repeated")
    check(study.fact("clock", "period") == 0, "free investigation does not consume time")

    # Rebuild the same state from JSON save, including history, provenance and hidden world.
    var saved: Variant = JSON.parse_string(JSON.stringify(study.snapshot()))
    var restored := make_engine(fixtures["study"])
    check(restored.restore(saved), "snapshot restores after JSON serialization")
    var after_restore: Dictionary = restored.snapshot()
    var before_save: Dictionary = study.snapshot()
    if after_restore != before_save:
        for field in before_save.keys():
            if after_restore.get(field) != before_save.get(field):
                print("ROUNDTRIP FIELD DIFFERENCE: ", field,
                    " expected=", JSON.stringify(before_save[field]),
                    " actual=", JSON.stringify(after_restore.get(field)))
    check(after_restore == before_save, "snapshot round-trip exactly reproduces entire state")
    var before: Dictionary = restored.snapshot()
    check(not restored.restore({"schema_version": 99}), "incompatible saves rejected")
    check(restored.snapshot() == before, "failed restore is non-destructive")
    restored.reset()
    check(not restored.has_seen("player", "marta.raid"), "fresh game resets seen history")

    # 2 — same objective action, but player absent/present => different knowledge.
    var unseen := make_engine(fixtures["nor_ruta"])
    check(not unseen.actor_view("player").has("world"), "NPC scenario also hides world truth")
    check(unseen.can_use("ruta.help")["ok"], "Ruta request available")
    unseen.perform("ruta.help") # spends a period; Nor independently copies the register.
    check(unseen.fact("world", "nor_copy") == "unattended", "Nor independently copies when player helps Ruta")
    check(unseen.fact("world", "ruta_status") == "helped", "Ruta help prevents her departure")
    check(unseen.fact("belief", "registry_was_copied") == null, "unobserved Nor copy not player knowledge")
    check(unseen.fact("belief", "registry_was_copied", "marta") == true, "Marta as witness has knowledge")
    var revealed := false
    for event in unseen.actor_view("player")["events"]:
        if event.get("id") == "nor.copy_when_unsupervised": revealed = true
    check(not revealed, "private NPC event never leaks through player view")
    check(unseen.can_use("marta.testimony")["ok"], "witness can testify after NPC event")
    unseen.perform("marta.testimony")
    check(unseen.belief_record("player", "registry_was_copied")["source"] == "marta_testimony", "indirect evidence attributed to witness")

    var supervised := make_engine(fixtures["nor_ruta"])
    supervised.perform("nor.supervise")
    check(supervised.fact("world", "nor_copy") == "supervised", "player supervision changes objective outcome")
    check(supervised.belief_record("player", "registry_was_copied")["source"] == "direct_observation", "direct experience distinguished from hearsay")
    check(supervised.fact("world", "ruta_status") == "left", "Ruta acts independently when player ignores her")
    check(supervised.fact("clock", "period") == 1, "cost-one action spends one period")
    check(supervised.fact("resource", "political_capital") == 1, "resource spending works")
    supervised.advance_period("wait")
    check(supervised.fact("world", "nor_copy") == "supervised", "NPC intent never overrides completed action")

    # 3 — delayed consequences across midnight and alternate promise fulfillment.
    var missed := make_engine(fixtures["deadline"])
    missed.advance_period("wait")
    check(missed.fact("clock", "day") == 3 and missed.fact("clock", "period") == 0, "night becomes next morning")
    check(missed.fact("commitment", "meet_ruta") == "pending", "promise not missed at deadline itself")
    missed.advance_period("wait")
    check(missed.fact("commitment", "meet_ruta") == "missed", "promise breaks after missed window")
    check(int(missed.fact("relation", "trust", "ruta", "player")) == -3, "missed promise has consequence")
    var notified := false
    for event in missed.observed_events():
        if event.get("kind") == "commitment" and event.get("id") == "meet_ruta": notified = true
    check(notified, "player sees only the visible broken promise")
    missed.advance_period("wait")
    check(int(missed.fact("relation", "trust", "ruta", "player")) == -3, "missed promise resolves exactly once")

    var kept := make_engine(fixtures["deadline"])
    kept.advance_period("wait")
    check(kept.can_use("ruta.keep_promise")["ok"], "promised visit unlocked only on valid morning")
    kept.perform("ruta.keep_promise")
    kept.advance_period("wait")
    check(kept.fact("commitment", "meet_ruta") == "fulfilled", "kept promise remains fulfilled")
    check(int(kept.fact("relation", "trust", "ruta", "player")) == 0, "no penalty after fulfilled promise")

    # Invalid data rejects atomically rather than becoming a silent dead quest.
    var broken: Dictionary = fixtures["study"].duplicate(true)
    broken["actions"].append({"id":"study.read_inventory","context":"desk","effects":[{"scope":"moon","key":"x","value":true}]})
    var errors: Dictionary = NarrativeEngine.new().configure(broken)
    check(not errors["ok"] and errors["errors"].size() >= 2, "duplicate and invalid scope rejected in authoring validation")

    if failed.is_empty():
        print("NARRATIVE ENGINE TESTS PASSED: ", passed)
        quit(0)
    else:
        print("NARRATIVE ENGINE TESTS FAILED: ", failed.size(), " of ", passed + failed.size())
        quit(1)
