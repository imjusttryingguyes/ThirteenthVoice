extends SceneTree
## Headless smoke, or graphical review with -- <output directory> [wide].

const SCENE := "res://scenes/StudyB8Blockout.tscn"
var game: Node3D
var study: StudyB8World
var output := ""
var wide := false
var capture_filter := ""
var passed := 0
var failures := 0


func _initialize() -> void:
    call_deferred("_play")


func _check(ok: bool, label: String) -> void:
    if ok:
        passed += 1
    else:
        failures += 1
        push_error("B8 FAIL: " + label)


func _frames(count: int) -> void:
    for _frame in range(count):
        await process_frame


func _key(code: Key, pressed: bool) -> void:
    var event := InputEventKey.new()
    event.keycode = code
    event.physical_keycode = code
    event.pressed = pressed
    Input.parse_input_event(event)
    Input.flush_buffered_events()


func _tap(code: Key) -> void:
    _key(code, true)
    _key(code, false)


func _click_at(point: Vector3) -> void:
    for down in [true, false]:
        var event := InputEventMouseButton.new()
        event.button_index = MOUSE_BUTTON_LEFT
        event.pressed = down
        event.position = game.camera.unproject_position(point)
        event.global_position = event.position
        root.push_input(event, true)


func _capture(label: String, wide_only := false) -> void:
    if output.is_empty() or wide_only != wide or (not capture_filter.is_empty() and capture_filter != label):
        return
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    # Canvas-items stretch can give the viewport a larger internal texture.
    # Match the saved image to the actual native window used by this run.
    if image != null and image.get_size() != root.size:
        image.resize(root.size.x, root.size.y, Image.INTERPOLATE_LANCZOS)
    _check(image != null and image.save_png(output.path_join(label + ".png")) == OK, label + " saved")


