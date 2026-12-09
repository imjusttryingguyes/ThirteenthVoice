#!/usr/bin/env python3
"""Extract a sculpt-ready female CC0 base mesh from Blender Studio's asset bundle.

This script DOES NOT create the approved Marta. It gives an artist a real,
editable anatomical topology on which to sculpt the age, expression and
costume from the *separately approved* Marta reference.

Run with Blender 4.5 LTS:
  blender -b --factory-startup --python tools/blender/prepare_marta_basemesh.py \
    -- --bundle /path/to/human_base_meshes_bundle.blend \
       --output /path/to/output
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

try:
    import bpy
    from mathutils import Matrix, Vector
except ImportError as exc:
    raise SystemExit("This file must run inside Blender's Python (bpy).") from exc


ASSET_URL = (
    "https://mirror.blender.org/demo/asset-bundles/human-base-meshes/"
    "human-base-meshes-bundle-v1.4.1.zip"
)
SOURCE_COLLECTION = "Body Female - Realistic"
TARGET_HEIGHT_METERS = 1.66
BASE_NAME = "Marta_CC0_Anatomical_Basemesh_v01"
# CC0 anatomical starter; not a completed or approved character.


def read_args() -> argparse.Namespace:
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bundle", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    return parser.parse_args(args)


def import_from_bundle(source_file: Path) -> tuple[str, list[bpy.types.Object]]:
    if not source_file.is_file():
        raise FileNotFoundError("Blender asset bundle not found: " + str(source_file))

    # Choose the authored, realistic female collection. Do not synthesize a
    # stand-in out of primitives if the bundle changes.
    with bpy.data.libraries.load(str(source_file), link=False) as (source, target):
        names = list(source.collections)
        selected = next((name for name in names if name == SOURCE_COLLECTION), None)
        if selected is None:
            candidates = [
                name for name in names
                if "body female" in name.lower() and "realistic" in name.lower()
                and "primitive" not in name.lower()
            ]
            if len(candidates) == 1:
                selected = candidates[0]
        if selected is None:
            raise RuntimeError(
                "Realistic female sculpt base not located. "
                "Available collections: " + ", ".join(names[:50])
            )
        target.collections = [selected]

    library_collection = target.collections[0]
    if library_collection is None:
        raise RuntimeError("Blender did not load the selected collection.")

    bpy.context.scene.collection.children.link(library_collection)
    meshes = [
        obj for obj in library_collection.all_objects
        if obj.type == "MESH" and len(obj.data.vertices) >= 24
    ]
    if not meshes:
        raise RuntimeError("Loaded collection has no sculptable mesh objects.")
    if sum(len(obj.data.vertices) for obj in meshes) < 1500:
        raise RuntimeError(
            "Loaded mesh is unexpectedly low resolution: "
            "this must not fall back to primitive geometry."
        )
    return selected, meshes


def normalize_for_game(meshes: list[bpy.types.Object]) -> None:
    all_corners = [
        obj.matrix_world @ Vector(corner)
        for obj in meshes
        for corner in obj.bound_box
    ]
    low = Vector((
        min(point.x for point in all_corners),
        min(point.y for point in all_corners),
        min(point.z for point in all_corners),
    ))
    high = Vector((
        max(point.x for point in all_corners),
        max(point.y for point in all_corners),
        max(point.z for point in all_corners),
    ))
    height = high.z - low.z
    if height <= 0.01:
        raise RuntimeError("Cannot determine body height from Blender source.")
    scale = TARGET_HEIGHT_METERS / height
    center_x = (low.x + high.x) / 2
    center_y = (low.y + high.y) / 2
    move = Matrix.Translation(Vector((-center_x, -center_y, -low.z)))
    factor = Matrix.Scale(scale, 4)
    # The Studio's eyes are children of the body. Transforming BOTH body
    # and its children individually double-applies the offset and sends the
    # eyes to the floor. Only transform the unique hierarchy roots.
    roots = {}
    for obj in meshes:
        ancestor = obj
        while ancestor.parent is not None:
            ancestor = ancestor.parent
        roots[ancestor.name] = ancestor
    for ancestor in roots.values():
        ancestor.matrix_world = factor @ move @ ancestor.matrix_world
    for obj in meshes:
        obj.hide_render = False

    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.scene.unit_settings.scale_length = 1.0


def clay_material() -> bpy.types.Material:
    material = bpy.data.materials.new("ART_REVIEW_ONLY | neutral clay | NOT final texture")
    material.diffuse_color = (0.43, 0.39, 0.35, 1.0)
    material.roughness = 1.0
    material.use_nodes = True
    bsdf = material.node_tree.nodes.get("Principled BSDF")
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = (0.43, 0.39, 0.35, 1.0)
        bsdf.inputs["Roughness"].default_value = 1.0
    return material


def install_clay_for_review(meshes: list[bpy.types.Object]) -> None:
    mat = clay_material()
    for obj in meshes:
        # Preserve the mesh topology, UV and sculpt modifiers. The clay shader
        # is just a lighting/volume diagnostic; it is never the approved paint.
        obj.data.materials.clear()
        obj.data.materials.append(mat)
        obj.color = (0.54, 0.49, 0.44, 1)


def add_review_camera(name: str, location: tuple, aim: tuple) -> bpy.types.Object:
    bpy.ops.object.camera_add(location=location)
    cam = bpy.context.object
    cam.name = name
    delta = Vector(aim) - cam.location
    cam.rotation_euler = delta.to_track_quat("-Z", "Y").to_euler()
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 2.3
    return cam


def save_review_renders(output: Path) -> list[str]:
    scene = bpy.context.scene
    # Cycles CPU, rather than Workbench, so GitHub headless runners need no
    # GPU/EGL context to render the diagnostic views.
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 12
    scene.render.resolution_x = 720
    scene.render.resolution_y = 920
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.film_transparent = False
    if scene.world is None:
        scene.world = bpy.data.worlds.new("Clay Review World")
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes.get("Background")
    if background is not None:
        background.inputs["Color"].default_value = (.20, .19, .18, 1.0)
        background.inputs["Strength"].default_value = .65
    for name, pos, strength, size in [
        ("Clay key", (-2.5, -3.0, 3.1), 480, 3.1),
        ("Clay fill", (2.5, -1.6, 1.9), 270, 3.0),
    ]:
        bpy.ops.object.light_add(type="AREA", location=pos)
        lamp = bpy.context.object
        lamp.name = name
        lamp.data.energy = strength
        lamp.data.shape = "DISK"
        lamp.data.size = size

    # Reference-sheet views, not marketing renders.
    cameras = [
        ("front", add_review_camera("QA_FRONT", (0, -3.4, 1.13), (0, 0, .90))),
        ("three_quarter", add_review_camera("QA_3_4", (2.0, -2.9, 1.28), (0, 0, .92))),
        ("side", add_review_camera("QA_PROFILE", (3.5, 0, 1.11), (0, 0, .91))),
    ]
    written = []
    for label, cam in cameras:
        scene.camera = cam
        scene.render.filepath = str(output / ("marta_sculpt_base_" + label + ".png"))
        try:
            bpy.ops.render.render(write_still=True)
            if Path(scene.render.filepath).is_file():
                written.append(Path(scene.render.filepath).name)
        except Exception as exc:
            # The master mesh must survive even if GPU drivers on a headless
            # runner cannot render Workbench.
            print("WARN: review render failed for", label, repr(exc))
    return written


def main() -> None:
    args = read_args()
    args.output.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)

    collection, meshes = import_from_bundle(args.bundle)
    normalize_for_game(meshes)
    install_clay_for_review(meshes)

    # Source master must be editable. Do NOT use mesh decimation here.
    # A second, *artist-approved* retopology and costume will eventually be
    # exported as the real game model.
    blend_path = args.output / (BASE_NAME + ".blend")
    glb_path = args.output / (BASE_NAME + "_preview.glb")

    bpy.ops.object.select_all(action="DESELECT")
    for obj in meshes:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]

    # A geometry preview to open in Godot and inspect, not an in-game
    # replacement for the approved Marta.
    bpy.ops.export_scene.gltf(
        filepath=str(glb_path),
        export_format="GLB",
        use_selection=True,
        export_apply=False,
        export_animations=False,
    )
    # Save the valuable editable source before any potentially fragile GPU /
    # render operation. No .blend1 backups in generated WIP assets.
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path), compress=True)
    render_files = save_review_renders(args.output)
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path), compress=True)
    def center_z_in_scene(obj):
        points = [obj.matrix_world @ Vector(corner) for corner in obj.bound_box]
        return (min(p.z for p in points) + max(p.z for p in points)) / 2.0

    eye_centers_z = [
        round(center_z_in_scene(obj), 4)
        for obj in meshes
        if ".eye." in obj.name.lower()
    ]
    if len(eye_centers_z) != 2 or any(z < 1.34 for z in eye_centers_z):
        raise RuntimeError(
            "Studio eyes are disconnected from the head after normalization: "
            + str(eye_centers_z)
        )

    metadata = {
        "source": ASSET_URL,
        "eye_centers_z_m": eye_centers_z,
        "source_collection": collection,
        "license": "CC0 1.0",
        "role": "Anatomical sculpt starting point — NOT approved Marta",
        "material_status": "neutral diagnostic clay; not hand-painted",
        "character_status": "no age sculpt, costume, hair, keys, face likeness, rig or animations",
        "target_height_m": TARGET_HEIGHT_METERS,
        "objects": [
            {
                "name": obj.name,
                "vertices": len(obj.data.vertices),
                "polygons": len(obj.data.polygons),
            }
            for obj in meshes
        ],
        "output_blend": blend_path.name,
        "output_glb": glb_path.name,
        "review_renders": render_files,
    }
    (args.output / "asset_provenance.json").write_text(
        json.dumps(metadata, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    print("MARTA_BASE_MESH_OK", json.dumps(metadata, ensure_ascii=False))


if __name__ == "__main__":
    main()
