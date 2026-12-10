"""Measure saved B6 checkpoints and independently reopen the exported GLB."""

import argparse
import json
import math
import sys
from collections import Counter
from pathlib import Path

import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from marta_b6_deform import Limb, SHAPE_NAMES, xyz
from marta_b6_review import animated_objects, select_clip


def triangles(mesh):
    mesh.calc_loop_triangles()
    faces = np.empty((len(mesh.loop_triangles), 3), dtype=np.int32)
    mesh.loop_triangles.foreach_get("vertices", faces.ravel())
    return faces


def points_in_pose(model):
    graph = bpy.context.evaluated_depsgraph_get()
    return xyz(model.evaluated_get(graph).data)


def topology(points, faces, weld=False):
    if weld:
        _, inverse = np.unique(np.rint(points * 1_000_000).astype(np.int64), axis=0, return_inverse=True)
        faces = inverse[faces]
    edge = np.concatenate((faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]))
    stride = int(faces.max()) + 1
    a, b = edge.T
    keys = np.sort((np.minimum(a, b).astype(np.int64) * stride + np.maximum(a, b)) * 2 + (a > b))
    _, start, frequency = np.unique(keys >> 1, return_index=True, return_counts=True)
    both = start[frequency == 2]
    return {
        "boundary": int(np.count_nonzero(frequency == 1)),
        "nonmanifold": int(np.count_nonzero(frequency > 2)),
        "inconsistent_winding": int(np.count_nonzero(keys[both] == keys[both + 1])),
    }


def edge_scale(rest, posed, faces):
    baseline = np.linalg.norm(rest[faces] - rest[np.roll(faces, -1, axis=1)], axis=2)
    current = np.linalg.norm(posed[faces] - posed[np.roll(faces, -1, axis=1)], axis=2)
    valid = baseline > .00012
    ratio = current[valid] / baseline[valid]
    return {
        "edge_ratios_p05_p50_p95": np.round(np.percentile(ratio, [5, 50, 95]), 3).tolist(),
        "nearly_collapsed_edges": int(np.count_nonzero(ratio < .10)),
        "max_delta_mm": round(1000 * float(np.linalg.norm(posed[faces] - rest[faces], axis=2).max()), 3),
    }


def local_overlaps(points, faces, region):
    local = faces[region]
    refs, inverse = np.unique(local.ravel(), return_inverse=True)
    patches = [tuple(tri) for tri in inverse.reshape(-1, 3)]
    bvh = BVHTree.FromPolygons(points[refs].tolist(), patches, all_triangles=True)
    return {(a, b) for a, b in bvh.overlap(bvh) if a < b and set(patches[a]).isdisjoint(patches[b])}


def finger_sections(points, faces, side, sign):
    limb = Limb.measured(side, sign)
    axis = np.asarray((limb.fingertips - limb.knuckles).normalized())
    p = (points - np.asarray(limb.knuckles)) @ axis
    local = faces[(sign * points[faces, 0] > .34).all(axis=1) & (points[faces, 2] < .935).all(axis=1)]
    stats = {}
    for offset in (.018, .030, .042, .054, .066):
        section = p[local] >= offset
        crossing = local[section.any(axis=1) & ~section.all(axis=1)]
        links = {}
        for triangle in crossing:
            edges = []
            for a, b in zip(triangle, np.roll(triangle, -1)):
                if (p[a] >= offset) != (p[b] >= offset):
                    edges.append((min(a, b), max(a, b)))
            if len(edges) == 2:
                a, b = edges
                links.setdefault(a, set()).add(b)
                links.setdefault(b, set()).add(a)
        seen = set()
        contours = []
        for start in links:
            if start in seen:
                continue
            visited = [start]
            seen.add(start)
            for node in visited:
                for neighbor in links[node]:
                    if neighbor not in seen:
                        seen.add(neighbor)
                        visited.append(neighbor)
            contours.append(len(visited))
        stats[str(round(offset * 1000))] = sorted(contours, reverse=True)
    return stats