func _play() -> void:
    var args := OS.get_cmdline_user_args()
    if not args.is_empty():
        output = args[0]
        wide = args.size() > 1 and args[1] == "wide"
        capture_filter = args[2] if args.size() > 2 else ""
        root.size = Vector2i(1920, 1080) if wide else Vector2i(1366, 768)
        # Use the full framebuffer for the two review sizes, including the 1 px
        # discrepancy between the project and 16:9 aspect ratios.
        root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
        DirAccess.make_dir_recursive_absolute(output)
    var scene := load(SCENE) as PackedScene
    _check(scene != null, "separate scene loads")
    if scene == null:
        quit(1)
        return
    game = scene.instantiate() as Node3D
    root.add_child(game)
    current_scene = game
    await _frames(32)
    if not output.is_empty():
        var expected := Vector2i(1920, 1080) if wide else Vector2i(1366, 768)
        _check(root.size == expected, "native review window has the requested resolution")
    study = game.room as StudyB8World
    _check(study != null, "B8 layout is active")
    if study == null:
        quit(1)
        return
    var motion := study.marta_motion
    _check(motion != null and motion.animation.is_playing() and motion.get_skeleton().get_bone_count() == 16
            and study.marta_visual.scale.is_equal_approx(Vector3.ONE), "original animated Marta at metre scale")
    _check(study.get_node("EdricWritingDesk") is StaticBody3D and study.get_node("MainArchive") is StaticBody3D,
            "desk and archive have real collision volumes")
    _check(study.walkable(Vector2(4.49, 1.8)) and not study.walkable(Vector2(4.49, 0)),
            "the threshold opens where the east wall has its passage")

    var entry: Vector3 = StudyB8World.ENTRY
    var routes := {}
    var complete := true
    for context: String in ["door", "desk", "drawer", "marta", "ledger"]:
        routes[context] = _route([entry, study.targets[context]])
        complete = complete and not routes[context].is_empty()
    _check(complete, "A* connects the entrance to all five interaction targets")
    routes["loop"] = _route([Vector3(-1, 0, 1.0), Vector3(-3.5, 0, .5),
            Vector3(-3.5, 0, -2), Vector3(1.5, 0, -2), Vector3(1.5, 0, .5), Vector3(-1, 0, 1.0)])
    _check(not routes["loop"].is_empty(), "valid circuit on all sides of the desk")
    if not output.is_empty() and not wide:
        _write_plan(routes)
    if not output.is_empty() and not wide:
        await _detail("02_overview", Vector3(0, 1.37, 0), Vector3(14, 17, 17), 11.85)

    var original_knowledge: Dictionary = game.state.knowledge.duplicate()
    var original_period: int = game.state.world["period"]
    _key(KEY_A, true)
    await _frames(18)
    _key(KEY_A, false)
    _check(game.player.global_position.distance_to(entry) > 2.0, "keyboard physically moves the player")
    _key(KEY_W, true)
    await _frames(9)
    _key(KEY_W, false)
    await _frames(12)
    _check(game.marta_prompt.visible and motion.state == MartaEncounterMotion.State.NOTICED, "Marta reacts and can be addressed")
    await _capture("03_exploration_marta")
    _tap(KEY_E)
    await _frames(30)
    _check(game.marta_dialogue.visible and game.safe_panel.visible, "working B7 dialogue and separate safe-area overlay")
    _check_frame("right-hand approach")
    await _capture("04_dialogue_1366x768")
    await _capture("04b_dialogue_1920x1080", true)
    _tap(KEY_1)
    _check(game.marta_dialogue.line.text.contains("Имена наугад"), "existing reply one works")
    _tap(KEY_2)
    _check(game.marta_dialogue.line.text.contains("Начните со стола"), "existing reply two works")
    _tap(KEY_ESCAPE)
    await _frames(26)
    _check(not game.marta_dialogue.visible and not game.safe_panel.visible and is_zero_approx(game.camera.h_offset),
            "closing restores exploration framing")
    _check(game.state.knowledge == original_knowledge and game.state.world["period"] == original_period,
            "B8 conversation leaves story facts and period unchanged")

    var drawer: Node3D = study.drawer
    _click_at(drawer.global_position + Vector3(0, 0, .219))
    await _frames(42)
    _check(game.current_context == "drawer", "click on the real drawer walks to its examination point")
    if game.current_context == "drawer" and game.choices.get_child_count() > 0:
        var option := game.choices.get_child(0) as Button
        option.grab_focus()
        _tap(KEY_ENTER)
    await _frames(22)
    _check(game.drawer_opened and drawer.position.z > StudyB8World.DRAWER_REST + .31,
            "HouseState action opens the 3D drawer")
    _tap(KEY_ESCAPE)
    await _frames(4)
    if not output.is_empty() and not wide:
        game.canvas.hide()
        await _detail("06_desk_drawer", Vector3(-1.02, .65, -.28), Vector3(-1.5, 2.0, 4.8), 3.7)
        game.canvas.show()

    _click_at(Vector3(1.76, 1.14, -2.87))
    await _frames(59)
    _check(game.current_context == "ledger", "archive inspection is accessible around the desk")
    _tap(KEY_ESCAPE)
    await _frames(10)
    if not output.is_empty() and not wide:
        await _detail("07_archive", Vector3(1.55, 1.52, -3.02), Vector3(.75, .95, 5.3), 3.7)

    game._walk_to(Vector3(-.73, 0, 1.47))
    await _frames(48)
    _tap(KEY_E)
    await _frames(30)
    _check(game.marta_dialogue.visible, "second approach from the other side opens dialogue")
    if game.marta_dialogue.visible:
        _check_frame("left-hand approach")
        _tap(KEY_ESCAPE)
        await _frames(28)

    var original_key := study.window_key.light_energy
    if not output.is_empty() and not wide:
        game.canvas.hide()
        await _detail("lighting_a", Vector3(-.74, 1.25, -.92), Vector3(5.25, 4.45, 5.8), 6.9)
    _tap(KEY_L)
    _check(study.window_key.light_energy < original_key and study.desk_lamp.light_energy > 2.0,
            "second lighting proposal switches the source hierarchy")
    if not output.is_empty() and not wide:
        await _detail("lighting_b", Vector3(-.74, 1.25, -.92), Vector3(5.25, 4.45, 5.8), 6.9)
        print("B8 RENDER ", root.get_texture().get_size(), " draws ",
                Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
    game.get_node("HouseAmbience").stop()
    game.queue_free()
    await _frames(5)
    print("B8 STUDY TESTS ", "PASSED: " if failures == 0 else "FAILED: ", passed, " checks, ", failures, " failures")
    quit(0 if failures == 0 else 1)


func _check_frame(label: String) -> void:
    var viewport := root.get_visible_rect().size
    var face: Vector2 = game.camera.unproject_position(study.marta_visual.global_position + Vector3(0, 1.54, .085))
    var visitor: Vector2 = game.camera.unproject_position(game.player.global_position + Vector3(0, 1.53, 0))
    print("B8 FRAMING ", label, " window ", root.size, ", framebuffer ", root.get_texture().get_size(),
            ", Marta ", face / viewport, ", player ", visitor / viewport)
    _check(face.x / viewport.x > .07 and face.x / viewport.x < .54 and face.y / viewport.y < .56
            and visitor.x / viewport.x > .06 and visitor.x / viewport.x < .61
            and visitor.distance_to(face) > viewport.x * .075, label + " keeps both faces within the gameplay area")


func _detail(label: String, focus: Vector3, offset: Vector3, zoom: float) -> void:
    var view := Camera3D.new()
    view.projection = Camera3D.PROJECTION_ORTHOGONAL
    view.size = zoom
    game.add_child(view)
    view.position = focus + offset
    view.look_at(focus)
    view.make_current()
    await _frames(4)
    await _capture(label)
    game.camera.make_current()
    view.queue_free()
    await _frames(4)


func _route(points: Array[Vector3]) -> Array:
    var result := []
    for index in range(1, points.size()):
        var cells: Array[Vector2i] = game.grid.get_id_path(game._safe_cell(points[index - 1]), game._safe_cell(points[index]))
        if cells.is_empty():
            return []
        for cell in cells:
            result.append([cell.x * game.CELL, cell.y * game.CELL])
    return result


func _rect(rect: Rect2) -> Array:
    return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]


func _write_plan(routes: Dictionary) -> void:
    # Export measurements and A* geometry so the review plan follows the scene.
    var bounds := []
    for obstacle in study.obstacles:
        bounds.append(_rect(obstacle))
    var targets := {}
    for context: String in study.targets:
        var at: Vector3 = study.targets[context]
        targets[context] = [at.x, at.z]
    var file := FileAccess.open(output.path_join("plan.json"), FileAccess.WRITE)
    file.store_string(JSON.stringify({
        "room": _rect(StudyB8World.ROOM), "height": StudyB8World.ROOM_HEIGHT,
        "rug": _rect(StudyB8World.RUG_PLAN), "window": [StudyB8World.WINDOW.x, StudyB8World.WINDOW_SIZE.x],
        "door": [StudyB8World.DOOR.y, StudyB8World.DOOR_SIZE.x],
        "entry": [StudyB8World.ENTRY.x, StudyB8World.ENTRY.z],
        "marta": [StudyB8World.MARTA.x, StudyB8World.MARTA.z], "obstacles": bounds,
        "targets": targets, "routes": routes,
    }, "  "))
