"""Build the editable Marta B5 master from the two verified Meshy FBXs."""

import argparse
import json
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import bpy
import numpy as np
from mathutils import Matrix, Vector
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
from marta_b5_geometry import Surface, bridge, create_body_mesh, cut_surface, relax_neck, retain_hair


HEIGHT = 1.67
SLOPE = 0.16
BODY_PLANE = 0.656
HEAD_PLANE = 0.658
HEAD_SCALE = 0.291
HEAD_SHIFT = Vector((0.0, 0.032, 0.682))


def collection(name):
    group = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(group)
    return group


def move_to(obj, group):
    for old in tuple(obj.users_collection):
        old.objects.unlink(obj)
    group.objects.link(obj)


def load_fbx(path, label):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=str(path), use_image_search=False)
    obj, = [obj for obj in bpy.data.objects if obj not in before]
    if obj.type != "MESH" or len(obj.material_slots) != 1 or not obj.data.uv_layers.active:
        raise ValueError(f"Unexpected hierarchy, material slots or UVs in {path.name}.")
    name = f"00_{label}_ORIGINAL_LOCKED"
    group = collection(name)
    move_to(obj, group)
    obj.name = f"{label} | original Meshy mesh"
    obj["Source FBX"] = path.name
    group.hide_select = True
    group.hide_viewport = True
    group.hide_render = True
    return obj


def packed_image(path):
    img = bpy.data.images.load(str(path), check_existing=True)
    img.pack()
    img.filepath = f"//{path.name}"
    return img


def material(name, color, roughness=0.79):
    result = bpy.data.materials.new(name)
    result.diffuse_color = (*color, 1)
    result.use_nodes = True
    shader = result.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.location = (60, 230)
    result.node_tree.nodes.get("Material Output").location = (400, 230)
    return result, shader


def pbr(path, label):
    mat, shader = material(label + " | original Meshy PBR", (0.55, 0.45, 0.42))
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    stem = path.with_suffix("")
    channels = (("", "Base Color"), ("_roughness", "Roughness"),
                ("_metallic", "Metallic"), ("_normal", "Normal"))
    for i, (suffix, socket) in enumerate(channels):
        image = packed_image(Path(f"{stem}{suffix}.png"))
        if suffix:
            image.colorspace_settings.name = "Non-Color"
        texture = nodes.new("ShaderNodeTexImage")
        texture.label = socket
        texture.image = image
        texture.location = (-640, 330 - 290 * i)
        source = texture.outputs["Color"]
        if suffix == "_normal":
            normal = nodes.new("ShaderNodeNormalMap")
            normal.location = (-260, -490)
            links.new(source, normal.inputs["Color"])
            source = normal.outputs["Normal"]
        links.new(source, shader.inputs[socket])
    mat.use_fake_user = True
    return mat


def sample_seam(image, station, width):
    contour, ring, u = station
    coords = np.array([contour.rim_uv[i] for i in np.r_[ring, ring[0]]])
    samples = (np.arange(width) + 0.5) / width
    start = np.searchsorted(u, samples, side="right") - 1
    t = (samples - u[start]) / (u[start + 1] - u[start])
    a, b = coords[start], coords[start + 1]
    # Stop interpolating across discontinuous atlas islands.
    t = np.where(np.linalg.norm(a - b, axis=1) > 0.04, np.round(t), t)
    st = a + t[:, None] * (b - a)
    h, w, _ = image.shape
    x = np.clip(st[:, 0] * w - 0.5, 0, w - 1)
    y = np.clip((1 - st[:, 1]) * h - 0.5, 0, h - 1)
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    x1, y1 = np.minimum(x0 + 1, w - 1), np.minimum(y0 + 1, h - 1)
    s, t = (x - x0)[:, None], (y - y0)[:, None]
    top = (1 - s) * image[y0, x0] + s * image[y0, x1]
    bottom = (1 - s) * image[y1, x0] + s * image[y1, x1]
    return (1 - t) * top + t * bottom


def albedo(path):
    with Image.open(path.with_suffix(".png")) as source:
        return np.asarray(source.convert("RGB"))


