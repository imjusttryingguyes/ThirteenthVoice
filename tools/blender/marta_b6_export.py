"""Export the B6 skeleton and matching skeletal/morph NLA tracks together."""

import argparse
import json
import struct
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from marta_b5_export import reduce_maps
from marta_b6_review import animated_objects


def header(path):
    with path.open("rb") as source:
        magic, version, length, json_length, kind = struct.unpack("<4sIIII", source.read(20))
        if magic != b"glTF" or version != 2 or length != path.stat().st_size or kind != 0x4E4F534A:
            raise RuntimeError("Malformed GLB header.")
        return json.loads(source.read(json_length))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("glb", type=Path)
    parser.add_argument("--texture-size", type=int, default=1024)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    rig, model = animated_objects()
    scene = bpy.context.scene
    scene.frame_set(1)
    bpy.ops.object.select_all(action="DESELECT")
    for guide in tuple(bpy.data.collections["02 Bind guides | inspectable quad rings"].objects):
        bpy.data.objects.remove(guide, do_unlink=True)
    rig.select_set(True)
    model.select_set(True)
    for block in (rig, model.data.shape_keys):
        for track in block.animation_data.nla_tracks:
            track.mute = False
    args.glb.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(prefix="marta-b6-gltf-") as folder:
        reduce_maps(model.data, Path(folder), args.texture_size)
        bpy.ops.export_scene.gltf(
            filepath=str(args.glb.resolve()), export_format="GLB", use_selection=True,
            export_skins=True, export_animations=True, export_morph=True,
            export_morph_animation=True, export_animation_mode="NLA_TRACKS",
            export_force_sampling=True, export_frame_range=False,
            export_anim_slide_to_zero=True, export_tangents=True,
        )
    scene_header = header(args.glb)
    clips = {
        action["name"]: sorted({channel["target"]["path"] for channel in action["channels"]})
        for action in scene_header.get("animations", [])
    }
    expected = {track.name for track in rig.animation_data.nla_tracks}
    if set(clips) != expected or len(scene_header.get("skins", [])) != 1:
        raise RuntimeError(f"Invalid skin or animation export: {clips}")
    if "weights" not in clips["B6 Idle"] or "weights" not in clips["B6 Face Tests"]:
        raise RuntimeError("Blink morph animation is missing from the exported actions.")
    print(json.dumps({"clips": clips, "bytes": args.glb.stat().st_size}, indent=2), flush=True)


if __name__ == "__main__":
    main()
