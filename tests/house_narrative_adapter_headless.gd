extends SceneTree
## Gate 1: independent HouseState & NarrativeEngine action eligibility / cost-0
## effects. The adapter intentionally delegates time, NPC intentions and witness
## testimony to HouseState until separate parity tests prove them equivalent.
var checks := 0
var problems: Array[String] = []
var probes := 0
var deferred: Dictionary = {}

func check(ok: bool, title: String) -> void:
    if ok:
        checks += 1
    else:
        problems.append(title)
        push_error("HOUSE ADAPTER FAIL: " + title)

func ids(actions: Array[Dictionary]) -> Array[String]:
    var result: Array[String] = []
    for action in actions:
        result.append(str(action.get("id", "")))
    result.sort()
    return result

func audit(b: HouseNarrativeAdapter, label: String) -> void:
    var report := b.availability_report()
    check(bool(report.get("ok", false)), label + " eligible parity: " + JSON.stringify(report.get("mismatches", [])))
    check(int(report.get("checked", 0)) == b.legacy.story.get("actions", []).size(),
        label + " all authoring actions covered")
    for context in ["desk", "drawer", "marta", "nor", "ruta", "toy", "portrait", "window", "ledger", "door"]:
        check(ids(b.legacy.actions_for(context)) == ids(b.engine.actions_for(context)),
            label + " " + context + " available action IDs match")
    for action in b.legacy.story.get("actions", []):
        if not b.legacy.can_use(action):
            continue
        var id := str(action["id"])
        var result := b.compare_action_dry_run(id)
        match str(result.get("status", "")):
            "match":
                probes += 1
            "unsupported":
                var reason := str(result.get("reason", ""))
                check(reason in ["temporal_NPC_intents_not_migrated", "dynamic_witness_testimony_not_migrated"],
                    "only documented nonmigrated mechanics deferred: " + id)
                deferred[id] = reason
            _:
                check(false, label + " " + id + " independently diverges: " + JSON.stringify(result))