def match_neck_albedo(body_image, head_image, stations):
    """Apply the rim color difference through a narrow mask on B4 skin."""
    body, ring, u = stations[0]
    verts, faces, uv = body.surface.vertices, body.surface.faces, body.surface.uv
    rim = verts[ring]
    center = (rim.max(axis=0) + rim.min(axis=0)) / 2
    radius = (rim.max(axis=0) - rim.min(axis=0)) / 2
    depth = BODY_PLANE - verts[:, 2] + SLOPE * verts[:, 1]
    radius_ratio = np.linalg.norm((verts[:, :2] - center[:2]) / radius[:2], axis=1)
    # The collar beyond the neck ellipse and outside a 2.6 cm skin blend is
    # untouched. Near the rim the two atlas colors agree at the same angle.
    weight = np.clip(1 - depth / 0.026, 0, 1) * np.clip((1.21 - radius_ratio) / 0.15, 0, 1)
    weight = weight * weight * (3 - 2 * weight)
    relevant = np.flatnonzero((weight[faces] > 0).any(axis=1))
    angle = np.arctan2(rim[:, 1] - center[1], rim[:, 0] - center[0])
    order = np.argsort(angle)
    lower = sample_seam(body_image, stations[0], 1024)
    upper = sample_seam(head_image, stations[1], 1024)
    # Average over about 2 mm of the rim to avoid transferring isolated pixels.
    pad = np.pad(upper - lower, ((6, 6), (0, 0)), mode="wrap")
    shift = np.column_stack([np.convolve(pad[:, c], np.ones(13) / 13, mode="valid") for c in range(3)])
    shift = np.clip(shift, -42, 42)
    height, width, _ = body_image.shape
    layer = Image.new("RGB", (width, height), (128, 128, 128))
    pen = ImageDraw.Draw(layer)
    for i in relevant:
        triangle = faces[i]
        midpoint = verts[triangle].mean(axis=0)
        phase = np.arctan2(midpoint[1] - center[1], midpoint[0] - center[0])
        s = np.interp(phase, angle[order], u[:-1][order], period=2 * np.pi)
        # Near the azimuth seam either endpoint samples the same texture band.
        color = shift[int(s * len(shift)) % len(shift)] * weight[triangle].mean()
        flat_uv = uv[i] * (width, -height) + (0, height)
        pen.polygon([tuple(coord) for coord in flat_uv], tuple(np.rint(128 + color).astype(int)))
    delta = np.asarray(layer.filter(ImageFilter.GaussianBlur(0.85)), dtype=np.int16) - 128
    print(f"B4 neck color mask: {len(relevant)} triangles, {np.count_nonzero(delta.any(axis=2))} atlas pixels", flush=True)
    return np.clip(body_image.astype(np.int16) + delta, 0, 255).astype(np.uint8)


def pack_rgb(pixels, name):
    with TemporaryDirectory(prefix="marta-b5-color-") as folder:
        path = Path(folder) / name
        Image.fromarray(pixels).save(path)
        return packed_image(path)


def neck_material(body_image, head_image, stations):
    mat, shader = material("B5 | sampled neck transition", (0.55, 0.45, 0.42))
    lower, upper = (sample_seam(image, station, 1024)
                    for image, station in zip((body_image, head_image), stations))
    t = np.linspace(1, 0, 24)[:, None, None]
    pixels = np.clip(np.round(lower[None] * (1 - t) + upper[None] * t), 0, 255).astype(np.uint8)
    image = pack_rgb(pixels, "Marta_B5_neck_transfer.png")
    texture = mat.node_tree.nodes.new("ShaderNodeTexImage")
    texture.location = (-290, 230)
    texture.image = image
    mat.node_tree.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    return mat


def aim(obj, target):
    obj.rotation_euler = (target - obj.location).to_track_quat("-Z", "Y").to_euler()


