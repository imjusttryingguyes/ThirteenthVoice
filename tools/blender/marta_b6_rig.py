"""Build Marta B6's editable rig, deformation keys and diagnostic actions."""

import argparse
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Quaternion, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from marta_b6_deform import Limb, SHAPE_NAMES, SIDES, bind, shape_keys


HEAD_FRAMES = {"neutral": 1, "yaw_left": 15, "yaw_right": 30, "pitch_down": 45,
               "pitch_up": 60, "roll_left": 75, "roll_right": 90}
ARM_FRAMES = {"neutral": 1, "elbow_left": 17, "elbow_right": 49,
              "raised_right": 81, "both_forward": 97}
HAND_FRAMES = {"neutral": 1, "open": 24, "curl": 48, "hold": 72}
FACE_FRAMES = {"open": 1, "blink": 20, "gaze_left": 44}
FPS = 24


def create_armature(group):
    data = bpy.data.armatures.new("Marta B6 | skeletal bind")
    rig = bpy.data.objects.new("Marta B6 | controls", data)
    group.objects.link(rig)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    rig.show_in_front = True
    data.display_type = "OCTAHEDRAL"
    bpy.ops.object.mode_set(mode="EDIT")

    def add(name, start, end, parent=None, deform=True):
        bone = data.edit_bones.new(name)
        bone.head = start
        bone.tail = end
        bone.use_deform = deform
        if parent:
            bone.parent = data.edit_bones[parent]

    add("root", (0, 0, 0), (0, 0, .20), deform=False)
    add("pelvis", (0, .014, .79), (0, .020, .96), "root")
    add("spine", (0, .020, .96), (0, .014, 1.12), "pelvis")
    add("chest", (0, .014, 1.12), (0, .003, 1.365), "spine")
    add("neck", (0, .002, 1.368), (0, .017, 1.476), "chest")
    add("head", (0, .017, 1.476), (0, .012, 1.633), "neck")
    for side, sign in SIDES:
        limb = Limb.measured(side, sign)
        ua, fa, hand, fingers, thumb = limb.names
        add(ua, limb.shoulder, limb.elbow, "chest")
        add(fa, limb.elbow, limb.wrist, ua)
        add(hand, limb.wrist, limb.knuckles, fa)
        add(fingers, limb.knuckles, limb.fingertips, hand)
        add(thumb, limb.thumb_root, limb.thumb_tip, hand)
    bpy.ops.object.mode_set(mode="OBJECT")
    for bone in rig.pose.bones:
        bone.rotation_mode = "QUATERNION"
    return rig


def spin(pose_bone, axis, degrees):
    if degrees:
        local_axis = pose_bone.bone.matrix_local.to_quaternion().inverted() @ Vector(axis)
        pose_bone.rotation_quaternion = Quaternion(local_axis, math.radians(degrees)) @ pose_bone.rotation_quaternion


def place(rig, keys, pose):
    for bone in rig.pose.bones:
        bone.rotation_quaternion = Quaternion()
        bone.location = (0, 0, 0)
    for name in SHAPE_NAMES:
        keys[name].value = 0
    for control, axis in (("yaw", (0, 0, 1)), ("pitch", (1, 0, 0)), ("roll", (0, 1, 0))):
        angle = pose.get(control, 0)
        spin(rig.pose.bones["neck"], axis, angle * .24)
        spin(rig.pose.bones["head"], axis, angle * .76)

    breath = pose.get("breath", 0)
    chest = rig.pose.bones["chest"]
    chest.location = chest.bone.matrix_local.to_quaternion().inverted() @ Vector((0, -.0012 * breath, .0025 * breath))
    spin(chest, (1, 0, 0), -.75 * breath)
    spin(rig.pose.bones["spine"], (0, 1, 0), pose.get("shift", 0))
    for side, sign in SIDES:
        limb = Limb.measured(side, sign)
        upper, fore, hand, fingers, thumb = limb.names
        arm_direction = limb.elbow - limb.shoulder
        spin(rig.pose.bones[upper], arm_direction.cross(Vector((sign, 0, 0))), pose.get(f"raise{side}", 0))
        spin(rig.pose.bones[upper], arm_direction.cross(Vector((0, -1, 0))), pose.get(f"forward{side}", 0))
        bend = pose.get(f"elbow{side}", 0)
        spin(rig.pose.bones[fore], limb.elbow_axis, bend)
        keys[f"Elbow volume.{side}"].value = (max(0, bend) / 90) ** 1.45
        spin(rig.pose.bones[hand], (limb.knuckles - limb.wrist).cross(Vector((-sign, -.45, 0))),
             pose.get(f"wrist{side}", 0))
        spin(rig.pose.bones[fingers], (limb.fingertips - limb.knuckles).cross(Vector((-sign, -.45, 0))),
             pose.get(f"curl{side}", 0))
        spin(rig.pose.bones[thumb], (limb.thumb_tip - limb.thumb_root).cross(Vector((sign, .15, -.55))),
             pose.get(f"thumb{side}", 0))
    keys["Blink"].value = pose.get("blink", 0)
    keys["Gaze left"].value = pose.get("gaze", 0)