func _initialize() -> void:
    var base := HouseNarrativeAdapter.new()
    check(base.build_result.get("ok", false), "story/house.json translated and schema validated")
    check(base.engine.actions.size() == 28, "all 28 real authored actions translated")
    check(not base.actor_view("player").has("world"), "player projection cannot reveal world truth")
    check(not base.actor_view("player").has("traces"), "legacy hidden NPC traces not leaked into UI")
    check(base.engine.event_log.is_empty(), "legacy objective traces are not mislabeled as visible events")
    audit(base, "initial")
    check(base.compare_action_dry_run("desk_look").get("status") == "match",
        "desk inspection effect can be executed independently")
    var unavailable := base.use_action("marta_guard")
    check(unavailable.has("error"), "unavailable action rejects without mutation")
    check(base.legacy.operations.is_empty(), "rejected action does not mark operation")

    base.meet("marta")
    audit(base, "met marta")
    check(not base.meet("marta").contains("Марта служит"), "repeating meet has no introduction")
    check(base.use_action("marta_raid").get("action") == "marta_raid", "Marta raid topic executes via adapter")
    check(base.engine.has_seen("player", "marta_raid"), "seen topics mirror into unified engine")
    check(base.engine.can_use("marta_raid").get("ok"), "seen topic can still be selected")
    check(base.use_action("marta_adela").get("action") == "marta_adela", "Marta explains Adela")
    check(base.engine.fact("belief", "adela_departed") == true, "legacy knowledge available in player projection")
    check(base.engine.belief_record("player", "adela_departed").get("source") == "legacy_unattributed",
        "legacy unknown witness source is NOT invented")
    audit(base, "marta conversation")

    base.meet("nor")
    audit(base, "met nor")
    check(base.use_action("nor_reason").get("action") == "nor_reason", "Nor purpose testimony")
    check(base.legacy.can_use(base.legacy.find_action("marta_guard")),
        "Marta guard unlocked by Nor testimony")
    check(base.compare_action_dry_run("marta_guard").get("status") == "match",
        "guard decision gives matching local world effect in independent engine")
    check(base.use_action("marta_guard").get("action") == "marta_guard", "Marta instructed to guard")
    check(base.engine.operations.get("marta_guard") == true, "one-time operation mirrored")
    check(not base.engine.can_use("marta_guard").get("ok"), "one-time action does not reappear")
    check(base.compare_action_dry_run("desk_search").get("status") == "unsupported",
        "time-cost action explicitly unsupported in independent parity, not false green")
    check(base.use_action("desk_search").get("action") == "desk_search",
        "legacy clock and NPC resolver still execute during bridge")
    check(base.legacy.world["nor_status"] == "blocked", "Marta stopped Nor while hero searched")
    check(base.engine.world["nor_status"] == "blocked", "result projected to shadow")
    check(base.engine.clock["period"] == 1, "legacy time synced to core")
    audit(base, "Nor blocked")
    check(base.compare_action_dry_run("marta_after_met").get("status") == "unsupported",
        "dynamic witness topic explicitly excluded from static effects parity")
    check(base.use_action("marta_after_met").get("action") == "marta_after_met",
        "legacy witness text and dynamic side effects retained")
    check(base.engine.fact("belief", "nor_blocked_witnessed") == true,
        "witness-dependent knowledge mirrored after legacy action")
    check(base.engine.has_seen("player", "marta_after_known"),
        "related testimony topic history variants preserved")
    audit(base, "after Marta witness")

    # Parallel paths: supervision causes a different world outcome from neglect.
    var supervised := HouseNarrativeAdapter.new()
    supervised.meet("nor")
    supervised.use_action("nor_allow")
    audit(supervised, "Nor admitted")
    supervised.use_action("nor_supervise")
    check(supervised.legacy.world["nor_copy_mode"] == "supervised",
        "original supervised-copy outcome retained")
    check(supervised.engine.fact("belief", "saw_copy") == true,
        "direct observation from HouseState mirrored")
    supervised.meet("marta")
    audit(supervised, "supervised witness conditions")
    check(not supervised.engine.can_use("marta_after_met").get("ok"),
        "supervised Nora copy does not unlock absence testimony")

    var unattended := HouseNarrativeAdapter.new()
    unattended.use_action("desk_search")
    check(unattended.legacy.world["nor_copy_mode"] == "unattended", "Nor acted unseen during desk search")
    check(unattended.engine.fact("belief", "nor_identity") == false,
        "knowledge not magically granted by objective unattended action")
    unattended.meet("marta")
    audit(unattended, "unattended before witness")
    check(unattended.use_action("marta_after_stranger").get("action") == "marta_after_stranger",
        "unidentified visitor named by Marta")
    check(unattended.engine.fact("belief", "nor_identity") == true,
        "identity known only after testimony")
    check(unattended.engine.fact("belief", "nor_copy_witnessed") == true,
        "witness-only fact transferred")
    audit(unattended, "unattended after witness")

    # Meeting Ruta, promise, off-screen departure and cross-day missed window.
    var promise := HouseNarrativeAdapter.new()
    promise.meet("ruta")
    audit(promise, "Ruta present")
    check(promise.compare_action_dry_run("ruta_promise").get("status") == "match",
        "legacy commitment flag effect independently matches")
    promise.use_action("ruta_promise")
    check(promise.legacy.commitments["ruta_tomorrow"] == true, "promise persists in legacy")
    check(promise.engine.world.get("__legacy_commitment_ruta_tomorrow") == true,
        "Boolean legacy promise projected, not confused with structured commitments")
    promise.advance_period("wait") # Ruta leaves, Nor has his own plan.
    check(promise.legacy.world["ruta_present"] == false, "Ruta departed without player intervention")
    check(promise.engine.world["ruta_present"] == false, "offscreen departure projected")
    audit(promise, "Ruta left")
    for i in range(4):
        promise.advance_period("wait")
    check(promise.legacy.world["day"] == 3 and promise.legacy.world["period"] == 1,
        "five ticks arrive at next-day afternoon")
    check(promise.legacy.knowledge.get("ruta_missed", false), "missed meeting has old scripted consequence")
    check(promise.engine.fact("belief", "ruta_missed") == true, "cross-day missed flag projected")
    audit(promise, "missed promise")

    # Both systems may be re-synchronized after a loaded legacy save.
    var loaded := HouseState.new()
    loaded.world = promise.legacy.world.duplicate(true)
    loaded.knowledge = promise.legacy.knowledge.duplicate(true)
    loaded.dialogue_history = promise.legacy.dialogue_history.duplicate(true)
    loaded.operations = promise.legacy.operations.duplicate(true)
    loaded.commitments = promise.legacy.commitments.duplicate(true)
    var replay := HouseNarrativeAdapter.new(loaded)
    check(replay.availability_report().get("ok"), "adapter can attach to a restored legacy state")
    check(replay.engine.fact("belief", "ruta_missed") == true, "loaded knowledge remains visible")

    check(probes >= 15, "at least 15 free-action independent probes ran")
    check(deferred.has("desk_search") and deferred.has("marta_after_met") and deferred.has("nor_supervise"),
        "important unresolved time and witness behavior explicitly tracked")
    print("HOUSE ADAPTER PARITY REPORT: independent_free_probes=", probes,
        " deferred_features=", JSON.stringify(deferred),
        " legacy_actions=", base.legacy.story.get("actions", []).size())
    if problems.is_empty():
        print("HOUSE ADAPTER PARITY TESTS PASSED: ", checks)
        quit(0)
    else:
        print("HOUSE ADAPTER PARITY TESTS FAILED: ", problems.size(), " of ", checks + problems.size(),
            " | ", ", ".join(PackedStringArray(problems)))
        quit(1)
