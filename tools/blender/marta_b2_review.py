"""Stage generated Marta meshes and render a neutral Blender review."""

import argparse
import json
import math
import shutil
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree


ASSET_NAME = "Marta_B2_ImageTo3D"
HEAD_HEIGHT = 0.30
CLAY_COLOR = (0.30, 0.278, 0.25)
VIEWS = {
    "front": (0, 0),
    "three_quarter_left": (45, 0),
    "three_quarter_right": (-45, 0),
    "profile_left": (90, 0),
    "profile_right": (-90, 0),
    "rear": (180, 0),
    "isometric": (45, 45),
}


def collection(name):
    result = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(result)
    return result


def import_mesh(path, name, target_collection):
    found = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    imported = [obj for obj in bpy.data.objects if obj not in found and obj.type == "MESH"]
    if len(imported) != 1:
        raise RuntimeError(f"Expected one mesh in {path.name}, got {len(imported)}.")
    obj = imported[0]
    obj.name = name
    obj.data.name = name
    for existing in tuple(obj.users_collection):
        existing.objects.unlink(obj)
    target_collection.objects.link(obj)
    obj["Source GLB"] = path.name
    return obj


def connected_components(bm):
    unseen = set(bm.verts)
    result = []
    while unseen:
        vertex = unseen.pop()
        component = [vertex]
        for vertex in component:
            for edge in vertex.link_edges:
                neighbor = edge.other_vert(vertex)
                if neighbor in unseen:
                    unseen.remove(neighbor)
                    component.append(neighbor)
        result.append(component)
    return sorted(result, key=len, reverse=True)


def inspect(obj, test_intersections=False):
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    stats = {
        "vertices": len(bm.verts),
        "triangles": len(mesh.polygons),
        "component_vertices": [len(component) for component in connected_components(bm)],
        "boundary_edges": sum(edge.is_boundary for edge in bm.edges),
        "non_manifold_edges": sum(not edge.is_manifold for edge in bm.edges),
        "flipped_edges": sum(edge.is_manifold and not edge.is_contiguous for edge in bm.edges),
        "zero_area_faces": sum(face.calc_area() <= 1e-12 for face in bm.faces),
    }
    bm.free()
    if test_intersections:
        polygons = [tuple(poly.vertices) for poly in mesh.polygons]
        tree = BVHTree.FromPolygons([vert.co for vert in mesh.vertices], polygons, all_triangles=True)
        stats["overlapping_face_pairs_without_shared_vertices"] = sum(
            a < b and set(polygons[a]).isdisjoint(polygons[b]) for a, b in tree.overlap(tree)
        )
    return stats


def placement(obj, yaw, elevation):
    # Yaw/elevation are estimated visually from the generated face, which
    # inherits the oblique input pose. Fit the bust with one uniform scale.
    transform = (
        Matrix.Rotation(math.radians(elevation), 4, "X")
        @ Matrix.Rotation(math.radians(-yaw), 4, "Z")
        @ obj.matrix_world
    )
    points = [transform @ vertex.co for vertex in obj.data.vertices]
    low = Vector([min(point[axis] for point in points) for axis in range(3)])
    high = Vector([max(point[axis] for point in points) for axis in range(3)])
    center = (low + high) / 2
    center.z = low.z
    return Matrix.Scale(HEAD_HEIGHT / (high.z - low.z), 4) @ Matrix.Translation(-center) @ transform