def studio(scene):
    group = collection("90 Review studio")
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 8
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.resolution_percentage = 100
    scene.render.resolution_x = 900
    scene.render.resolution_y = 1040
    scene.unit_settings.system = "METRIC"
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.exposure = -0.3
    world = bpy.data.worlds.new("Studio | neutral fill")
    scene.world = world
    world.use_nodes = True
    nodes, links = world.node_tree.nodes, world.node_tree.links
    ambient = nodes.get("Background")
    ambient.inputs["Color"].default_value = (0.43, 0.43, 0.43, 1)
    ambient.inputs["Strength"].default_value = 0.57
    backdrop = nodes.new("ShaderNodeBackground")
    backdrop.inputs["Color"].default_value = (0.084, 0.092, 0.101, 1)
    ray = nodes.new("ShaderNodeLightPath")
    light_and_backdrop = nodes.new("ShaderNodeMixShader")
    links.new(ray.outputs["Is Camera Ray"], light_and_backdrop.inputs[0])
    links.new(ambient.outputs[0], light_and_backdrop.inputs[1])
    links.new(backdrop.outputs[0], light_and_backdrop.inputs[2])
    links.new(light_and_backdrop.outputs[0], nodes.get("World Output").inputs["Surface"])
    for name, position, power, width in (
        ("Soft key", (-2.1, -3.0, 3.6), 460, 2.7),
        ("Soft fill", (2.1, -1.7, 2.3), 245, 2.6),
        ("Upper rim", (1.2, 2.6, 3.3), 400, 2.3),
    ):
        lamp = bpy.data.lights.new(name, "AREA")
        lamp.energy = power
        lamp.shape = "DISK"
        lamp.size = width
        light = bpy.data.objects.new(name, lamp)
        group.objects.link(light)
        light.location = position
        aim(light, Vector((0, 0, 1.0)))
    camera = bpy.data.cameras.new("Marta review camera")
    camera.type = "ORTHO"
    camera.ortho_scale = 1.93
    obj = bpy.data.objects.new(camera.name, camera)
    group.objects.link(obj)
    scene.camera = obj
    obj.location = (1.9, -3.8, 1.13)
    aim(obj, Vector((0, 0, 0.86)))
    clay, _ = material("Neutral clay", (0.38, 0.35, 0.32))
    clay.use_fake_user = True


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("b3_fbx", type=Path)
    parser.add_argument("b4_fbx", type=Path)
    parser.add_argument("master", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.name = "Marta B5 | assembly review"
    original3 = load_fbx(args.b3_fbx, "B3")
    original4 = load_fbx(args.b4_fbx, "B4")
    head = Surface.from_object(original3)
    body = Surface.from_object(original4)
    floor = float(body.vertices[:, 2].min())
    scale = HEIGHT / (float(body.vertices[:, 2].max()) - floor)
    normalize = Matrix.Scale(scale, 4) @ Matrix.Translation((0, 0, -floor))
    b3_pose = Matrix.Translation(HEAD_SHIFT) @ Matrix.Scale(HEAD_SCALE, 4)
    head.vertices *= HEAD_SCALE
    head.vertices += np.asarray(HEAD_SHIFT)
    body_depth = BODY_PLANE - body.vertices[:, 2] + SLOPE * body.vertices[:, 1]
    head_depth = head.vertices[:, 2] - SLOPE * head.vertices[:, 1] - HEAD_PLANE
    retain_hair(original3, head, head_depth)
    body_half, head_half = cut_surface(body, body_depth), cut_surface(head, head_depth)
    del head, body, body_depth, head_depth
    relax_neck(head_half, body_half, SLOPE, HEAD_PLANE)
    combined, lengths, stations = bridge(body_half, head_half)
    b3_color = albedo(args.b3_fbx)
    fitted_color = match_neck_albedo(albedo(args.b4_fbx), b3_color, stations)
    skin_band = neck_material(fitted_color, b3_color, stations)
    del body_half, head_half, stations
    b3_pbr, b4_pbr = pbr(args.b3_fbx, "B3"), pbr(args.b4_fbx, "B4")
    fitted_body_pbr = b4_pbr.copy()
    fitted_body_pbr.name = "B4 | PBR with local B5 neck color"
    for node in fitted_body_pbr.node_tree.nodes:
        if node.type == "TEX_IMAGE" and node.label == "Base Color":
            node.image = pack_rgb(fitted_color, "Marta_B5_B4_color_neck_patch.png")

    selected = collection("01 Selected B | canonical B3 and B4 costume")
    model = bpy.data.objects.new("Marta B5 | joined neck", create_body_mesh(
        "Marta B5 | B4 body, B3 head, welded neck strip", combined,
        (fitted_body_pbr, b3_pbr, skin_band), lengths,
    ))
    del combined
    selected.objects.link(model)
    model.matrix_world = normalize
    model["Stage"] = "B5 assembly WIP, pending artistic approval"
    model["Mesh partition"] = f"B4 body {lengths[0]}, B3 head {lengths[1]}, welded strip {lengths[2]} triangles"
    model["Neck clamp"] = "B3 neck fit within 14 mm above cut, face and braid unmodified"

    option_a = collection("02 A | intact B4 comparison")
    intact = original4.copy()
    intact.data = original4.data.copy()
    intact.name = "Marta A | intact B4"
    option_a.objects.link(intact)
    intact.matrix_world = normalize @ original4.matrix_world
    intact.data.materials[0] = b4_pbr
    option_a.hide_render = True
    option_a.hide_viewport = True
    scene["B3 review transform"] = list(v for row in (normalize @ b3_pose @ original3.matrix_world) for v in row)
    scene["Source unit conversion"] = scale
    scene["Review"] = "B selected for likeness, A available as an art comparison."
    studio(scene)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                view = area.spaces.active
                view.region_3d.view_perspective = "CAMERA"
    model.select_set(True)
    bpy.context.view_layer.objects.active = model
    for image in bpy.data.images:
        if image.source == "FILE":
            if not image.packed_file:
                image.pack()
            if not image.packed_file:
                raise RuntimeError(f"Unpacked texture: {image.name}")
            image.filepath = "//" + Path(image.filepath).name
    scene.render.filepath = "//review/three_quarter_left.png"
    args.master.parent.mkdir(parents=True, exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(args.master), compress=True)
    print(json.dumps({"triangle_partitions": lengths, "total": len(model.data.polygons),
                      "vertices": len(model.data.vertices), "unit_scale": scale}), flush=True)


if __name__ == "__main__":
    main()
