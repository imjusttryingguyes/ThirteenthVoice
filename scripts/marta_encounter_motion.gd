class_name MartaEncounterMotion
extends SkeletonModifier3D
## B6 Idle owns breathing and blinking. This layer adds restrained work,
## acknowledgement and dialogue poses in skeleton space after animation playback.

enum State { IDLE, NOTICED, CONVERSATION, RETURNING }
const IDLE_CLIP := &"B6 Idle"
const YAW_LIMIT := 22.0
const PITCH_LIMIT := 9.0

var state := State.IDLE
var head_offset := Vector2.ZERO
var head_angle := 0.0
var work_amount := 1.0
var work_stroke := 0.0
var work_arm_pose := Vector3(20.0, 8.0, 53.0)
var work_arm_stroke := Vector3(3.0, 0.0, -5.0)
var animation: AnimationPlayer
var surface: MeshInstance3D

var _bones: Dictionary[StringName, int] = {}
var _attention_angle := 0.0
var _seen_player := false
var _time_in_state := 0.0
var _clock := 0.0
var _reply_time := 2.0
var _reply_index := 0


func bind_model(player: AnimationPlayer, mesh: MeshInstance3D) -> void:
    animation = player
    surface = mesh
    for bone_name: StringName in [&"neck", &"head", &"upper_arm.R", &"forearm.R", &"hand.R",
            &"upper_arm.L", &"forearm.L", &"hand.L"]:
        _bones[bone_name] = get_skeleton().find_bone(bone_name)
    if animation != null and animation.has_animation(IDLE_CLIP):
        # The clip belongs to the imported library. No master data is written.
        animation.get_animation(IDLE_CLIP).loop_mode = Animation.LOOP_LINEAR
        animation.play(IDLE_CLIP)


func attend(angle: float, can_see: bool, talking: bool) -> void:
    _attention_angle = clampf(angle, -YAW_LIMIT, YAW_LIMIT) if can_see else 0.0
    if not can_see:
        _seen_player = false
    if talking:
        _seen_player = can_see
        _enter(State.CONVERSATION)
    elif state == State.CONVERSATION or (state == State.NOTICED and not can_see):
        _enter(State.RETURNING)
    elif state == State.IDLE and can_see and not _seen_player:
        _seen_player = true
        _enter(State.NOTICED)
    elif state == State.RETURNING and _time_in_state > .65:
        _enter(State.IDLE)


func respond(index: int) -> void:
    _reply_index = index
    _reply_time = 0.0


func _enter(next: State) -> void:
    if state != next:
        state = next
        _time_in_state = 0.0


func _process_modification_with_delta(delta: float) -> void:
    if _bones.is_empty():
        return
    _clock += delta
    _time_in_state += delta
    _reply_time += delta
    var blend := 1.0 - exp(-5.0 * delta)
    var engaged := state == State.NOTICED or state == State.CONVERSATION
    work_amount = lerpf(work_amount, 0.0 if engaged else 1.0, blend)
    var phase := fposmod(_clock, 5.8)
    work_stroke = smoothstep(0.6, 1.7, phase) * (1.0 - smoothstep(2.0, 2.9, phase))
    var reach := work_amount * (1.0 - smoothstep(2.95, 3.8, phase) + smoothstep(5.05, 5.8, phase))

    var reply := sin(PI * clampf((_reply_time - .12) / 1.1, 0.0, 1.0))
    var nod := 0.0
    var shake := 0.0
    if state == State.CONVERSATION:
        if _reply_index == 0:
            shake = 4.0 * reply * sin(_reply_time * TAU)
        else:
            nod = 6.0 * reply
    elif state == State.NOTICED:
        nod = -3.0 * sin(PI * minf(_time_in_state / .85, 1.0))
    var yaw := _attention_angle + shake if engaged else -9.0
    var pitch := nod if engaged else 6.5 + 2.0 * work_stroke
    var target := Vector2(clampf(yaw, -YAW_LIMIT, YAW_LIMIT), clampf(pitch, -PITCH_LIMIT, PITCH_LIMIT))
    head_offset = head_offset.lerp(target, blend)

    var skeleton := get_skeleton()
    var head := _bones[&"head"]
    var animated_head := skeleton.get_bone_global_pose(head).basis.get_rotation_quaternion() if head >= 0 else Quaternion.IDENTITY
    _rotate(&"neck", Vector3.UP, head_offset.x * .24)
    _rotate(&"neck", Vector3.RIGHT, head_offset.y * .24)
    _rotate(&"head", Vector3.UP, head_offset.x * .76)
    _rotate(&"head", Vector3.RIGHT, head_offset.y * .76)
    if head >= 0:
        var applied := skeleton.get_bone_global_pose(head).basis.get_rotation_quaternion()
        head_angle = rad_to_deg(animated_head.angle_to(applied))

    var gesture := reply if state == State.CONVERSATION and _reply_index == 0 else 0.0
    var working_arm := Vector3(-12.0, 2.0, 13.0).lerp(work_arm_pose + work_arm_stroke * work_stroke, reach)
    _pose_arm("R", Vector3.LEFT, working_arm.x, working_arm.y, working_arm.z)
    _pose_arm("L", Vector3.RIGHT, -12.0, 1.5 + 3.5 * gesture, 10.0 + 10.0 * gesture)


func _pose_arm(side: String, outward: Vector3, spread: float, forward: float, bend: float) -> void:
    var upper := StringName("upper_arm." + side)
    var forearm := StringName("forearm." + side)
    var hand := StringName("hand." + side)
    if _bones[upper] < 0 or _bones[forearm] < 0 or _bones[hand] < 0:
        return
    var skeleton := get_skeleton()
    var shoulder_to_elbow := skeleton.get_bone_global_rest(_bones[forearm]).origin \
            - skeleton.get_bone_global_rest(_bones[upper]).origin
    var elbow_to_wrist := skeleton.get_bone_global_rest(_bones[hand]).origin \
            - skeleton.get_bone_global_rest(_bones[forearm]).origin
    _rotate(upper, shoulder_to_elbow.cross(outward), spread)
    _rotate(upper, shoulder_to_elbow.cross(Vector3.BACK), forward)
    _rotate(forearm, elbow_to_wrist.cross(Vector3.BACK), bend)
    if surface != null:
        var volume := surface.find_blend_shape_by_name(StringName("Elbow volume." + side))
        if volume >= 0:
            surface.set_blend_shape_value(volume, pow(bend / 90.0, 1.45))


func _rotate(bone_name: StringName, axis: Vector3, degrees: float) -> void:
    var bone := _bones[bone_name]
    if bone < 0 or axis.is_zero_approx():
        return
    var skeleton := get_skeleton()
    var local_axis := skeleton.get_bone_global_rest(bone).basis.inverse() * axis.normalized()
    var offset := Quaternion(local_axis.normalized(), deg_to_rad(degrees))
    skeleton.set_bone_pose_rotation(bone, (skeleton.get_bone_pose_rotation(bone) * offset).normalized())
