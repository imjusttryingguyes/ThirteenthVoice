"""Create a compact material-preserving GLB from the selected Marta B5 mesh."""

import argparse
import io
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import bpy
from PIL import Image


def reduce_maps(mesh, directory, size):
    previews = {}
    for material in mesh.materials:
        for node in material.node_tree.nodes:
            if node.type != "TEX_IMAGE" or not node.image:
                continue
            image = node.image
            if max(image.size) <= size:
                continue
            if image not in previews:
                path = directory / f"preview_{len(previews):02d}.png"
                with Image.open(io.BytesIO(image.packed_file.data)) as source:
                    source.thumbnail((size, size), Image.Resampling.LANCZOS)
                    source.save(path)
                preview = bpy.data.images.load(str(path), check_existing=False)
                preview.colorspace_settings.name = image.colorspace_settings.name
                previews[image] = preview
            node.image = previews[image]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("glb", type=Path)
    parser.add_argument("--triangles", type=int, default=320_000)
    parser.add_argument("--texture-size", type=int, default=1024)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])

    model, = bpy.data.collections["01 Selected B | canonical B3 and B4 costume"].objects
    for obj in tuple(bpy.data.objects):
        if obj != model:
            bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.orphans_purge(do_recursive=True)
    bpy.context.view_layer.objects.active = model
    model.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    model.data.calc_loop_triangles()
    source_triangles = len(model.data.loop_triangles)
    modifier = model.modifiers.new("GLB review reduction", "DECIMATE")
    modifier.ratio = min(1.0, args.triangles / source_triangles)
    modifier.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    model.data.calc_loop_triangles()
    triangle_count = len(model.data.loop_triangles)
    print(f"Reduced {source_triangles} to {triangle_count} triangles, {len(model.data.vertices)} vertices", flush=True)
    if not 0 < triangle_count <= args.triangles + 32:
        raise RuntimeError(f"Unexpected reduction result: {triangle_count} triangles.")

    args.glb.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(prefix="marta-b5-glb-") as folder:
        reduce_maps(model.data, Path(folder), args.texture_size)
        bpy.ops.export_scene.gltf(
            filepath=str(args.glb.resolve()), export_format="GLB", use_selection=True,
            export_image_format="AUTO", export_tangents=True,
        )
    if args.glb.stat().st_size < 1024:
        raise RuntimeError("The GLB is empty.")


if __name__ == "__main__":
    main()
