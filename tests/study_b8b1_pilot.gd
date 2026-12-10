extends "res://tests/study_b8_review.gd"
## Real gameplay smoke and fixed-camera captures for the compact desk pilot.

const COMPACT_SCENE := "res://scenes/StudyB8B1Compact.tscn"
const DESK_GLB := "res://assets/models/edric_desk_b8b1.glb"
var compact: StudyB8B1World
var hand_floor := INF
var hand_samples := 0


func _play() -> void:
    var args := OS.get_cmdline_user_args()
    if not args.is_empty():
        output = args[0]
        wide = args.size() > 1 and args[1] == "wide"
        root.size = Vector2i(1920, 1080) if wide else Vector2i(1366, 768)
        root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
        DirAccess.make_dir_recursive_absolute(output)
        if args.size() > 2 and args[1] == "isolated":
            await _isolated(args[2])
            _finish()
            return
    var scene := load(COMPACT_SCENE) as PackedScene
    _check(scene != null, "compact scene resource loads")
    if scene == null:
        _finish()
        return
    game = scene.instantiate() as Node3D
    root.add_child(game)
    current_scene = game
    compact = game.room as StudyB8B1World
    study = compact
    var motion: MartaEncounterMotion = study.marta_motion
    motion.modification_processed.connect(_sample_working_hand.bind(motion))
    await _frames(31)
    if not output.is_empty():
        var expected := Vector2i(1920, 1080) if wide else Vector2i(1366, 768)
        _check(root.size == expected, "native output has the requested size")
    var stock: MeshInstance3D = compact.desk_visual.find_child("DeskShell", true, false)
    _check(stock != null and compact.drawer is MeshInstance3D, "actual GLB shell and separate drawer are present")
    if stock == null:
        _finish()
        return
    _check(stock.get_aabb().size.distance_to(StudyB8B1World.TABLE_SIZE) < .002,
            "desk matches the metre dimensions")
    var wood_map := false
    for surface in range(stock.mesh.get_surface_count()):
        var material := stock.get_active_material(surface) as BaseMaterial3D
        if material != null and material.albedo_texture != null:
            wood_map = material.albedo_texture.get_width() == 2048 and material.normal_texture != null \
                    and material.roughness_texture != null and material.metallic_texture != null
    _check(wood_map, "textured oak has the 2K albedo, normal and ORM channels")
    _check(compact.floor_plan.size.is_equal_approx(Vector2(7.60, 6.50)) and is_equal_approx(compact.ceiling_height, 3.70),
            "compact room envelope")
    _check(motion.get_skeleton().get_bone_count() == 16 and motion.animation.is_playing()
            and compact.marta_visual.scale.is_equal_approx(Vector3.ONE), "original B6 rig plays at metre scale")

    var entry := StudyB8B1World.COMPACT_ENTRY
    var circuit := _route([Vector3(-.90, 0, 1.0), Vector3(-2.9, 0, .55), Vector3(-2.9, 0, -1.95),
            Vector3(1.42, 0, -1.95), Vector3(1.42, 0, .5), Vector3(-.90, 0, 1.0)])
    var connected := not circuit.is_empty()
    for context: String in compact.targets:
        connected = connected and not _route([entry, compact.targets[context]]).is_empty()
    _check(connected, "A* reaches all targets and can circle the table")
    _check(compact.walkable(Vector2(3.92, 1.68)) and not compact.walkable(Vector2(3.92, 0)),
            "walkable threshold matches the real opening")
    await _capture("05_compact_study_overview")
    _check(hand_samples > 3 and hand_floor >= .797, "working fingertip stays above the writing plane")
    print("B8B1 HAND ", hand_samples, " samples, lowest over tabletop ", hand_floor)

    var facts: Dictionary = game.state.knowledge.duplicate()
    var period: int = game.state.world["period"]
    var tabletop := Vector3(StudyB8B1World.TABLE_AT.x, .799, StudyB8B1World.TABLE_AT.y)
    _click_at(tabletop)
    await _frames(14)
    _check(game.player.global_position.distance_to(entry) > .85, "mouse navigation moves the physical player towards the desk")
    await _capture("08_player_approaching_desk")
    await _frames(32)
    _check(game.current_context == "desk", "click on the imported desk arrives at existing context")
    _tap(KEY_ESCAPE)
    await _frames(3)
    var drawer_position := compact.drawer.global_position
    var front: Node3D = compact.drawer.get_node("DrawerCollision")
    var collision_from := front.global_position
    _click_at(drawer_position + Vector3(0, 0, .047))
    await _frames(38)
    _check(game.current_context == "drawer" and game.choices.get_child_count() > 0,
            "click on the original pull reaches the drawer action")
    if game.current_context == "drawer" and game.choices.get_child_count() > 0:
        (game.choices.get_child(0) as Button).grab_focus()
        _tap(KEY_ENTER)
    await _frames(23)
    _check(game.drawer_opened and is_equal_approx(compact.drawer.global_position.z - drawer_position.z, .32),
            "the unchanged narrative action slides the drawer mesh 32 cm")
    _check(is_equal_approx(front.global_position.z - collision_from.z, .32), "the drawer collider moves with the mesh")
    var probe_end := front.global_position - Vector3.BACK * .006
    var ray := PhysicsRayQueryParameters3D.create(probe_end + Vector3.BACK * .15, probe_end, 1)
    var hit := compact.get_world_3d().direct_space_state.intersect_ray(ray)
    _check(hit.get("collider") == front, "the open drawer is raycastable at its moved position")
    await _frames(14)
    _tap(KEY_ESCAPE)
    await _frames(3)
    _key(KEY_W, true)
    await _frames(17)
    _key(KEY_W, false)
    _check(game.player.global_position.z > front.global_position.z + .30,
            "the capsule cannot walk through the extended drawer")

    _click_at(Vector3(compact.archive_center.x, 1.22, compact.archive_center.y + .32))
    await _frames(58)
    _check(game.current_context == "ledger", "the archive is reached and inspected with mouse navigation")
    _tap(KEY_ESCAPE)
    await _frames(4)
    var door: Node3D = compact.get_node("HeavyDoorLeaf")
    _click_at(door.global_position + Vector3(0, .1, .046))
    await _frames(52)
    _check(game.status_text.text.contains("коридор"), "the existing door interaction remains reachable")

    game._walk_to(compact.targets["marta"])
    await _frames(37)
    _check(game.marta_prompt.visible and motion.state == MartaEncounterMotion.State.NOTICED,
            "Marta notices the crossing and offers the dialogue prompt")
    _tap(KEY_E)
    await _frames(31)
    _check(game.marta_dialogue.visible and game.safe_panel.visible, "working dialogue with the 35% safe area")
    _check_frame("compact approach from the doorway")
    await _capture("09_dialogue_1366x768")
    await _capture("09b_dialogue_1920x1080", true)
    await _frames(38)
    _tap(KEY_1)
    _check(game.marta_dialogue.line.text.contains("Имена наугад"), "first answer")
    await _frames(48)
    _tap(KEY_2)
    _check(game.marta_dialogue.line.text.contains("Начните со стола"), "second answer")
    await _frames(41)
    var before_exit: Vector3 = game.player.global_position
    _tap(KEY_ESCAPE)
    _key(KEY_D, true)
    await _frames(25)
    _key(KEY_D, false)
    _check(not game.safe_panel.visible and not game.marta_dialogue.visible
            and absf(game.camera.h_offset) < .001 and game.player.global_position.distance_to(before_exit) > .67,
            "exit restores the exploration camera and movement")
    _check(game.state.world["period"] == period and game.state.knowledge == facts,
            "drawer and B7 dialogue keep the original period and knowledge rules")
    if not output.is_empty() and not wide:
        print("B8B1 GAMEPLAY END FRAME ", Engine.get_process_frames())
        await _frames(8)
        await _environment_views(circuit)
    game.get_node("HouseAmbience").stop()
    game.queue_free()
    await _frames(5)
    _finish()


