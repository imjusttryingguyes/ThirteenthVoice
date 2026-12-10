"""Render the saved B6 actions and same-camera neutral comparison with B5."""

import argparse
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector
from PIL import Image, ImageDraw, ImageFont


BODY = ((0, -.015, .838), 1.94)
FACE = ((0, -.024, 1.532), .351)
NECK = ((0, -.032, 1.439), .239)
ARMS = ((0, -.066, 1.126), 1.075)
EYES = ((0, -.067, 1.539), .141)
HAND_R = ((-.426, -.172, .832), .235)


def animated_objects():
    group = bpy.data.collections["01 Marta B6 | character and controls"]
    rig = next(obj for obj in group.objects if obj.type == "ARMATURE")
    model = next(obj for obj in group.objects if obj.type == "MESH")
    return rig, model


def select_clip(name, frame):
    rig, model = animated_objects()
    for block in (rig, model.data.shape_keys):
        for track in block.animation_data.nla_tracks:
            track.mute = track.name != name
    scene = bpy.context.scene
    scene.frame_set(frame)
    bpy.context.view_layer.update()


def camera(scene, yaw, elevation, framing, resolution):
    target, size = framing
    target = Vector(target)
    yaw, elevation = (math.radians(x) for x in (yaw, elevation))
    eye = Vector((math.sin(yaw) * math.cos(elevation),
                  -math.cos(yaw) * math.cos(elevation), math.sin(elevation)))
    cam = scene.camera
    cam.location = target + 4.2 * eye
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.ortho_scale = size
    scene.render.resolution_x, scene.render.resolution_y = resolution


def snapshot(out, name, clip, frame, angles, framing, resolution):
    select_clip(clip, frame)
    scene = bpy.context.scene
    camera(scene, *angles, framing, resolution)
    path = out / f"{name}.png"
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    return path


def font(size):
    windows = Path("C:/Windows/Fonts/segoeui.ttf")
    return ImageFont.truetype(str(windows) if windows.is_file() else "DejaVuSans.ttf", size)


