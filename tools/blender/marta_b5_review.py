"""Render the saved B5 master and matched clay / textured source comparisons."""

import argparse
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector
from PIL import Image, ImageDraw, ImageFont


FULL_VIEWS = {
    "front": (0, 0),
    "three_quarter_left": (45, 0),
    "three_quarter_right": (-45, 0),
    "profile_left": (90, 0),
    "profile_right": (-90, 0),
    "back": (180, 0),
    "isometric": (39.5, 36.7),
}
BODY = ((0, 0, 0.84), 1.95)
BUST = ((0, -0.010, 1.45), 0.51)
FACE = ((0, -0.025, 1.53), 0.354)
NECK = ((0, -0.017, 1.423), 0.219)


def aim(scene, yaw, elevation, framing):
    target, width = framing
    target = Vector(target)
    yaw, elevation = map(math.radians, (yaw, elevation))
    direction = Vector((math.sin(yaw) * math.cos(elevation),
                        -math.cos(yaw) * math.cos(elevation), math.sin(elevation)))
    cam = scene.camera
    cam.location = target + direction * 4.3
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.ortho_scale = width


def render(scene, path, angles, framing=BODY, resolution=(820, 1020)):
    aim(scene, *angles, framing)
    scene.render.resolution_x, scene.render.resolution_y = resolution
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def show(groups, selected):
    for name, group in groups.items():
        group.hide_render = name != selected


def wire_material():
    mat = bpy.data.materials.new("B5 | wireframe inspection")
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = 0.96
    line = nodes.new("ShaderNodeWireframe")
    line.use_pixel_size = True
    line.inputs["Size"].default_value = 0.4
    mix = nodes.new("ShaderNodeMixRGB")
    mix.inputs[1].default_value = (0.47, 0.41, 0.37, 1)
    mix.inputs[2].default_value = (0.025, 0.028, 0.035, 1)
    links.new(line.outputs[0], mix.inputs[0])
    links.new(mix.outputs[0], shader.inputs["Base Color"])
    return mat


