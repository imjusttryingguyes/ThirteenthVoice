"""Build a deforming surface directly from the approved, immutable B5 master."""

import argparse
import sys
from pathlib import Path

import bpy
import numpy as np


def positions(mesh):
    xyz = np.empty((len(mesh.vertices), 3), dtype=np.float32)
    mesh.vertices.foreach_get("co", xyz.ravel())
    return xyz


def collapse_priority(obj):
    x, y, z = positions(obj.data).T
    side = np.abs(x)
    eyelid = (side > 0.011) & (side < 0.058) & (z > 1.518) & (z < 1.560) & (y < -0.030)
    neck = (side < 0.075) & (z > 1.385) & (z < 1.466)
    fingers = (side > 0.385) & (z > 0.722) & (z < 0.883)
    sleeves = (side > 0.225) & (side < 0.338) & (z > 0.969) & (z < 1.139)
    priority = np.full(len(x), 1.0, dtype=np.float32)
    priority[sleeves | neck] = 0.72
    priority[eyelid | fingers] = 0.43
    group = obj.vertex_groups.new(name="B6 collapse priority")
    for weight in np.unique(priority):
        indices = np.flatnonzero(priority == weight)
        for start in range(0, len(indices), 180_000):
            group.add(indices[start:start + 180_000].tolist(), float(weight), "REPLACE")
    return group


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--triangles", type=int, default=210_000)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    model, = bpy.data.collections["01 Selected B | canonical B3 and B4 costume"].objects
    keep = {"01 Selected B | canonical B3 and B4 costume", "90 Review studio"}
    for group in list(bpy.context.scene.collection.children):
        if group.name not in keep:
            for obj in tuple(group.objects):
                bpy.data.objects.remove(obj, do_unlink=True)
            bpy.data.collections.remove(group)
    for datablocks in (bpy.data.materials, bpy.data.images):
        for block in datablocks:
            block.use_fake_user = False
    bpy.data.orphans_purge(do_recursive=True)
    bpy.ops.object.select_all(action="DESELECT")
    model.select_set(True)
    bpy.context.view_layer.objects.active = model
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    count_before = len(model.data.polygons)
    priority_name = collapse_priority(model).name
    modifier = model.modifiers.new("B6 | source UV-preserving collapse", "DECIMATE")
    modifier.ratio = args.triangles / count_before
    modifier.vertex_group = priority_name
    modifier.vertex_group_factor = 0.00012
    modifier.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    priority = model.vertex_groups.get(priority_name)
    if priority is not None:
        model.vertex_groups.remove(priority)
    model.name = "Marta B6 | deforming surface"
    model.data.name = "Marta B6 | B5 UV surface"
    model["Source"] = "B5 1f7f64c13cc8c2ddb4c8ffddae5e4ab152288837"
    model["Topology"] = "Region-biased QEM, artistic B5 UVs. Experimental deformation surface."
    bpy.context.scene.name = "Marta B6 | First Motion"
    bpy.context.preferences.filepaths.save_version = 0
    print(f"B6 shell: {count_before} to {len(model.data.polygons)} triangles; {len(model.data.vertices)} vertices", flush=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(args.output.resolve()), compress=True)


if __name__ == "__main__":
    main()