def sheet(path, title, caption, frames, columns=3, tile=(375, 400)):
    rows = math.ceil(len(frames) / columns)
    margin, gap, label = 20, 12, 28
    width = 2 * margin + columns * tile[0] + (columns - 1) * gap
    height = 104 + rows * (tile[1] + label + gap)
    image = Image.new("RGB", (width, height), "#20252b")
    draw = ImageDraw.Draw(image)
    draw.text((margin, 14), title, fill="#eee8dd", font=font(25))
    draw.text((margin, 53), caption, fill="#bcc5cb", font=font(16))
    for i, (text, file) in enumerate(frames):
        with Image.open(file) as render:
            pixels = render.convert("RGB")
            pixels.thumbnail(tile, Image.Resampling.LANCZOS)
        x = margin + (i % columns) * (tile[0] + gap)
        y = 90 + (i // columns) * (tile[1] + gap + label)
        draw.text((x, y), text, fill="#e9e2d9", font=font(16))
        image.paste(pixels, (x + (tile[0] - pixels.width) // 2, y + label))
    image.save(path, optimize=True)


def neutral_reference(source, out, scratch):
    _, model = animated_objects()
    with bpy.data.libraries.load(str(source), link=True) as (available, data):
        data.objects = [name for name in available.objects if name == "Marta B5 | joined neck"]
    reference, = data.objects
    scene = bpy.context.scene
    group = bpy.data.collections.new("Temporary B5 comparison")
    scene.collection.children.link(group)
    group.objects.link(reference)
    for name, angle in (("front", (0, 0)), ("three_quarter", (35, 5))):
        model.hide_render = True
        group.hide_render = False
        before = snapshot(scratch, f"B5_neutral_{name}", "B6 Idle", 1, angle, BODY, (620, 800))
        before_face = snapshot(scratch, f"B5_face_{name}", "B6 Idle", 1, angle, FACE, (590, 590))
        model.hide_render = False
        group.hide_render = True
        after = snapshot(scratch, f"B6_neutral_{name}", "B6 Idle", 1, angle, BODY, (620, 800))
        after_face = snapshot(scratch, f"B6_face_{name}", "B6 Idle", 1, angle, FACE, (590, 590))
        sheet(out / f"neutral_{name}.png", "Марта B5 и B6 · нейтраль",
              "Одинаковые камеры, материалы и свет в Blender",
              (("B5 · фигура", before), ("B6 · фигура", after),
               ("B5 · лицо", before_face), ("B6 · лицо", after_face)),
              columns=4, tile=(306, 410))
    bpy.data.collections.remove(group)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("review", type=Path)
    parser.add_argument("scratch", type=Path)
    parser.add_argument("--b5", type=Path)
    parser.add_argument("--quick", action="store_true")
    parser.add_argument("--hands-only", action="store_true")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    out = args.review.resolve()
    scratch = args.scratch.resolve()
    out.mkdir(parents=True, exist_ok=True)
    scratch.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    scene.cycles.samples = 8 if args.quick else 16
    scene.cycles.max_bounces = 3
    scene.cycles.use_denoising = True
    checkpoints = json.loads(scene["B6 checkpoints"])

    def frames(clip, specs):
        return [(title, snapshot(
            scratch, name, clip, checkpoints[clip][name], axes, crop, dim,
        )) for name, title, axes, crop, dim in specs]

    def hands():
        poses = (("neutral", "Нейтраль"), ("open", "Раскрытие"),
                 ("curl", "Частичный сгиб"), ("hold", "Проба захвата"))
        hand_shots = frames("B6 Hand Tests", [(key, title, (-52, 10), HAND_R, (570, 570)) for key, title in poses])
        sheet(out / "hand_tests.png", "Правая кисть · четыре теста",
              "Одна камера для четырёхпальцевого сгиба и отдельного движения большого пальца",
              hand_shots, columns=4, tile=(315, 315))

    if args.hands_only:
        hands()
        return

    if args.quick:
        for name, clip, frame, axes, crop, dim in (
            ("body", "B6 Idle", 1, (35, 3), BODY, (510, 620)),
            ("elbowL", "B6 Arm Tests", 17, (42, 7), ARMS, (680, 510)),
            ("raiseR", "B6 Arm Tests", 81, (0, 0), ARMS, (680, 510)),
            ("yaw", "B6 Head Tests", 15, (20, 0), NECK, (540, 460)),
            ("hand", "B6 Hand Tests", 72, (-52, 10), HAND_R, (540, 540)),
            ("open", "B6 Face Tests", 1, (0, 0), EYES, (660, 470)),
            ("blink", "B6 Face Tests", 20, (0, 0), EYES, (660, 470)),
            ("gaze", "B6 Face Tests", 44, (0, 0), EYES, (660, 470)),
        ):
            snapshot(out, name, clip, frame, axes, crop, dim)
        return

    if not args.b5:
        raise ValueError("Supply the B5 master for matched neutral comparisons.")
    neutral_reference(args.b5, out, scratch)
    head = "B6 Head Tests"
    head_dimensions = (500, 550)
    poses = (
        ("yaw_left", "Поворот +30°"), ("yaw_right", "Поворот −30°"),
        ("pitch_down", "Наклон +15°"), ("pitch_up", "Наклон −15°"),
        ("roll_left", "Крен +10°"), ("roll_right", "Крен −10°"),
    )
    head_shots = frames(head, [(key, title, (0, 0), FACE, head_dimensions) for key, title in poses])
    sheet(out / "head_tests.png", "Голова · шесть контрольных поз",
          "Ортографический фас · кадры из действия B6 Head Tests", head_shots, columns=3)
    close = frames(head, [(key, title, (35, 3), NECK, (600, 540)) for key, title in
                          (("neutral", "Нейтраль"), ("yaw_right", "Поворот −30°"), ("pitch_up", "Наклон −15°"))])
    sheet(out / "neck_close.png", "Шея и воротник · контакт в движении",
          "Одна камера для шва, платка и свободных прядей", close, columns=3, tile=(410, 375))

    arms = "B6 Arm Tests"
    poses = (("neutral", "Нейтраль", (20, 8)), ("elbow_left", "Левый локоть 90°", (40, 8)),
             ("elbow_right", "Правый локоть 90°", (-40, 8)), ("raised_right", "Подъём правой руки 45°", (0, 0)),
             ("both_forward", "Обе руки вперёд", (47, 8)))
    arm_shots = frames(arms, [(key, title, angle, ((-.085, -.066, 1.126), 1.24)
                              if key == "raised_right" else ARMS, (620, 510))
                             for key, title, angle in poses])
    sheet(out / "arm_tests.png", "Плечи и локти · под нагрузкой",
          "Боковой ракурс показывает сгиб и вынос рук вперёд", arm_shots, columns=3, tile=(405, 335))
    hands()
    face = "B6 Face Tests"
    face_shots = frames(face, [(name, title, (0, 0), EYES, (760, 470))
                              for name, title in (("open", "Открыто"), ("blink", "Моргание"), ("gaze_left", "Взгляд влево"))])
    sheet(out / "eye_tests.png", "Веки и направление взгляда",
          "Форма поверхности и положение окрашенной радужки в действии B6 Face Tests",
          face_shots, columns=3, tile=(410, 252))


if __name__ == "__main__":
    main()