def select(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def cleaned_copy(raw, transform, target_collection, smoothing):
    obj = raw.copy()
    obj.data = raw.data.copy()
    obj.name = "Marta | generated bust, cleaned"
    obj.data.name = "Marta | editable triangles"
    target_collection.objects.link(obj)
    obj.hide_render = False
    obj.matrix_world = transform
    obj.data.update()
    select(obj)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    bm = bmesh.new()
    bm.from_mesh(obj.data)
    components = connected_components(bm)
    # Retain detached locks of hair and other visible parts. Clear only specks.
    specks = [vertex for component in components[1:] if len(component) <= 24 for vertex in component]
    if specks:
        bmesh.ops.delete(bm, geom=specks, context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(obj.data)
    bm.free()
    if smoothing:
        modifier = obj.modifiers.new("Reduce paint relief", "SMOOTH")
        modifier.factor = 0.65
        modifier.iterations = smoothing
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    obj.data.update()
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def material(name, color, attribute=None):
    result = bpy.data.materials.new(name)
    result.use_nodes = True
    result.diffuse_color = (*color, 1)
    shader = result.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = 0.86
    shader.inputs["Specular IOR Level"].default_value = 0.21
    if attribute:
        vertex_color = result.node_tree.nodes.new("ShaderNodeVertexColor")
        vertex_color.layer_name = attribute.name
        result.node_tree.links.new(vertex_color.outputs["Color"], shader.inputs["Base Color"])
    return result


def set_material(obj, surface):
    obj.data.materials.clear()
    obj.data.materials.append(surface)


def aim(obj, target):
    obj.rotation_euler = (target - obj.location).to_track_quat("-Z", "Y").to_euler()


def setup_review(scene, studio):
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 6
    scene.view_settings.view_transform = "AgX"
    scene.unit_settings.system = "METRIC"
    world = bpy.data.worlds.new("Overcast studio")
    scene.world = world
    world.use_nodes = True
    nodes = world.node_tree.nodes
    ambient = nodes.get("Background")
    ambient.inputs["Color"].default_value = (0.53, 0.53, 0.53, 1)
    ambient.inputs["Strength"].default_value = 0.28
    background = nodes.new("ShaderNodeBackground")
    background.inputs["Color"].default_value = (0.095, 0.102, 0.113, 1)
    light_path = nodes.new("ShaderNodeLightPath")
    mix = nodes.new("ShaderNodeMixShader")
    links = world.node_tree.links
    links.new(light_path.outputs["Is Camera Ray"], mix.inputs[0])
    links.new(ambient.outputs[0], mix.inputs[1])
    links.new(background.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], nodes.get("World Output").inputs["Surface"])

    for name, position, power, size in (
        ("Key", (-0.47, -0.52, 0.61), 17, 0.48),
        ("Fill", (0.45, -0.45, 0.46), 9, 0.55),
        ("Back", (0.21, 0.48, 0.52), 14, 0.56),
    ):
        lamp = bpy.data.lights.new(name, "AREA")
        lamp.energy = power
        lamp.shape = "DISK"
        lamp.size = size
        light = bpy.data.objects.new(name, lamp)
        studio.objects.link(light)
        light.location = position
        aim(light, Vector((0, 0, HEAD_HEIGHT / 2)))
    cam = bpy.data.objects.new("Review camera", bpy.data.cameras.new("Review camera"))
    studio.objects.link(cam)
    cam.data.type = "ORTHO"
    scene.camera = cam


def point_camera(scene, yaw, elevation, *, detail=False, size=900):
    yaw, elevation = map(math.radians, (yaw, elevation))
    target = Vector((0, -0.048, 0.152) if detail else (0, 0, HEAD_HEIGHT / 2))
    direction = Vector((
        math.sin(yaw) * math.cos(elevation),
        -math.cos(yaw) * math.cos(elevation),
        math.sin(elevation),
    ))
    scene.camera.location = target + direction * 1.2
    scene.camera.data.ortho_scale = 0.216 if detail else 0.387
    aim(scene.camera, target)
    scene.render.resolution_x = size
    scene.render.resolution_y = round(size * (0.74 if detail else 1.0))


def frame(scene, path, yaw, elevation, *, detail=False, size=900):
    point_camera(scene, yaw, elevation, detail=detail, size=size)
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def comparison_scene(scene, candidates, review_obj, scratch):
    review_obj.hide_render = True
    originals = bpy.data.collections["Original imports"]
    originals.hide_render = False
    for label, obj, transform in candidates:
        original_matrix = obj.matrix_world.copy()
        obj.matrix_world = transform
        obj.hide_render = False
        for name, (yaw, elevation) in VIEWS.items():
            if name in ("front", "three_quarter_right", "profile_right"):
                frame(scene, scratch / f"{label}_{name}.png", yaw, elevation, size=540)
        obj.matrix_world = original_matrix
        obj.hide_render = True
    originals.hide_render = True
    review_obj.hide_render = False


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("scratch", type=Path)
    parser.add_argument("--candidate", nargs=4, action="append", metavar=("LABEL", "GLB", "YAW", "ELEVATION"), required=True)
    parser.add_argument("--primary", required=True)
    parser.add_argument("--smooth", type=int, default=6)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])

    output, scratch = args.output.resolve(), args.scratch.resolve()
    review, raw_dir = output / "review", output / "raw"
    for folder in (review, raw_dir, scratch):
        folder.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.name = "Marta B2 | reconstruction study"
    studio = collection("Review studio")
    working = collection("Working mesh")
    originals = collection("Original imports")

    candidates, stats = [], {}
    for label, filename, yaw, elevation in args.candidate:
        source = Path(filename).resolve()
        raw = import_mesh(source, f"{label} | raw output", originals)
        transform = placement(raw, float(yaw), float(elevation))
        candidates.append((label, raw, transform))
        stats[label] = inspect(raw)
        dest = raw_dir / f"{label}.glb"
        if source != dest:
            shutil.copy2(source, dest)
        raw.hide_render = True
    chosen = next((item for item in candidates if item[0] == args.primary), None)
    if chosen is None:
        raise ValueError(f"Primary candidate {args.primary!r} was not imported.")
    label, raw, transform = chosen
    model = cleaned_copy(raw, transform, working, args.smooth)
    model["Generator"] = label
    model["Reconstruction"] = "Single painted view, inferred unseen surfaces"
    model["Review status"] = "Experimental, not approved for gameplay"
    stats["working"] = inspect(model, test_intersections=True)

    originals.hide_viewport = True
    originals.hide_render = True
    clay = material("Neutral clay", CLAY_COLOR)
    clay.use_fake_user = True
    paint = material("Generated vertex color", CLAY_COLOR, model.data.color_attributes.active_color)
    set_material(model, paint)
    setup_review(scene, studio)
    point_camera(scene, -45, 0)
    scene.render.filepath = "//review/three_quarter_right.png"
    select(model)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                area.spaces.active.region_3d.view_perspective = "CAMERA"
    bpy.ops.wm.save_as_mainfile(filepath=str(output / f"{ASSET_NAME}.blend"))
    bpy.ops.export_scene.gltf(
        filepath=str(output / f"{ASSET_NAME}.glb"),
        export_format="GLB",
        use_selection=True,
        export_vertex_color="ACTIVE",
    )
    (scratch / "mesh_stats.json").write_text(json.dumps(stats, indent=2), encoding="utf-8")
    print(json.dumps(stats), flush=True)

    # The saved editable object is unchanged by the render-only clay override.
    scene.view_layers[0].material_override = clay
    for name, (yaw, elevation) in VIEWS.items():
        frame(scene, review / f"{name}.png", yaw, elevation)
    frame(scene, review / "eyes_and_face.png", 0, 0, detail=True)
    comparison_scene(scene, candidates, model, scratch)
    scene.view_layers[0].material_override = None
    scene.world.node_tree.nodes.get("Background").inputs["Strength"].default_value = 0.62
    for name in ("Key", "Fill", "Back"):
        bpy.data.lights[name].energy *= 0.7
    frame(scene, review / "color_preview.png", -35, 0)


if __name__ == "__main__":
    main()