def test_clips():
    return {
        "B6 Idle": [
            (1, {}), (17, {"breath": .72, "shift": .28}), (33, {"breath": 1, "yaw": 2.5, "pitch": -.8, "shift": .45}),
            (46, {"breath": .62, "yaw": 3.1, "pitch": -.5, "shift": .28}),
            (49, {"breath": .48, "yaw": 3.1, "blink": 1, "shift": .25}),
            (53, {"breath": .40, "yaw": 3, "shift": .20}),
            (77, {"breath": .05, "yaw": -1.5, "roll": .9, "shift": -.45, "elbowR": 4}),
            (100, {"breath": .64, "yaw": -.5, "roll": .3, "shift": -.20}),
            (121, {}),
        ],
        "B6 Head Tests": [
            (1, {}), (15, {"yaw": 30}), (30, {"yaw": -30}),
            (45, {"pitch": 15}), (60, {"pitch": -15}), (75, {"roll": 10}),
            (90, {"roll": -10}), (105, {}),
        ],
        "B6 Arm Tests": [
            (1, {}), (17, {"elbowL": 90}), (33, {}), (49, {"elbowR": 90}),
            (65, {}), (81, {"raiseR": 45}),
            (97, {"forwardL": 17, "forwardR": 17, "elbowL": 7, "elbowR": 7}), (113, {}),
        ],
        "B6 Hand Tests": [
            (1, {}), (24, {"curlL": -9, "curlR": -9, "thumbL": -5, "thumbR": -5}),
            (48, {"curlL": 16, "curlR": 16, "thumbL": 3, "thumbR": 3}),
            (72, {"curlR": 40, "thumbR": 19, "wristR": 7}), (96, {}),
        ],
        "B6 Face Tests": [
            (1, {}), (16, {}), (20, {"blink": 1}), (24, {}), (35, {}),
            (44, {"gaze": 1}), (53, {"gaze": 1}), (62, {}),
        ],
    }


def animate(rig, model):
    keys = model.data.shape_keys.key_blocks
    key_data = model.data.shape_keys
    key_data.animation_data_create()
    rig.animation_data_create()
    clips = []
    for name, frames in test_clips().items():
        rig.animation_data.action = None
        key_data.animation_data.action = None
        for frame, values in frames:
            place(rig, keys, values)
            for bone in rig.pose.bones:
                bone.keyframe_insert("rotation_quaternion", frame=frame, group=bone.name)
            rig.pose.bones["chest"].keyframe_insert("location", frame=frame, group="chest")
            for shape in SHAPE_NAMES:
                keys[shape].keyframe_insert("value", frame=frame)
        actions = (rig.animation_data.action, key_data.animation_data.action)
        for action, suffix in zip(actions, ("skeleton", "surface")):
            action.name = f"{name} | {suffix}"
            action.use_fake_user = True
        clips.append((name, actions))
    for block in (rig, key_data):
        block.animation_data.action = None
    for name, actions in clips:
        for block, action in zip((rig, key_data), actions):
            track = block.animation_data.nla_tracks.new()
            track.name = name
            track.mute = name != "B6 Idle"
            strip = track.strips.new(action.name, 1, action)
            strip.blend_type = "REPLACE"
            strip.extrapolation = "NOTHING"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("master", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    scene = bpy.context.scene
    group = bpy.data.collections["01 Selected B | canonical B3 and B4 costume"]
    group.name = "01 Marta B6 | character and controls"
    model, = group.objects
    guides = bpy.data.collections.new("02 Bind guides | inspectable quad rings")
    scene.collection.children.link(guides)
    rig = create_armature(group)
    weights = bind(model, rig, guides)
    for guide in guides.objects:
        modifier = guide.modifiers.new("Inspect bound guide", "ARMATURE")
        modifier.object = rig
    guides.hide_render = True
    guides.hide_viewport = True
    shape_keys(model, weights)
    animate(rig, model)
    scene.render.fps = FPS
    scene.frame_start = 1
    scene.frame_end = 121
    scene["B6 checkpoints"] = json.dumps(
        {"B6 Head Tests": HEAD_FRAMES, "B6 Arm Tests": ARM_FRAMES,
         "B6 Hand Tests": HAND_FRAMES, "B6 Face Tests": FACE_FRAMES}
    )
    scene["B5 artistic reference"] = "PR #13, 1f7f64c13cc8c2ddb4c8ffddae5e4ab152288837"
    scene["Scope"] = "B6 experimental proof. Read B6_FIRST_MOTION_REPORT before production use."
    scene.frame_set(1)
    for name, frame in (("Neutral", 1), ("Blink", 49), ("Return", 121)):
        scene.timeline_markers.new(name, frame=frame)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.context.preferences.filepaths.save_version = 0
    args.master.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(args.master.resolve()), compress=True)
    print(f"Saved B6: {len(rig.data.bones)} bones, {len(model.data.polygons)} triangles, "
          f"{len(model.data.shape_keys.key_blocks)} key blocks.",
          flush=True)


if __name__ == "__main__":
    main()
