extends SceneTree
## Gate 2b: old HouseIntents vs independent NarrativeEngine runs.
## Neither runtime may copy another runtime's outcome after a tick.
var passed := 0
var failures: Array[String] = []

func check(ok: bool, label: String) -> void:
    if ok:
        passed += 1
    else:
        failures.append(label)
        push_error("HOUSE INTENTS PARITY FAIL: " + label)

func assert_temporal(adapter: HouseNarrativeAdapter, id: String, label: String) -> void:
    var report := adapter.compare_temporal_dry_run(id)
    check(report.get("status") == "match",
        label + ": " + JSON.stringify(report))

func assert_wait(adapter: HouseNarrativeAdapter, label: String, cause: String = "wait") -> void:
    var report := adapter.compare_period_dry_run(cause)
    check(report.get("status") == "match",
        label + ": " + JSON.stringify(report))

func _initialize() -> void:
    var plain := HouseNarrativeAdapter.new()
    check(plain.build_result.get("ok", false), "canonical House NPC intent data is valid")
    check(plain.engine.npc_roster == ["nor", "ruta"], "both NPCs registered")
    check(plain.engine.intentions.size() == 11, "eleven authored choices for Nor and Ruta")
    check(plain.engine.period_rules.size() == 3, "cross-period consequences are data-driven")
    check(plain.engine.scenario.get("intents", []).size() == 11,
        "canonical intent rules loaded independently of legacy HouseIntents")
    assert_wait(plain, "no player intervention: Nor copies unseen, Ruta leaves")
    assert_temporal(plain, "desk_search", "search: Nor copies, hears papers, Ruta leaves")
    check(not plain.actor_view("player").has("world"), "private world inaccessible")
    check(not plain.actor_view("player").has("traces"), "private traces inaccessible")

    var supervised := HouseNarrativeAdapter.new()
    supervised.meet("nor")
    supervised.use_action("nor_allow")
    assert_temporal(supervised, "nor_supervise", "supervision: Nor observed copying")
    assert_wait(supervised, "admitted Nor copies unattended if player does not supervise")

    var refusal := HouseNarrativeAdapter.new()
    refusal.meet("nor")
    assert_temporal(refusal, "nor_formal", "formal refusal blocks Nor's registry access")
    refusal.use_action("nor_verbal_no")
    assert_temporal(refusal, "nor_formal", "contested visit can become formal refusal")

    var guard := HouseNarrativeAdapter.new()
    guard.meet("marta")
    guard.meet("nor")
    guard.use_action("nor_reason")
    guard.use_action("marta_guard")
    assert_wait(guard, "Marta blocks Nor; player hears the argument")
    assert_temporal(guard, "desk_search", "Marta blocks Nor during cabinet search")
    guard.meet("ruta")
    assert_temporal(guard, "ruta_go", "Marta blocks Nor unseen while player leaves with Ruta")

    var escorted := HouseNarrativeAdapter.new()
    escorted.meet("ruta")
    assert_temporal(escorted, "ruta_go", "Ruta leaves accompanied, Nor copies unseen")

    var delegated := HouseNarrativeAdapter.new()
    delegated.meet("ruta")
    delegated.use_action("ruta_delegate")
    assert_wait(delegated, "Ruta chooses independent family-letter collection")
    assert_temporal(delegated, "desk_search", "Ruta delegate spoken during cabinet search")

    var promised := HouseNarrativeAdapter.new()
    promised.meet("ruta")
    promised.use_action("ruta_promise")
    assert_wait(promised, "Ruta reminds hero about promised meeting")
    assert_temporal(promised, "desk_search", "search spends a period while Ruta expects tomorrow")
    promised.advance_period("wait")
    for i in range(4):
        assert_wait(promised, "promise while passing later periods " + str(i))
        promised.advance_period("wait")
    check(promised.legacy.world.get("day") == 3 and promised.legacy.world.get("period") == 1,
        "old runtime reached next-day afternoon")
    check(promised.legacy.knowledge.get("ruta_missed", false), "old runtime records missed promise")
    assert_wait(promised, "after promise missed: no double consequence or NPC activity")
    check(promised.availability_report().get("ok"), "all 28 action eligibilities still match after deadline")

    var no_return := HouseNarrativeAdapter.new()
    no_return.advance_period("wait")
    assert_wait(no_return, "quiet scene in next period preserved")
    for i in range(8):
        no_return.advance_period("wait")
    assert_wait(no_return, "quiet period again after crossing multiple days")

    var restored := HouseState.new()
    restored.world = promised.legacy.world.duplicate(true)
    restored.knowledge = promised.legacy.knowledge.duplicate(true)
    restored.dialogue_history = promised.legacy.dialogue_history.duplicate(true)
    restored.operations = promised.legacy.operations.duplicate(true)
    restored.commitments = promised.legacy.commitments.duplicate(true)
    restored.observations = promised.legacy.observations.duplicate()
    restored.traces = promised.legacy.traces.duplicate(true)
    var loaded := HouseNarrativeAdapter.new(restored)
    assert_wait(loaded, "restore old-style save and advance independently")
    check(loaded.availability_report().get("ok"), "restored availability parity retained")

    if failures.is_empty():
        print("HOUSE INTENTS PARITY TESTS PASSED: ", passed)
        quit(0)
    else:
        print("HOUSE INTENTS PARITY TESTS FAILED: ", failures.size(),
            " of ", passed + failures.size(), " | ",
            ", ".join(PackedStringArray(failures)))
        quit(1)
