extends SceneTree
## Independent GLB import, real AnimationPlayer sampling and optional renders.
## Copy to an isolated Godot project and call with -- <GLB> [PNG_DIR] [VIDEO_FRAMES].

var player: AnimationPlayer
var skeleton: Skeleton3D
var character: MeshInstance3D
var camera: Camera3D


func _initialize() -> void:
	_run.call_deferred()


func _find_clip(label: String) -> StringName:
	var target := label.to_lower().replace(" ", "")
	for clip in player.get_animation_list():
		if String(clip).to_lower().replace(" ", "").replace("_", "") == target:
			return clip
	return &""


func _sample(clip: StringName, seconds: float) -> void:
	if player.current_animation != clip:
		player.stop()
		# Import may omit constant tracks, so start independent tests at bind pose.
		skeleton.reset_bone_poses()
		for i in range(character.mesh.get_blend_shape_count()):
			character.set_blend_shape_value(i, 0.0)
		player.play(clip, 0.0)
	player.advance(0.0)
	player.seek(seconds, true)
	skeleton.force_update_all_bone_transforms()


func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)


func _check() -> bool:
	var idle := _find_clip("B6 Idle")
	var head := _find_clip("B6 Head Tests")
	var arms := _find_clip("B6 Arm Tests")
	var hands := _find_clip("B6 Hand Tests")
	var face := _find_clip("B6 Face Tests")
	if idle == &"" or head == &"" or arms == &"" or hands == &"" or face == &"":
		_fail("The imported animation list is incomplete: %s" % [player.get_animation_list()])
		return false
	var head_bone := skeleton.find_bone("head")
	var elbow_bone := skeleton.find_bone("forearm.L")
	if head_bone < 0 or elbow_bone < 0:
		_fail("Head or left forearm missing from imported skeleton")
		return false
	_sample(idle, 0.0)
	var head_rest := skeleton.get_bone_global_pose(head_bone).basis.get_rotation_quaternion()
	var arm_rest := skeleton.get_bone_pose_rotation(elbow_bone)
	_sample(head, 14.0 / 24.0)
	var head_angle := rad_to_deg(head_rest.angle_to(skeleton.get_bone_global_pose(head_bone).basis.get_rotation_quaternion()))
	var resting_arm := rad_to_deg(arm_rest.angle_to(skeleton.get_bone_pose_rotation(elbow_bone)))
	_sample(arms, 16.0 / 24.0)
	var arm_angle := rad_to_deg(arm_rest.angle_to(skeleton.get_bone_pose_rotation(elbow_bone)))
	var resting_head := rad_to_deg(head_rest.angle_to(skeleton.get_bone_global_pose(head_bone).basis.get_rotation_quaternion()))
	if resting_arm > .5 or resting_head > .5:
		_fail("A keyframe leaked across independent clips. Arm=%.3f°, head=%.3f°" % [resting_arm, resting_head])
		return false

	var blink_index := character.find_blend_shape_by_name(&"Blink")
	if blink_index < 0:
		_fail("The Blink morph target is missing.")
		return false
	_sample(face, 0.0)
	var open := character.get_blend_shape_value(blink_index)
	_sample(face, 19.0 / 24.0)
	var closed := character.get_blend_shape_value(blink_index)
	if absf(head_angle - 30.0) > 1.0 or absf(arm_angle - 90.0) > 1.0 or open > .02 or closed < .98:
		_fail("Unexpected sampled pose. Head=%.3f°, elbow=%.3f°, blink=%.3f→%.3f" % [head_angle, arm_angle, open, closed])
		return false
	_sample(idle, 48.0 / 24.0)
	var idle_blink := character.get_blend_shape_value(blink_index)
	if idle_blink < .98:
		_fail("Idle did not play the imported blink track.")
		return false
	print("POSE PLAYBACK PASS head=%.3f°, elbow=%.3f°, blink=%.3f→%.3f, idle blink=%.3f" % [
		head_angle, arm_angle, open, closed, idle_blink
	])
	return true


func _key(parent: Node3D, pos: Vector3, tint: Color, intensity: float) -> void:
	var light := DirectionalLight3D.new()
	light.light_color = tint
	light.light_energy = intensity
	parent.add_child(light)
	light.position = pos
	light.look_at(Vector3(0, .98, 0))


func _frame(target: Vector3, size: float, facing: Vector3) -> void:
	camera.size = size
	camera.position = target + 4.3 * facing.normalized()
	camera.look_at(target)


func _studio(model: Node3D) -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	current_scene = stage
	stage.add_child(model)
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#3a4147")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#e9ecf2")
	environment.ambient_light_energy = .57
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = environment
	stage.add_child(world)
	_key(stage, Vector3(-2.2, 3.3, 3.3), Color("#fff1e2"), .93)
	_key(stage, Vector3(2.0, 2.2, 2.1), Color("#e6f0ff"), .38)
	_key(stage, Vector3(1.2, 3.1, -2.9), Color("#fff0d9"), .34)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	stage.add_child(camera)
	camera.current = true