def measure_poses(rig, model, rest, faces):
    labels = json.loads(bpy.context.scene["B6 checkpoints"])
    x, _, z = rest.T
    selectors = {
        "neck": (np.abs(x) < .117) & (z > 1.335) & (z < 1.478),
        "sleeves": (np.abs(x) > .128) & (z > .990) & (z < 1.376),
        "hands": (np.abs(x) > .330) & (z > .732) & (z < .948),
        "eyes": (np.abs(x) < .065) & (z > 1.518) & (z < 1.556),
    }
    regions = {name: selector[faces].all(axis=1) for name, selector in selectors.items()}
    neutral = {name: local_overlaps(rest, faces, regions[name]) for name in ("neck", "sleeves", "hands")}
    material_index = np.empty(len(faces), dtype=np.int32)
    model.data.polygons.foreach_get("material_index", material_index)
    family = ("neck", "sleeves", "hands", "eyes")
    diagnostics = {}
    for (clip, frames), zone in zip(labels.items(), family):
        diagnostics[clip] = {}
        for name, frame in frames.items():
            select_clip(clip, frame)
            posed = points_in_pose(model)
            if not np.isfinite(posed).all() or len(posed) != len(rest):
                raise RuntimeError(f"Invalid evaluated geometry at {clip}/{name}.")
            stats = edge_scale(rest, posed, faces[regions[zone]])
            if zone in neutral:
                intersect = local_overlaps(posed, faces, regions[zone])
                new = intersect - neutral[zone]
                stats["local_overlaps"] = len(intersect)
                stats["local_overlaps_new_vs_neutral"] = len(new)
                if zone == "neck":
                    local_materials = material_index[regions[zone]]
                    stats["new_pairs_by_material_slot"] = dict(Counter(
                        "/".join(str(slot) for slot in sorted((local_materials[a], local_materials[b]))) for a, b in new
                    ))
            if zone == "neck":
                b = rig.pose.bones["head"]
                stats["head_angle_deg"] = round(math.degrees(
                    b.bone.matrix_local.to_quaternion().rotation_difference(b.matrix.to_quaternion()).angle), 2)
            if zone == "sleeves":
                for bone in ("forearm.L", "forearm.R", "upper_arm.R"):
                    stats[bone + "_deg"] = round(math.degrees(rig.pose.bones[bone].rotation_quaternion.angle), 2)
            if zone == "eyes":
                stats["blink"] = round(model.data.shape_keys.key_blocks["Blink"].value, 4)
                stats["gaze"] = round(model.data.shape_keys.key_blocks["Gaze left"].value, 4)
            diagnostics[clip][name] = stats
    diagnostics["rest_local_overlaps"] = {name: len(pairs) for name, pairs in neutral.items()}
    return diagnostics


def mesh_info(obj):
    return {
        "vertices": len(obj.data.vertices),
        "triangles": len(triangles(obj.data)),
        "materials": len(obj.material_slots),
        "shape_keys": [key.name for key in obj.data.shape_keys.key_blocks] if obj.data.shape_keys else [],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("master", type=Path)
    parser.add_argument("glb", type=Path)
    parser.add_argument("json", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    bpy.ops.wm.open_mainfile(filepath=str(args.master.resolve()), load_ui=False)
    rig, model = animated_objects()
    if rig.type != "ARMATURE" or len(rig.data.bones) != 16:
        raise RuntimeError("Unexpected saved rig.")
    if not any(mod.type == "ARMATURE" and mod.object == rig for mod in model.modifiers):
        raise RuntimeError("B6 mesh is not skinned to its rig.")
    images = [img for img in bpy.data.images if img.users and img.source == "FILE"]
    if not images or any(img.packed_file is None for img in images):
        raise RuntimeError("A texture is not packed.")
    if not all(key in model.data.shape_keys.key_blocks for key in SHAPE_NAMES):
        raise RuntimeError("Saved deformation keys incomplete.")
    for v in model.data.vertices:
        if not 1 <= len(v.groups) <= 4 or abs(sum(g.weight for g in v.groups) - 1) > 1e-6:
            raise RuntimeError(f"Invalid binding weights for vertex {v.index}.")
    select_clip("B6 Idle", 1)
    rest = points_in_pose(model)
    faces = triangles(model.data)
    info = mesh_info(model)
    info["bones"] = len(rig.data.bones)
    info["textures"] = [(img.name, tuple(img.size)) for img in images]
    info["action_names"] = sorted(action.name for action in bpy.data.actions)
    info["neutral_max_delta_mm"] = round(1000 * float(np.linalg.norm(rest - xyz(model.data), axis=1).max()), 5)
    info["topology"] = topology(rest, faces)
    if info["topology"]["boundary"] or info["topology"]["nonmanifold"] or info["neutral_max_delta_mm"] > .01:
        raise RuntimeError(f"Unexpected open geometry or neutral offset. {info}")
    results = {
        "master": info,
        "poses": measure_poses(rig, model, rest, faces),
        "hand_sections_mm": {side: finger_sections(rest, faces, side, sign) for side, sign in (("L", 1), ("R", -1))},
    }

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(args.glb.resolve()), merge_vertices=True, disable_bone_shape=True)
    imported, = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    imported_rig, = [obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE"]
    results["glb"] = mesh_info(imported) | {
        "bones": len(imported_rig.data.bones),
        "actions": sorted(action.name for action in bpy.data.actions),
        "topology": topology(xyz(imported.data), triangles(imported.data), weld=True),
        "bytes": args.glb.stat().st_size,
    }
    if results["glb"]["triangles"] != info["triangles"] or results["glb"]["bones"] != 16:
        raise RuntimeError("Independent GLB mesh or skeleton differs.")
    args.json.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps(results, ensure_ascii=False), flush=True)


if __name__ == "__main__":
    main()
