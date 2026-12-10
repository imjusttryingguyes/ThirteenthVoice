"""Verify the reopened master and reimported GLB of the Edric desk pilot."""

from collections import Counter
import json
from pathlib import Path
import struct
import sys

import bmesh
import bpy
from mathutils.bvhtree import BVHTree


def mesh_bvh(obj):
    vertices = [obj.matrix_world @ v.co for v in obj.data.vertices]
    faces = [tuple(face.vertices) for face in obj.data.polygons]
    return BVHTree.FromPolygons(vertices, faces, all_triangles=True)


def topology(obj):
    mesh = obj.data
    mesh.calc_loop_triangles()
    edges = Counter(edge for face in mesh.polygons for edge in face.edge_keys)
    return {
        "vertices": len(mesh.vertices),
        "triangles": len(mesh.loop_triangles),
        "open_edges": sum(count == 1 for count in edges.values()),
        "nonmanifold_edges": sum(count > 2 for count in edges.values()),
        "uv_layers": [layer.name for layer in mesh.uv_layers],
    }


def json_chunk(path):
    with path.open("rb") as stream:
        magic, version, _, size, chunk_type = struct.unpack("<4s4I", stream.read(20))
        assert magic == b"glTF" and version == 2 and chunk_type == 0x4E4F534A
        return json.loads(stream.read(size))


def welded_edges(obj):
    # glTF duplicates vertices at UV, normal and material boundaries.
    copy = bmesh.new()
    copy.from_mesh(obj.data)
    bmesh.ops.remove_doubles(copy, verts=list(copy.verts), dist=.000001)
    result = {
        "open_edges": sum(edge.is_boundary for edge in copy.edges),
        "nonmanifold_edges": sum(len(edge.link_faces) > 2 for edge in copy.edges),
    }
    copy.free()
    return result


glb, report = map(Path, sys.argv[sys.argv.index("--") + 1:])
body = bpy.data.objects["DeskShell"]
drawer = bpy.data.objects["CentralDrawer"]
scene = bpy.context.scene
scene.frame_set(1)
assert all(abs(actual - expected) < .002 for actual, expected in zip(body.dimensions, (2.2, 1.18, .8)))
assert drawer.animation_data.action is not None
closed = drawer.location.y
shell = mesh_bvh(body)
frames = {}
for frame in (1, 5, 10, 15, 19, 40, 49, 58):
    scene.frame_set(frame)
    frames[frame] = {
        "travel": round(closed - drawer.location.y, 5),
        "shell_overlap_pairs": len(shell.overlap(mesh_bvh(drawer))),
    }
assert abs(frames[19]["travel"] - .32) < .0001 and abs(frames[58]["travel"]) < .0001
assert all(sample["shell_overlap_pairs"] == 0 for sample in frames.values()), frames
packed = {image.name: list(image.size) for image in bpy.data.images if image.packed_file}
assert len(packed) == 3
doc = json_chunk(glb)
assert len(doc["images"]) == 3 and all("bufferView" in image for image in doc["images"])
assert len(doc["animations"]) == 1
assert any("normalTexture" in mat and "metallicRoughnessTexture" in mat["pbrMetallicRoughness"]
           for mat in doc["materials"])
data = {
    "blender_version": bpy.app.version_string,
    "master_shell": topology(body),
    "master_drawer": topology(drawer),
    "master_packed_textures": packed,
    "drawer_sweep": frames,
}

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(glb))
imported_body = bpy.data.objects["DeskShell"]
imported_drawer = bpy.data.objects["CentralDrawer"]
assert all(abs(actual - expected) < .002
           for actual, expected in zip(imported_body.dimensions, (2.2, 1.18, .8)))
assert imported_drawer.type == "MESH" and imported_drawer.animation_data.action is not None
data["reimport_shell"] = topology(imported_body)
data["reimport_drawer"] = topology(imported_drawer)
data["reimport_shell_welded"] = welded_edges(imported_body)
data["reimport_drawer_welded"] = welded_edges(imported_drawer)
data["reimport_materials"] = [material["name"] for material in doc["materials"]]
report.write_text(json.dumps(data, indent=2), encoding="utf-8")
print(json.dumps(data, indent=2))
