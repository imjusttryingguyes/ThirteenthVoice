extends SceneTree
## godot --headless --path . --fixed-fps 24 --script res://tests/marta_b7_encounter.gd
## To capture frames, run with a display and pass an output directory after --.

const SCENE := "res://scenes/StudyMartaEncounter.tscn"
const POSE := MartaEncounterMotion.State
var passed := 0
var failures: Array[String] = []
var game: Node3D
var motion: MartaEncounterMotion
var output := ""


func _initialize() -> void:
    call_deferred("_play")


func _check(ok: bool, message: String) -> void:
    if ok:
        passed += 1
    else:
        failures.append(message)
        push_error("B7 FAIL: " + message)


func _wait_frames(count: int) -> void:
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


func _mouse(at: Vector2, button: MouseButton, pressed: bool) -> void:
    var event := InputEventMouseButton.new()
    var local := DisplayServer.get_name() == "headless"
    var position := at if local else root.get_final_transform() * at
    event.position = position
    event.global_position = position
    event.button_index = button
    event.pressed = pressed
    if local:
        root.push_input(event, true)
    else:
        Input.parse_input_event(event)
        Input.flush_buffered_events()


func _click(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
    var hover := InputEventMouseMotion.new()
    hover.position = root.get_final_transform() * at
    hover.global_position = hover.position
    Input.parse_input_event(hover)
    _mouse(at, button, true)
    _mouse(at, button, false)


func _capture(label: String) -> void:
    if output.is_empty():
        return
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    _check(image != null and image.save_png(output.path_join(label + ".png")) == OK, label + " screenshot")


func _play() -> void:
    if not OS.get_cmdline_user_args().is_empty():
        output = OS.get_cmdline_user_args()[0]
        DirAccess.make_dir_recursive_absolute(output)
    var scene := load(SCENE) as PackedScene
    _check(scene != null, "playable scene loads")
    if scene == null:
        quit(1)
        return
    game = scene.instantiate() as Node3D
    root.add_child(game)
    current_scene = game
    await _wait_frames(3)
    motion = game.room.marta_motion
    _check(motion != null and motion.animation != null and motion.surface.skin != null,
            "B6 mesh, skin and AnimationPlayer are wired")
    if motion == null or motion.animation == null:
        quit(1)
        return
    _check(motion.get_skeleton().get_bone_count() == 16 and motion.surface.skin.get_bind_count() == 16,
            "16 imported bones and skin binds")
    var surface := motion.surface.mesh as ArrayMesh
    var triangles := 0
    for index in range(surface.get_surface_count()):
        triangles += surface.surface_get_array_index_len(index) / 3
    var material := surface.surface_get_material(1) as BaseMaterial3D
    _check(triangles == 209998 and material != null and material.albedo_texture != null,
            "original B6 triangle count and textured face material")
    var bounds := motion.surface.get_aabb()
    _check(absf(bounds.position.y) < .002 and is_equal_approx(game.room.marta_visual.scale.y, 1.0),
            "imported soles and metre scale")
    _check(motion.animation.current_animation == MartaEncounterMotion.IDLE_CLIP and motion.animation.is_playing(),
            "B6 idle plays on its imported rig")

    var origin: Vector3 = game.player.global_position
    var viewport_center := root.get_visible_rect().get_center()
    var graphical := DisplayServer.get_name() != "headless"
    await _wait_frames(16)
    _check(not game.marta_prompt.visible and motion.state == POSE.IDLE, "outside prompt and notice range")
    await _capture("01_study_overview")
    _tap(KEY_E)
    _check(not game.marta_dialogue.visible, "E cannot start a remote conversation")

    for _step in range(8):
        _click(viewport_center, MOUSE_BUTTON_WHEEL_UP)
    var blink := motion.surface.find_blend_shape_by_name(&"Blink")
    var blink_peak := 0.0
    for _frame in range(45):
        await process_frame
        if blink >= 0:
            blink_peak = maxf(blink_peak, motion.surface.get_blend_shape_value(blink))
    _check(blink_peak > .72 and motion.work_amount > .9 and motion.head_angle > 2.0,
            "idle has imported blink and a working pose")
    await _capture("02_marta_idle")
    for _step in range(2):
        _click(viewport_center, MOUSE_BUTTON_WHEEL_DOWN)

    _key(KEY_A, true)
    await _wait_frames(19)
    _check(game.player.global_position.distance_to(origin) > 2.0, "WASD moves the physical player")
    await _capture("03_player_approaching")
    await _wait_frames(11)
    _key(KEY_A, false)
    await _wait_frames(15)
    _check(motion.state == POSE.NOTICED and not game.marta_prompt.visible, "Marta notices before the prompt")
    _check(motion.head_offset.x > 2.0 and motion.head_angle < 25.0, "real head pose turns within B6 head limits")
    await _capture("05_acknowledgement")

    _key(KEY_W, true)
    await _wait_frames(12)
    _key(KEY_W, false)
    await _wait_frames(10)
    _check(game.marta_prompt.visible and game._marta_distance() <= game.TALK_DISTANCE,
            "nearby player gets the contextual prompt")
    await _capture("04_contextual_prompt")

    var before: Vector3 = game.player.global_position
    var exploration_zoom: float = game.camera_zoom
    var initial_period: int = game.state.world["period"]
    var initial_knowledge: Dictionary = game.state.knowledge.duplicate()
    _tap(KEY_E)
    await _wait_frames(20)
    _check(game.marta_dialogue.visible and not game.marta_prompt.visible and motion.state == POSE.CONVERSATION,
            "E starts one conversation, hides prompt, and sets conversation pose")
    await _capture("06_dialogue_camera")
    _key(KEY_W, true)
    _tap(KEY_E)
    await _wait_frames(16)
    _key(KEY_W, false)
    _check(game.player.global_position.distance_to(before) < .03 and game.route.is_empty(),
            "dialogue locks movement without teleporting")
    _check(root.gui_get_focus_owner() == game.marta_dialogue.options[0]
            and game.marta_dialogue.options.size() == 2, "camera settles and two choices have keyboard focus")
    _check(game.camera.size < 3.5 and game.camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "close orthographic framing")
    await _capture("07_dialogue_choices")
    await _wait_frames(35)

    var first: Button = game.marta_dialogue.options[0]
    if graphical:
        _click(first.get_global_rect().get_center())
    else:
        _tap(KEY_ENTER)
    await _wait_frames(12)
    var first_reply: String = game.marta_dialogue.line.text
    _check(first_reply.contains("Имена наугад"), "focused first choice plays response one")
    await _capture("08_first_response")
    await _wait_frames(72)

    _tap(KEY_2)
    await _wait_frames(12)
    var second_reply: String = game.marta_dialogue.line.text
    _check(second_reply.contains("Начните со стола") and first_reply != second_reply,
            "keyboard selects a distinct second reply")
    await _capture("09_second_response")
    await _wait_frames(68)
    var leave: Button = game.marta_dialogue.close_button
    if graphical:
        _click(leave.get_global_rect().get_center())
    else:
        _tap(KEY_ESCAPE)
    await _wait_frames(4)
    _check(not game.marta_dialogue.visible and motion.state == POSE.RETURNING
            and root.gui_get_focus_owner() == null, "closing restores movement and releases dialogue focus")
    _key(KEY_D, true)
    await _wait_frames(23)
    _key(KEY_D, false)
    await _wait_frames(9)
    _check(game.player.global_position.distance_to(before) > 2.0 and is_equal_approx(game.camera.size, exploration_zoom),
            "exploration movement and camera restored")
    _check(not game.marta_prompt.visible, "prompt clears after leaving range")
    _check(motion.state == POSE.IDLE, "after leaving, Marta returns to normal idle")
    await _capture("10_post_dialogue")
    if not output.is_empty():
        print("B7 COMPLETE LOOP AT FRAME ", Engine.get_process_frames())
    await _wait_frames(10)

    # Test a second route with a real NPC click, plus a degraded clip without eyelid tracks.
    var marta_at: Vector3 = game.room.marta_node.global_position
    _click(game.camera.unproject_position(marta_at + Vector3.UP * 1.15))
    await _wait_frames(40)
    _check(game.marta_dialogue.visible and game.marta_dialogue.line.text.contains("ещё"),
            "clicking Marta walks the A* path and opens a repeat conversation")
    _tap(KEY_ESCAPE)
    await _wait_frames(2)
    _check(not game.marta_dialogue.visible and game.current_context == "", "Esc closes repeat dialogue")
    _check(game.state.world["period"] == initial_period and game.state.knowledge == initial_knowledge,
            "prototype replies add no canon facts and spend no period")
    var idle := motion.animation.get_animation(MartaEncounterMotion.IDLE_CLIP)
    for track in range(idle.get_track_count() - 1, -1, -1):
        if idle.track_get_type(track) == Animation.TYPE_BLEND_SHAPE or str(idle.track_get_path(track)).ends_with(":head"):
            idle.remove_track(track)
    _tap(KEY_E)
    await _wait_frames(30)
    _check(game.marta_dialogue.visible and motion.head_angle > 1.0, "missing idle tracks still allow conversation and head motion")
    _tap(KEY_ESCAPE)
    await _wait_frames(3)

    # Put the test pawn beyond the front cone to exercise the rear and occlusion guards.
    game.player.global_position = marta_at + Vector3(0, 0, -1.65)
    await _wait_frames(24)
    _check(not game.marta_prompt.visible and motion.state != POSE.CONVERSATION
            and absf(motion.head_offset.x) < 15.0, "rear approach never forces a neck twist")
    game.player.global_position = marta_at + Vector3(-2.1, 0, .35)
    await _wait_frames(4)
    _check(not game.marta_prompt.visible, "no prompt through the desk")
    game.get_node("HouseAmbience").stop()
    game.queue_free()
    await _wait_frames(4)
    if failures.is_empty():
        print("MARTA B7 TESTS PASSED: ", passed)
        quit()
    else:
        print("MARTA B7 TESTS FAILED: ", ", ".join(failures))
        quit(1)
