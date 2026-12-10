"""Prepare the supplied Edric FBX, keeping its original carved drawer face and pull."""

import argparse
import hashlib
import json
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector


SIZE = Vector((2.20, 1.18, .80))
TRAVEL = .32
DRAWER_ORIGIN = Vector((0, -.510, .64))
APERTURE = ((-.366, -.66, .555), (.366, .026, .725))
FACIA = ((-.361, -.66, .559), (.361, -.465, .721))


def parse_args():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Directory with the verified FBX and four maps")
    parser.add_argument("master", type=Path)
    parser.add_argument("glb", type=Path)
    parser.add_argument("scratch", type=Path)
    parser.add_argument("--packages", type=Path, help="External site-packages with Pillow")
    parser.add_argument("--raw-review", type=Path, help="Temporary full-resolution GLB for Godot comparison")
    return parser.parse_args(sys.argv[sys.argv.index("--") + 1:])


def bounds(obj):
    points = [obj.matrix_world @ Vector(point) for point in obj.bound_box]
    return [Vector(tuple(extreme(p[axis] for p in points) for axis in range(3))) for extreme in (min, max)]


def triangles(obj):
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def activate(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def base_material(name, color, roughness):
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*color, 1)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    return material, shader


def texture(nodes, path, srgb=False):
    node = nodes.new("ShaderNodeTexImage")
    node.image = bpy.data.images.load(str(path), check_existing=True)
    node.image.name = path.name
    node.image.colorspace_settings.name = "sRGB" if srgb else "Non-Color"
    return node


def pbr(name, maps, *, packed=False):
    material, shader = base_material(name, (.18, .099, .053), .74)
    nodes, links = material.node_tree.nodes, material.node_tree.links
    base = texture(nodes, maps["base"], srgb=True)
    base.location = (-570, 290)
    links.new(base.outputs["Color"], shader.inputs["Base Color"])
    normal_image = texture(nodes, maps["normal"])
    normal_image.location = (-580, -270)
    normal = nodes.new("ShaderNodeNormalMap")
    normal.location = (-270, -275)
    normal.inputs["Strength"].default_value = .84 if packed else 1.0
    links.new(normal_image.outputs["Color"], normal.inputs["Color"])
    links.new(normal.outputs["Normal"], shader.inputs["Normal"])
    if packed:
        orm = texture(nodes, maps["orm"])
        orm.location = (-580, 20)
        channels = nodes.new("ShaderNodeSeparateColor")
        channels.location = (-293, 58)
        links.new(orm.outputs["Color"], channels.inputs["Color"])
        links.new(channels.outputs["Green"], shader.inputs["Roughness"])
        links.new(channels.outputs["Blue"], shader.inputs["Metallic"])
    else:
        for key, socket, height in [("roughness", "Roughness", 22), ("metallic", "Metallic", -140)]:
            channel = texture(nodes, maps[key])
            channel.location = (-535, height)
            links.new(channel.outputs["Color"], shader.inputs[socket])
    return material


def prepare_maps(maps, scratch):
    from PIL import Image

    base, normal, orm = (scratch / filename for filename in ("Desk_Oak_2K.jpg", "Desk_Normal_2K.png", "Desk_ORM_1K.png"))
    with Image.open(maps["base"]) as source:
        source.convert("RGB").resize((2048, 2048), Image.Resampling.LANCZOS).save(base, quality=95, subsampling=0)
    with Image.open(maps["normal"]) as source:
        normals = np.asarray(source.convert("RGB").resize((2048, 2048), Image.Resampling.LANCZOS),
                             dtype=np.float32) / 127.5 - 1.0
    length = np.linalg.norm(normals, axis=2, keepdims=True)
    normal_pixels = np.rint((normals / np.maximum(length, 1e-6) + 1.0) * 127.5).clip(0, 255).astype(np.uint8)
    Image.fromarray(normal_pixels).save(normal)
    with Image.open(maps["roughness"]) as source:
        roughness = np.asarray(source.convert("L").resize((1024, 1024), Image.Resampling.LANCZOS))
    with Image.open(maps["metallic"]) as source:
        metallic = np.asarray(source.convert("L").resize((1024, 1024), Image.Resampling.LANCZOS))
    matte = np.rint(32 + .88 * roughness).clip(0, 255).astype(np.uint8)
    brass = np.rint(.76 * metallic).clip(0, 255).astype(np.uint8)
    Image.fromarray(np.dstack((np.full_like(matte, 255), matte, brass))).save(orm)
    return {"base": base, "normal": normal, "orm": orm}