func _sample_working_hand(motion: MartaEncounterMotion) -> void:
    if motion.state != MartaEncounterMotion.State.IDLE:
        return
    var skeleton := motion.get_skeleton()
    var index := skeleton.find_bone("fingers.R")
    var tip := skeleton.global_transform * (skeleton.get_bone_global_pose(index) * Vector3(0, .085, 0))
    var center := StudyB8B1World.TABLE_AT
    if absf(tip.x - center.x) < 1.09 and absf(tip.z - center.y) < .58:
        hand_floor = minf(hand_floor, tip.y)
        hand_samples += 1


func _environment_views(circuit: Array) -> void:
    game.canvas.hide()
    await _detail("07_marta_at_desk", Vector3(.26, .86, -.44), Vector3(2.45, 1.28, 4.55), 2.50)
    await _detail("10_daylight_materials", Vector3(-.91, .67, -.71), Vector3(2.34, 2.4, 3.87), 3.45)
    await _detail("11_oak_brass_and_edges", Vector3(-.98, .66, -.13), Vector3(.98, .87, 3.31), 1.18)
    await _plan_view("layout_compact")
    var diagram := ImmediateMesh.new()
    var line := MeshInstance3D.new()
    line.mesh = diagram
    line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    game.add_child(line)
    var navigation := Color("#e0ad6b")
    var collision := Color("#ffa393")
    var route_color := Color("#80ded5")
    for obstacle in compact.obstacles:
        _line_path(diagram, [
            obstacle.position, Vector2(obstacle.end.x, obstacle.position.y), obstacle.end,
            Vector2(obstacle.position.x, obstacle.end.y), obstacle.position,
        ], navigation)
    var desk := compact.desk_visual.get_parent()
    for node in desk.find_children("*", "CollisionShape3D", true, false):
        var collider := node as CollisionShape3D
        var box := collider.shape as BoxShape3D
        var half := box.size * .5
        var outline: Array[Vector2] = []
        for corner: Vector3 in [Vector3(-half.x, 0, -half.z), Vector3(half.x, 0, -half.z),
                Vector3(half.x, 0, half.z), Vector3(-half.x, 0, half.z), Vector3(-half.x, 0, -half.z)]:
            var world := collider.to_global(corner)
            outline.append(Vector2(world.x, world.z))
        _line_path(diagram, outline, collision)
    var path: Array[Vector2] = []
    for point in circuit:
        path.append(Vector2(point[0], point[1]))
    _line_path(diagram, path, route_color)
    var legend := CanvasLayer.new()
    game.add_child(legend)
    var labels := VBoxContainer.new()
    labels.position = Vector2(32, 28)
    labels.add_theme_constant_override("separation", 8)
    legend.add_child(labels)
    _legend_label(labels, "КОЛЛИЗИИ И НАВИГАЦИЯ", Color("#f4eadb"))
    _legend_label(labels, "Препятствия A*", navigation)
    _legend_label(labels, "Боксы стола и ящика", collision)
    _legend_label(labels, "Фактический маршрут A*", route_color)
    await _plan_view("12_navigation_collisions")
    line.queue_free()
    legend.queue_free()
    game.get_node("HouseAmbience").stop()
    game.queue_free()
    await _frames(5)
    game = (load("res://scenes/StudyB8Blockout.tscn") as PackedScene).instantiate() as Node3D
    root.add_child(game)
    current_scene = game
    game.canvas.hide()
    await _frames(5)
    await _plan_view("layout_blockout")