func _capture(path: String) -> bool:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	return image != null and image.save_png(path) == OK


func _review(output: String) -> bool:
	var front := Vector3(.30, .06, 1)
	_frame(Vector3(0, .84, 0), 1.92, front)
	_sample(_find_clip("B6 Idle"), 0)
	if not await _capture(output.path_join("godot_neutral.png")):
		return false
	_frame(Vector3(0, 1.465, 0), .53, front)
	_sample(_find_clip("B6 Head Tests"), 14.0 / 24.0)
	if not await _capture(output.path_join("godot_head.png")):
		return false
	_frame(Vector3(.008, 1.08, .045), 1.05, Vector3(-.72, .10, 1))
	_sample(_find_clip("B6 Arm Tests"), 16.0 / 24.0)
	if not await _capture(output.path_join("godot_arm.png")):
		return false
	_frame(Vector3(0, 1.534, .026), .32, Vector3(.10, .03, 1))
	_sample(_find_clip("B6 Face Tests"), 19.0 / 24.0)
	return await _capture(output.path_join("godot_blink.png"))


func _video(output: String) -> bool:
	_frame(Vector3(0, 1.405, 0), .65, Vector3(.20, .035, 1))
	var idle := _find_clip("B6 Idle")
	var head := _find_clip("B6 Head Tests")
	for i in range(168):
		if i < 120:
			_sample(idle, float(i) / 24)
		else:
			_sample(head, float(i - 120) / 24)
		if not await _capture(output.path_join("%04d.png" % i)):
			return false
	return true


func _study3d(model: Node3D, output: String) -> bool:
	var study_scene := load("res://scenes/Study3D.tscn") as PackedScene
	if study_scene == null:
		return false
	var preview_stage := model.get_parent()
	preview_stage.remove_child(model)
	preview_stage.free()
	var room := study_scene.instantiate() as Node3D
	root.add_child(room)
	current_scene = room
	await process_frame
	room.process_mode = Node.PROCESS_MODE_DISABLED
	for layer in room.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	var holder := room.find_child("Marta3D", true, false) as Node3D
	if holder == null:
		model.free()
		return false
	for old in holder.get_children():
		old.free()
	holder.add_child(model)
	holder.rotation = Vector3.ZERO
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	room.add_child(camera)
	camera.current = true
	_frame(holder.global_position + Vector3(0, .73, 0), 12.0, Vector3(14, 17, 17))
	_sample(_find_clip("B6 Arm Tests"), 16.0 / 24.0)
	return await _capture(output.path_join("godot_study3d.png"))


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		_fail("Pass the rigged GLB path after --.")
		return
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_file(args[0], state)
	if error != OK:
		_fail("GLTFDocument: %s" % error_string(error))
		return
	var model := document.generate_scene(state) as Node3D
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if rigs.size() != 1 or meshes.size() != 1 or players.size() != 1:
		_fail("Expected one imported skeleton, skinned surface and animation player.")
		model.free()
		return
	skeleton = rigs[0] as Skeleton3D
	character = meshes[0] as MeshInstance3D
	player = players[0] as AnimationPlayer
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var mesh := character.mesh as ArrayMesh
	var triangles := 0
	for i in range(mesh.get_surface_count()):
		var arrays := mesh.surface_get_arrays(i)
		var skin: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		if skin.is_empty() or mesh.surface_get_material(i) == null:
			_fail("Lost skin weights or material on primitive %s." % i)
			model.free()
			return
		triangles += mesh.surface_get_array_index_len(i) / 3
	if character.skin == null or mesh.get_blend_shape_count() != 4 or skeleton.get_bone_count() != 16:
		_fail("Unexpected skin, morph or skeleton structure.")
		model.free()
		return
	print("IMPORT PASS  bones=%d binds=%d morphs=%d triangles=%d AABB=%s  animations=%s" % [
		skeleton.get_bone_count(), character.skin.get_bind_count(),
		mesh.get_blend_shape_count(), triangles, mesh.get_aabb(), player.get_animation_list(),
	])
	if args.size() == 1:
		root.add_child(model)
		await process_frame
		if _check():
			quit(0)
		return
	_studio(model)
	await process_frame
	Engine.max_fps = 60
	if not _check():
		return
	if not await _review(args[1]):
		_fail("Could not save official pose captures.")
		return
	if args.size() > 2 and not await _video(args[2]):
		_fail("Could not capture movie frames.")
		return
	if args.size() > 3 and args[3] == "study" and not await _study3d(model, args[1]):
		_fail("Could not capture the separate Study3D play test.")
		return
	print("GODOT REVIEW PASS")
	quit(0)
