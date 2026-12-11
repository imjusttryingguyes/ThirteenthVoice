extends SceneTree
## Contract: every registered NPC chooses exactly one intention each of four
## daily periods. All decisions use the same pre-tick world; outcomes may fail.
var passed := 0
var failed: Array[String] = []

func check(ok: bool, label: String) -> void:
    if ok:
        passed += 1
    else:
        failed.append(label)
        push_error("NPC TURN CONTRACT FAIL: " + label)

func fixture() -> Dictionary:
    return {
        "schema_version": 1,
        "actors": [{"id": "nor"}, {"id": "ruta"}, {"id": "marta"}],
        "initial": {"clock": {"day": 2, "period": 0},
            "world": {"slot": "free", "news_shared": false}},
        "actions": [],
        "intents": [
            {"id": "nor.claim", "actor": "nor", "priority": 10, "once": true,
                "requires": [{"scope": "world", "key": "slot", "value": "free"}],
                "effects": [{"scope": "world", "key": "slot", "value": "nor"}]},
            {"id": "ruta.claim", "actor": "ruta", "priority": 10, "once": true,
                "requires": [{"scope": "world", "key": "slot", "value": "free"}],
                "effects": [{"scope": "world", "key": "slot", "value": "ruta"}]},
            {"id": "marta.news", "actor": "marta", "priority": 100, "once": true,
                "visible_to": ["player"],
                "requires": [{"scope": "world", "key": "slot", "value": "nor"}],
                "effects": [{"scope": "world", "key": "news_shared", "value": true}]}
        ]
    }

func intentions_for(events: Array[Dictionary]) -> Dictionary:
    var out: Dictionary = {}
    for event in events:
        if event.get("kind") != "intent":
            continue
        var actor := str(event.get("actor", ""))
        out[actor] = out.get(actor, 0) + 1
    return out

func find_intent(events: Array[Dictionary], actor: String) -> Dictionary:
    for event in events:
        if event.get("kind") == "intent" and event.get("actor") == actor:
            return event
    return {}

func _initialize() -> void:
    var sim := NarrativeEngine.new()
    check(bool(sim.configure(fixture()).get("ok", false)), "three-NPC fixture is valid")
    check(sim.npc_roster == ["marta", "nor", "ruta"], "roster order deterministic")
    var first: Array[Dictionary] = sim.advance_period("wait")
    var counts := intentions_for(first)
    check(counts == {"marta": 1, "nor": 1, "ruta": 1}, "all NPCs choose exactly once")
    check(find_intent(first, "marta").get("payload", {}).get("outcome") == "idle",
        "Marta cannot react to an outcome before it occurs")
    check(find_intent(first, "nor").get("payload", {}).get("outcome") == "completed",
        "Nor succeeds in taking the registry")
    check(find_intent(first, "ruta").get("payload", {}).get("outcome") == "blocked",
        "Ruta's simultaneously chosen intention fails on conflict")
    check(sim.world["slot"] == "nor" and not bool(sim.world["news_shared"]),
        "conflicts do not execute two incompatible outcomes")
    check(not sim.intent_fired.has("ruta.claim"), "blocked intentions are not falsely completed")
    check(sim.actor_view("player")["events"].size() == 1,
        "unseen NPC intentions, including blocked attempts, remain private")
    check(sim.clock == {"day": 2, "period": 1}, "first period advances")

    var second: Array[Dictionary] = sim.advance_period("wait")
    check(intentions_for(second) == {"marta": 1, "nor": 1, "ruta": 1},
        "exactly one choice on second period too")
    check(find_intent(second, "marta").get("id") == "marta.news",
        "Marta reacts only during the following period")
    check(bool(sim.world["news_shared"]), "later intention changes world")
    check(find_intent(second, "nor").get("payload", {}).get("outcome") == "idle",
        "NPC with no eligible plan chooses idle explicitly")
    check(sim.actor_view("player")["events"].size() == 3,
        "only visible witness event and time progression revealed")

    for i in range(2):
        var events: Array[Dictionary] = sim.advance_period("wait")
        check(intentions_for(events) == {"marta": 1, "nor": 1, "ruta": 1},
            "all NPCs still tick in period " + str(i + 2))
    check(sim.clock == {"day": 3, "period": 0}, "four periods roll to the next day")

    var saved: Variant = JSON.parse_string(JSON.stringify(sim.snapshot()))
    var clone := NarrativeEngine.new()
    check(clone.configure(fixture()).get("ok", false) and clone.restore(saved),
        "per-period decisions survive save and restore")
    check(clone.snapshot() == sim.snapshot(), "snapshot contains deterministic NPC event history")
    for i in range(80):
        var events: Array[Dictionary] = sim.advance_period("wait")
        var twin: Array[Dictionary] = clone.advance_period("wait")
        check(intentions_for(events) == {"marta": 1, "nor": 1, "ruta": 1},
            "all actors advance on later periods " + str(i))
        check(events == twin, "saved game produces identical future period " + str(i))
    check(sim.clock == {"day": 23, "period": 0},
        "84 periods progress exactly 21 days without freezing NPC plans")
    check(sim.snapshot() == clone.snapshot(), "long-run simulation remains deterministic")

    var invalid: Dictionary = fixture()
    invalid["actors"].append({"id": "marta"})
    check(not NarrativeEngine.new().configure(invalid).get("ok", false),
        "duplicate actor IDs rejected")
    invalid = fixture()
    invalid["actors"] = ["nor"]
    check(not NarrativeEngine.new().configure(invalid).get("ok", false),
        "unstructured actor roster rejected")

    if failed.is_empty():
        print("NPC TURN CONTRACT TESTS PASSED: ", passed)
        quit(0)
    else:
        print("NPC TURN CONTRACT TESTS FAILED: ", failed.size(), " of ", passed + failed.size())
        quit(1)