func _plan_view(label: String) -> void:
    var camera := Camera3D.new()
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.size = 8.60
    game.add_child(camera)
    camera.position = Vector3(0, 13, 0)
    camera.look_at(Vector3.ZERO, Vector3.FORWARD)
    camera.make_current()
    await _frames(4)
    await _capture(label)
    game.camera.make_current()
    camera.queue_free()
    await _frames(2)


func _line_path(mesh: ImmediateMesh, points: Array, color: Color) -> void:
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.no_depth_test = true
    mat.albedo_color = color
    mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, mat)
    for point: Vector2 in points:
        mesh.surface_add_vertex(Vector3(point.x, .037, point.y))
    mesh.surface_end()


func _legend_label(parent: VBoxContainer, value: String, color: Color) -> void:
    var label := Label.new()
    label.text = value
    label.add_theme_color_override("font_color", color)
    label.add_theme_font_size_override("font_size", 18)
    parent.add_child(label)


func _isolated(source_path: String) -> void:
    var stage := Node3D.new()
    root.add_child(stage)
    var camera := Camera3D.new()
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.size = 1.97
    stage.add_child(camera)
    camera.make_current()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color("#343c41")
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color("#c1c5c9")
    environment.ambient_light_energy = .55
    camera.environment = environment
    var key := DirectionalLight3D.new()
    key.rotation_degrees = Vector3(-47, -32, 0)
    key.light_energy = .95
    key.shadow_enabled = true
    stage.add_child(key)
    var fill := OmniLight3D.new()
    fill.position = Vector3(-1.9, 1.25, 2.2)
    fill.light_color = Color("#e0d1b8")
    fill.light_energy = .65
    fill.omni_range = 6.0
    stage.add_child(fill)
    var plinth := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(160, 160)
    plinth.mesh = plane
    var floor_material := StandardMaterial3D.new()
    floor_material.albedo_color = Color("#536066")
    floor_material.roughness = .97
    plinth.material_override = floor_material
    plinth.position.y = -.002
    stage.add_child(plinth)
    camera.position = Vector3(2.48, 1.82, 4.8)
    camera.look_at(Vector3(0, .41, .02))
    var document := GLTFDocument.new()
    var state := GLTFState.new()
    var status := document.append_from_file(source_path, state)
    _check(status == OK, "full-resolution original GLB review copy opens")
    if status != OK:
        return
    var raw := document.generate_scene(state)
    stage.add_child(raw)
    await _frames(7)
    await _capture("01_source_meshy")
    raw.free()
    var asset := (load(DESK_GLB) as PackedScene).instantiate()
    stage.add_child(asset)
    await _frames(7)
    await _capture("02_cleaned_meshy")
    camera.position = Vector3(0, 1.59, 4.95)
    camera.look_at(Vector3(0, .395, .095))
    await _frames(5)
    await _capture("03_drawer_closed")
    var slider := asset.find_child("CentralDrawer", true, false) as Node3D
    var closed := slider.position.z
    var animation := asset.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
    animation.play(animation.get_animation_list()[0])
    animation.advance(0)
    animation.seek(.82, true)
    animation.pause()
    await _frames(7)
    _check(absf(slider.position.z - closed - .32) < .002, "the exported Blender clip moves the original drawer")
    await _capture("04_drawer_open")
    stage.queue_free()
    await _frames(3)


func _finish() -> void:
    print("B8B1 STUDY TESTS ", "PASSED: " if failures == 0 else "FAILED: ", passed, " checks, ", failures, " failures")
    quit(0 if failures == 0 else 1)