def box(name, low, high, material):
    start, end = Vector(low), Vector(high)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(start + end) * .5)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = end - start
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material)
    return obj


def cut(obj, dimensions, operation, interior):
    tool = box("Temporary router", *dimensions, interior)
    activate(obj)
    modifier = obj.modifiers.new("Rebate around the original drawer", "BOOLEAN")
    modifier.object = tool
    modifier.operation = operation
    modifier.solver = "EXACT"
    modifier.material_mode = "TRANSFER"
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    bpy.data.objects.remove(tool, do_unlink=True)
    if not obj.data.polygons:
        raise RuntimeError(f"Empty {operation} result for {obj.name}")


def reduce(obj, target):
    activate(obj)
    decimate = obj.modifiers.new("UV-preserving silhouette reduction", "DECIMATE")
    decimate.ratio = min(1.0, target / triangles(obj))
    decimate.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=decimate.name)


def duplicates(obj, name):
    clone = obj.copy()
    clone.data = obj.data.copy()
    clone.name = name
    bpy.context.collection.objects.link(clone)
    return clone


def animate_drawer(drawer):
    activate(drawer)
    bpy.context.scene.cursor.location = DRAWER_ORIGIN
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    closed = drawer.location.copy()
    for frame, extent in [(1, 0), (19, TRAVEL), (40, TRAVEL), (58, 0)]:
        drawer.location = closed + Vector((0, -extent, 0))
        drawer.keyframe_insert(data_path="location", frame=frame, group="Drawer slide")
    drawer.animation_data.action.name = "Drawer_open_close"
    bpy.context.scene.frame_end = 58
    bpy.context.scene.frame_set(1)


def export(objects, path, animations=False):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True,
                              export_animations=animations, export_tangents=True, export_cameras=False,
                              export_lights=False)


def triangulate(obj):
    activate(obj)
    modifier = obj.modifiers.new("Triangulated export topology", "TRIANGULATE")
    modifier.keep_custom_normals = True
    bpy.ops.object.modifier_apply(modifier=modifier.name)


