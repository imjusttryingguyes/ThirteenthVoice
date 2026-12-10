extends SceneTree
## Run: godot --headless --path . --script res://tests/varen_2d_headless.gd
var passed := 0
var failed: Array[String] = []

func check(value: bool, name: String) -> void:
    if value:
        passed += 1
    else:
        failed.append(name)
        push_error("VAREN 2D FAIL: " + name)

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var packed: PackedScene = load("res://scenes/2d/VarenMorning.tscn")
    check(packed != null, "new independent 2D scene loads")
    if packed == null:
        quit(1)
        return
    var game: Node = packed.instantiate()
    root.add_child(game)
    await process_frame
    var map: Node2D = game.get("room_map") as Node2D
    var state: HouseState = game.get("state") as HouseState
    check(game is Node2D, "2D scene instead of 3D scene")
    check(map != null, "walkable map exists")
    check(state != null, "existing narrative HouseState reused")
    if map == null or state == null:
        quit(1)
        return

    check(not bool(map.call("cell_valid", Vector2i(6, 2))), "dividing wall blocks movement")
    check(bool(map.call("cell_valid", Vector2i(6, 4))), "door between two rooms opens")
    check(not bool(map.call("cell_valid", Vector2i(10, 5))), "desk blocks floor")
    var path: Array = map.call("find_path", Vector2i(3, 6), Vector2i(9, 3))
    check(not path.is_empty(), "route exists from hall to study")
    check(path.has(Vector2i(6, 4)), "route goes through real doorway")

    game.call("_start_demo")
    await process_frame
    var arrivals: Array[String] = []
    map.arrived_at.connect(func(id: String) -> void: arrivals.append(id))
    map.call("goto_hotspot", "ledger")
    check(map.get("route").size() > 0, "click-to-approach routes to registry")
    for i in range(200):
        map.call("_process", 0.10)
        if map.get("route").is_empty():
            break
    check(arrivals.has("ledger"), "approach emits interaction upon arrival")
    check(int(map.get("player_cell").x) >= 7, "player walks into study")

    # The 2D layer must not give new knowledge or reimplement the narrative.
    check(not state.has_knowledge("nor_identity"), "unmet visitor name stays secret")
    check(str(state.name_for("nor")) == "Посетитель", "unknown label on physical map")
    var time_before: int = int(state.world["period"])
    state.meet("marta")
    state.use_action("marta_raid")
    check(int(state.world["period"]) == time_before, "free dialogue does not advance time")
    var options: Array[Dictionary] = state.actions_for("marta")
    check(options.size() > 0, "Marta dialogue comes from existing action registry")

    var observed := HouseState.new()
    observed.meet("nor")
    observed.use_action("nor_allow")
    observed.use_action("nor_supervise")
    check(str(observed.world["nor_copy_mode"]) == "supervised", "supervised copy outcome preserved")
    check(observed.has_knowledge("saw_copy"), "supervised knowledge preserved")

    var unattended := HouseState.new()
    unattended.use_action("desk_search")
    check(str(unattended.world["nor_copy_mode"]) == "unattended", "unattended copy outcome preserved")
    check(not unattended.has_knowledge("saw_copy"), "no invented direct knowledge")
    check(not unattended.has_knowledge("nor_identity"), "identity remains hidden in absence")

    game.queue_free()
    await process_frame
    if failed.is_empty():
        print("VAREN 2D TESTS PASSED: ", passed)
        quit(0)
    else:
        print("VAREN 2D TESTS FAILED: ", failed.size(), " | ", ", ".join(PackedStringArray(failed)))
        quit(1)
