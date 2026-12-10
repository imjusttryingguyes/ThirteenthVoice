extends "res://tests/marta_b7_perf.gd"

const COMPACT := "res://scenes/StudyB8B1Compact.tscn"


func _benchmark() -> void:
    if DisplayServer.get_name() == "headless":
        push_error("The desk benchmark requires a rendered viewport.")
        quit(1)
        return
    root.size = Vector2i(1366, 768)
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    Engine.max_fps = 0
    var start := Time.get_ticks_usec()
    var scene := load(COMPACT) as PackedScene
    var loaded := Time.get_ticks_usec()
    var game := scene.instantiate()
    root.add_child(game)
    current_scene = game
    var ready := Time.get_ticks_usec()
    await RenderingServer.frame_post_draw
    print(JSON.stringify({
        "window": str(root.size), "framebuffer": str(root.get_texture().get_size()),
        "vsync_mode": DisplayServer.window_get_vsync_mode(),
        "load_resource_ms": (loaded - start) / 1000.0,
        "instantiate_ready_ms": (ready - loaded) / 1000.0,
        "time_to_first_frame_ms": (Time.get_ticks_usec() - start) / 1000.0,
    }))
    await _sample("compact_exploration")
    await process_frame
    game.player.global_position = Vector3(1.14, 0, .99)
    await create_timer(.25).timeout
    game._begin_marta_dialogue()
    if not game.marta_dialogue.visible:
        push_error("Could not open the benchmark dialogue shot.")
        quit(1)
        return
    await _sample("compact_dialogue_with_desk")
    game.room.desk_visual.hide()
    await _sample("compact_dialogue_desk_visual_hidden")
    game.room.desk_visual.show()
    await _sample("compact_dialogue_desk_restored")
    game.get_node("HouseAmbience").stop()
    game.queue_free()
    await create_timer(.15).timeout
    quit()