def sheet(path, title, subtitle, column_names, rows):
    tile_w, tile_h = 355, 387
    margin, gap = 26, 11
    width = margin * 2 + tile_w * len(column_names) + gap * (len(column_names) - 1)
    height = 134 + len(rows) * (tile_h + 35) + margin
    img = Image.new("RGB", (width, height), (29, 33, 38))
    draw = ImageDraw.Draw(img)
    windows_font = Path("C:/Windows/Fonts/segoeui.ttf")
    font = str(windows_font) if windows_font.is_file() else "DejaVuSans.ttf"
    heading = ImageFont.truetype(font, 26)
    text = ImageFont.truetype(font, 16)
    draw.text((margin, 22), title, (236, 231, 219), font=heading)
    draw.text((margin, 58), subtitle, (195, 199, 204), font=text)
    for i, name in enumerate(column_names):
        draw.text((margin + i * (tile_w + gap), 101), name, (227, 223, 214), font=text)
    for i, (label, files) in enumerate(rows):
        y = 134 + i * (tile_h + 35)
        draw.text((margin, y), label, (228, 224, 215), font=text)
        for j, file in enumerate(files):
            with Image.open(file) as tile:
                pixels = tile.convert("RGB")
                pixels.thumbnail((tile_w, tile_h), Image.Resampling.LANCZOS)
                x = margin + j * (tile_w + gap) + (tile_w - pixels.width) // 2
                img.paste(pixels, (x, y + 25 + (tile_h - pixels.height) // 2))
    img.save(path, optimize=True)


def source_reference(scene):
    original = bpy.data.collections["00_B3_ORIGINAL_LOCKED"].objects[0]
    group = bpy.data.collections.new("Temporary B3 source comparison")
    scene.collection.children.link(group)
    ref = original.copy()
    group.objects.link(ref)
    xform = list(scene["B3 review transform"])
    ref.matrix_world = Matrix([xform[i:i + 4] for i in range(0, 16, 4)])
    ref.material_slots[0].link = "OBJECT"
    ref.material_slots[0].material = bpy.data.materials["B3 | original Meshy PBR"]
    return group


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("review", type=Path)
    parser.add_argument("scratch", type=Path)
    parser.add_argument("--quick", action="store_true")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    review, scratch = args.review.resolve(), args.scratch.resolve()
    review.mkdir(parents=True, exist_ok=True)
    scratch.mkdir(parents=True, exist_ok=True)

    scene = bpy.context.scene
    groups = {
        "A": bpy.data.collections["02 A | intact B4 comparison"],
        "B": bpy.data.collections["01 Selected B | canonical B3 and B4 costume"],
    }
    if args.quick:
        scene.cycles.samples = 8
        for name, axes, frame in (
            ("front", (0, 0), BODY), ("face", (0, 0), FACE),
            ("seam_left", (72, 0), NECK), ("seam_back", (160, 5), NECK),
        ):
            render(scene, review / f"{name}.png", axes, frame, (530, 600))
        scene.view_layers[0].material_override = bpy.data.materials["Neutral clay"]
        render(scene, review / "seam_clay.png", (72, 0), NECK, (530, 600))
        return

    show(groups, "B")
    for name, axes in FULL_VIEWS.items():
        render(scene, review / f"{name}.png", axes)
    render(scene, review / "face_detail.png", (0, 0), FACE, (900, 900))
    render(scene, review / "neck_join_left.png", (72, 0), NECK, (820, 820))
    render(scene, review / "neck_join_back.png", (160, 5), NECK, (820, 820))
    render(scene, review / "hands_detail.png", (6, -4), ((0, 0, 0.82), 1.04), (1200, 660))

    layer = scene.view_layers[0]
    layer.material_override = wire_material()
    render(scene, review / "neck_wire.png", (36, 2), NECK, (1000, 940))
    clay = bpy.data.materials["Neutral clay"]
    layer.material_override = clay
    render(scene, review / "neck_join_clay.png", (72, 0), NECK, (820, 820))
    groups["B3"] = source_reference(scene)
    views = ("front", "three_quarter_left", "profile_left", "back", "isometric")
    display = ("Front", "Left 3/4", "Left profile", "Back", "Isometric")
    scene.cycles.samples = 8
    for material_mode in ("textured", "clay"):
        layer.material_override = clay if material_mode == "clay" else None
        full_rows, head_rows = [], []
        for label, title in (("B3", "B3 / approved bust"), ("A", "A / intact B4"), ("B", "B / B3 head + B4 costume")):
            show(groups, label)
            head_shots = []
            for name, axes in (*FULL_VIEWS.items(), ("face", (0, 0))):
                path = scratch / f"{label}_{material_mode}_head_{name}.png"
                render(scene, path, axes, FACE if name == "face" else BUST, (460, 500))
                head_shots.append(path)
            head_rows.append((title, head_shots))
            if label != "B3":
                full_shots = []
                for name in views:
                    path = scratch / f"{label}_{material_mode}_full_{name}.png"
                    render(scene, path, FULL_VIEWS[name], BODY, (445, 540))
                    full_shots.append(path)
                full_rows.append((title, full_shots))
        # Keep the frames paired on the same calibrated camera grid.
        sheet(
            review / f"comparison_ab_{material_mode}.png", f"Marta B5 / A–B in {material_mode}",
            "Matched orthographic cameras and studio illumination",
            display, full_rows,
        )
        head_cols = ("Front", "Left 3/4", "Right 3/4", "Left profile", "Right profile", "Back", "Isometric", "Face")
        for start, end, side in ((0, 4, "front"), (4, 8, "turn")):
            sheet(
                review / f"identity_{material_mode}_{side}.png", f"Marta B5 / identity in {material_mode}",
                "Same head framing, scale and lighting for each source",
                head_cols[start:end], [(title, files[start:end]) for title, files in head_rows],
            )


if __name__ == "__main__":
    main()