def main():
    args = parse_args()
    if args.packages:
        sys.path.append(str(args.packages))
    for path in [args.master.parent, args.glb.parent, args.scratch]:
        path.mkdir(parents=True, exist_ok=True)
    source, = args.source.glob("*.fbx")
    maps = {"base": source.with_suffix(".png")}
    for channel in ("normal", "roughness", "metallic"):
        maps[channel] = source.with_name(f"{source.stem}_{channel}.png")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(source), use_image_search=False)
    desk, = (obj for obj in bpy.context.scene.objects if obj.type == "MESH")
    low, high = bounds(desk)
    source_size = high - low
    source_triangles = triangles(desk)
    scaling = Vector(tuple(SIZE[i] / source_size[i] for i in range(3)))
    origin = Vector(((low.x + high.x) * .5, (low.y + high.y) * .5, low.z))
    matrix = desk.matrix_world.copy()
    for vertex in desk.data.vertices:
        point = matrix @ vertex.co - origin
        vertex.co = Vector(tuple(point[i] * scaling[i] for i in range(3)))
    desk.matrix_world = Matrix.Identity(4)
    desk.data.update()
    desk.name = "DeskShell"
    desk.data.name = "Meshy oak shell"
    if args.raw_review:
        desk.data.materials.clear()
        desk.data.materials.append(pbr("Original Meshy PBR", maps))
        export([desk], args.raw_review)

    desk.data.materials.clear()
    desk.data.materials.append(pbr("Edric oak and brass", prepare_maps(maps, args.scratch), packed=True))
    interior, _ = base_material("Oak | drawer interior", (.089, .048, .024), .79)
    reduce(desk, 29300)
    drawer = duplicates(desk, "CentralDrawer")
    cut(drawer, FACIA, "INTERSECT", interior)
    cut(desk, APERTURE, "DIFFERENCE", interior)
    tray = [
        box("Drawer bottom", (-.337, -.473, .571), (.337, -.062, .585), interior),
        box("Left drawer side", (-.345, -.474, .584), (-.328, -.053, .666), interior),
        box("Right drawer side", (.328, -.474, .584), (.345, -.053, .666), interior),
        box("Drawer back", (-.329, -.072, .584), (.329, -.053, .663), interior),
    ]
    activate(drawer)
    for piece in tray:
        piece.select_set(True)
    bpy.ops.object.join()
    drawer.data.name = "Original carved front and pull | oak tray"
    triangulate(desk)
    triangulate(drawer)
    animate_drawer(drawer)

    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1
    working = desk.users_collection[0]
    if working != scene.collection:
        working.name = "Desk | LOD0"
    lod = bpy.data.collections.new("Desk | LOD1 reference")
    scene.collection.children.link(lod)
    lower_detail = []
    for obj, target in [(desk, 9000), (drawer, 1000)]:
        clone = duplicates(obj, obj.name + "_LOD1")
        clone.animation_data_clear()
        reduce(clone, target)
        for collection in list(clone.users_collection):
            collection.objects.unlink(clone)
        lod.objects.link(clone)
        clone.hide_render = True
        clone.hide_viewport = True
        lower_detail.append(clone)

    archive_sha = "f1ed890bd6b940e1f5959f0f76a326a3b8f0607e660e779dde78c744e81bf028"
    with source.open("rb") as stream:
        fbx_sha = hashlib.file_digest(stream, "sha256").hexdigest()
    desk["source_fbx_sha256"] = fbx_sha
    desk["source_zip_sha256"] = archive_sha
    drawer["slide_metres"] = TRAVEL
    export([desk, drawer], args.glb, animations=True)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                area.spaces.active.region_3d.view_rotation = Vector((.64, -3.7, 1.65)).to_track_quat("Z", "Y")
                area.spaces.active.region_3d.view_location = Vector((0, 0, .40))
                area.spaces.active.region_3d.view_distance = 3.17
                area.spaces.active.region_3d.view_perspective = "ORTHO"
                area.spaces.active.shading.color_type = "MATERIAL"
    used_materials = {material for obj in [desk, drawer, *lower_detail] for material in obj.data.materials}
    for material in list(bpy.data.materials):
        if material not in used_materials:
            bpy.data.materials.remove(material)
    used_images = {node.image for material in used_materials for node in material.node_tree.nodes
                   if node.type == "TEX_IMAGE" and node.image is not None}
    for image in list(bpy.data.images):
        if image in used_images:
            image.pack()
            image.filepath = "//textures/" + image.name
        else:
            bpy.data.images.remove(image)
    bpy.ops.wm.save_as_mainfile(filepath=str(args.master), compress=True)
    stats = {
        "source_triangles": source_triangles,
        "source_dimensions": list(source_size),
        "scaling": list(scaling),
        "shell_triangles": triangles(desk),
        "drawer_triangles": triangles(drawer),
        "lod1_triangles": [triangles(obj) for obj in lower_detail],
        "drawer_origin_blender": list(drawer.location),
        "drawer_travel": TRAVEL,
        "shell_bounds_blender": [list(v) for v in bounds(desk)],
        "drawer_bounds_blender": [list(v) for v in bounds(drawer)],
        "blend_bytes": args.master.stat().st_size,
        "glb_bytes": args.glb.stat().st_size,
    }
    (args.scratch / "build_metrics.json").write_text(json.dumps(stats, indent=2), encoding="utf-8")
    print(json.dumps(stats, indent=2))


if __name__ == "__main__":
    main()
