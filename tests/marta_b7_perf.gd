extends SceneTree
## Use a graphical Godot process at the target resolution, without --fixed-fps.

const SCENE := "res://scenes/StudyMartaEncounter.tscn"
const SAMPLE_MS := 5000


func _initialize() -> void:
    call_deferred("_benchmark")


func _benchmark() -> void:
    if DisplayServer.get_name() == "headless":
        push_error("The benchmark requires a rendered viewport.")
        quit(1)
        return
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    Engine.max_fps = 0
    var start := Time.get_ticks_usec()
    var resource := load(SCENE) as PackedScene
    var loaded := Time.get_ticks_usec()
    var game := resource.instantiate()
    root.add_child(game)
    current_scene = game
    var ready := Time.get_ticks_usec()
    await RenderingServer.frame_post_draw
    var first_frame := Time.get_ticks_usec()
    print(JSON.stringify({
        "resolution": str(root.get_texture().get_size()),
        "vsync_mode": DisplayServer.window_get_vsync_mode(),
        "load_resource_ms": (loaded - start) / 1000.0,
        "instantiate_ready_ms": (ready - loaded) / 1000.0,
        "time_to_first_frame_ms": (first_frame - start) / 1000.0,
    }))

    await _sample("exploration")
    await process_frame
    # Fix the encounter position for comparisons at the same composition.
    game.player.global_position = Vector3(1.24, 0, 1.1)
    await create_timer(.15).timeout
    game._begin_marta_dialogue()
    if not game.marta_dialogue.visible:
        push_error("Could not open the benchmark dialogue shot.")
        quit(1)
        return
    await _sample("dialogue")
    var motion: MartaEncounterMotion = game.room.marta_motion
    motion.animation.pause()
    motion.active = false
    await _sample("dialogue_pose_paused")
    motion.active = true
    motion.animation.play(MartaEncounterMotion.IDLE_CLIP)
    motion.surface.hide()
    await _sample("dialogue_marta_mesh_hidden")
    motion.surface.show()
    var sun: DirectionalLight3D = game.room.get_node("WindowDirection")
    sun.shadow_enabled = false
    await _sample("dialogue_directional_shadows_disabled")
    _measure_animation_player(motion.animation)
    game.get_node("HouseAmbience").stop()
    game.queue_free()
    await create_timer(.15).timeout
    quit()


func _sample(label: String) -> void:
    await create_timer(1.2).timeout
    await process_frame
    var frame_times: Array[float] = []
    var start := Time.get_ticks_usec()
    var previous := start
    var now := start
    while now - start < SAMPLE_MS * 1000:
        await process_frame
        now = Time.get_ticks_usec()
        frame_times.append((now - previous) / 1000.0)
        previous = now
    frame_times.sort()
    print(JSON.stringify({
        "case": label,
        "frames": frame_times.size(),
        "mean_fps": frame_times.size() * 1000000.0 / (now - start),
        "median_ms": _percentile(frame_times, .50),
        "p95_ms": _percentile(frame_times, .95),
        "p99_ms": _percentile(frame_times, .99),
        "max_ms": frame_times.back(),
        "draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
        "primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
    }))


func _percentile(samples: Array[float], fraction: float) -> float:
    return samples[ceili(fraction * samples.size()) - 1]


func _measure_animation_player(player: AnimationPlayer) -> void:
    # Time the imported clip mixer on the CPU, separate from skinning and drawing.
    player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    var samples := 1800
    var begin := Time.get_ticks_usec()
    for _sample_index in range(samples):
        player.advance(1.0 / 60.0)
    print(JSON.stringify({
        "case": "imported_animation_player_cpu",
        "samples": samples,
        "mean_us": (Time.get_ticks_usec() - begin) / float(samples),
    }))
