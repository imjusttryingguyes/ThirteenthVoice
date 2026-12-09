#!/usr/bin/env python3
"""Marta B1 — anatomical face *study* on the original Blender Studio human mesh.

NOT A FINISHED OR ARTIST-APPROVED CHARACTER. This is an editable landmark-guided
clay block-in for art direction. No BoxMesh stand-ins, additional face spheres,
material noise, new anatomy topology or automatic transfer into the game.

Blender 4.5:
 blender -b --python tools/blender/marta_b1_face_study.py -- \
   --base art/characters/marta/wip/Marta_CC0_Anatomical_Basemesh_v01.blend \
   --output art/characters/marta/sculpt/b1_study

This script intentionally uses *small* directional deformations on the CC0
studio anatomy. It is a preparatory parametric sculpture, NOT manual sculpting
or a replacement for artist-reviewed work based on Marta's concept sheet.
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

SOURCE_MESH = "GEO-body_female_realistic"
SCULPT_NAME = "Marta_B1_Facial_Anatomy_Study_v01"
BONE_NAME = "B1_01_Bone_And_Cheek_Planes"
AGE_NAME = "B1_02_Wrinkles_And_Fold_Planes"
EXPRESSION_NAME = "B1_03_Expression_Asymmetry"
EYES = [
    "GEO-body_female_realistic.eye.L",
    "GEO-body_female_realistic.eye.R",
]
SOURCE_LICENSE = "CC0 1.0"
SOURCE_PROVENANCE = (
    "Blender Studio Human Base Meshes v1.4.1, Body Female - Realistic"
)


def arguments():
    after = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    return parser.parse_args(after)


def gauss(x, z, cx, cz, sx, sz):
    return math.exp(-0.5 * (((x - cx) / sx) ** 2 + ((z - cz) / sz) ** 2))


def clamp01(v):
    return max(0.0, min(1.0, v))


def smoothstep(v):
    t = clamp01(v)
    return t * t * (3.0 - 2.0 * t)


def face_mask(x, y, z):
    # The head is at z~1.43..1.66m and faces negative Blender Y.
    # Attenuate deformations smoothly on the side and rear cranium.
    forward = smoothstep((-y - 0.024) / 0.065)
    head = smoothstep((z - 1.408) / 0.045)
    return forward * head * smoothstep((0.095 - abs(x)) / 0.025)


def line_distance_2d(x, z, a, b):
    ax, az = a
    bx, bz = b
    dx, dz = bx - ax, bz - az
    t = clamp01(((x - ax) * dx + (z - az) * dz) / max(1e-10, dx * dx + dz * dz))
    return math.hypot(x - (ax + t * dx), z - (az + t * dz))


def crease(x, z, polyline, radius=0.0032):
    distance = min(
        line_distance_2d(x, z, a, b)
        for a, b in zip(polyline[:-1], polyline[1:])
    )
    return math.exp(-0.5 * (distance / radius) ** 2)


def bone_and_cheeks(x, y, z):
    m = face_mask(x, y, z)
    dx = dy = dz = 0.0
    if m <= 0:
        return Vector((0, 0, 0))
    for sign in (-1, 1):
        # Clear planes at upper cheekbones, slight loss of cheek fullness below.
        cheek = gauss(x, z, sign * .055, 1.512, .021, .024)
        hollow = gauss(x, z, sign * .047, 1.479, .018, .022)
        temple = gauss(x, z, sign * .070, 1.573, .014, .022)
        jaw = gauss(x, z, sign * .065, 1.448, .022, .022)
        brow = gauss(x, z, sign * .032, 1.574, .022, .012)
        dx += sign * (.0027 * cheek - .0026 * temple + .0021 * jaw)
        dy += (-.0042 * cheek + .0059 * hollow + .0020 * temple
               - .0020 * brow - .0014 * jaw)
        # Shift outer eyebrow plane down slightly without moving eyeballs.
        dz -= .0008 * gauss(x, z, sign*.050, 1.566, .012, .012)

    # Mature, more prominent nose bridge; firmer central chin.
    dy -= .0022 * gauss(x, z, .0, 1.514, .015, .021)
    dy -= .0016 * gauss(x, z, .0, 1.437, .022, .013)
    dz -= .0010 * gauss(x, z, .0, 1.432, .033, .017)
    return m * Vector((dx, dy, dz))


def folds_and_wrinkles(x, y, z):
    m = face_mask(x, y, z)
    if m <= 0:
        return Vector((0, 0, 0))
    dy = dz = 0.0
    for sign in (-1, 1):
        # Nasolabial: from nostril, outside the cheek, into mouth corners.
        nasolabial = [
            (sign*.028, 1.512),
            (sign*.038, 1.497),
            (sign*.043, 1.479),
            (sign*.040, 1.462),
        ]
        ridge = [
            (sign*.035, 1.512),
            (sign*.046, 1.491),
            (sign*.050, 1.470),
        ]
        dy += .0027 * crease(x,z,nasolabial,.0037)
        dy -= .0019 * crease(x,z,ridge,.0047)
        # Lower eyelids: aged, slightly swollen folds under the eyeballs.
        dy += .0025 * gauss(x,z,sign*.034,1.537,.018,.0048)
        dy -= .0018 * gauss(x,z,sign*.034,1.532,.019,.0064)
        # Lateral eye lines / crow's feet, avoid hard drawn-on wrinkles.
        for points in (
            [(sign*.051,1.552),(sign*.067,1.555),(sign*.075,1.553)],
            [(sign*.053,1.545),(sign*.072,1.542)],
            [(sign*.052,1.538),(sign*.067,1.530)],
        ):
            dy += .00135 * crease(x,z,points,.0020)
        # Mouth-to-jaw folds, subtle and different from lip surface itself.
        dy += .0018 * crease(
            x,z,[(sign*.032,1.458),(sign*.040,1.445),(sign*.044,1.438)],.0031
        )
        # Slight hollowness by the outer brow.
        dy += .0013 * gauss(x,z,sign*.059,1.572,.008,.016)
    # Glabellar creases and a few weak transverse forehead furrows.
    for center_x in (-.010, .011):
        dy += .0014 * gauss(x,z,center_x,1.582,.0024,.015)
    for center_z, strength in ((1.598,.0010),(1.620,.00075)):
        dy += strength * gauss(x,z,0,center_z,.052,.0025)
    return m * Vector((0, dy, dz))


def expression_asymmetry(x, y, z):
    m = face_mask(x, y, z)
    if m <= 0:
        return Vector((0, 0, 0))
    dy = dz = 0.0
    # Raised left brow, reserved mouth corner, a physically subtle imbalance.
    if x < 0:
        dz += .0013 * gauss(x,z,-.037,1.571,.021,.011)
    else:
        dz -= .0008 * gauss(x,z,.041,1.570,.019,.012)
    for side in (-1,1):
        c = gauss(x,z,side*.031,1.457,.011,.007)
        dz -= (.0021 if side > 0 else .0014) * c
        dy += .0011 * c
    return m * Vector((0,dy,dz))


def set_shape_key(body, key_name, func):
    # Every shape key is relative to the unmodified CC0 "Basis", not a
    # duplicated cumulative deformation; the artist can dial them separately.
    if body.data.shape_keys is None:
        body.shape_key_add(name="Basis")
    basis = body.data.shape_keys.key_blocks["Basis"]
    key = body.shape_key_add(name=key_name, from_mix=False)
    key.slider_min = 0.0
    key.slider_max = 1.3
    inverse = body.matrix_world.inverted_safe().to_3x3()
    changed = 0
    movements = []
    for i, source in enumerate(basis.data):
        world = body.matrix_world @ source.co
        delta = func(world.x,world.y,world.z)
        if delta.length < 0.000001:
            continue
        target = source.co + inverse @ delta
        key.data[i].co = target
        changed += 1
        movements.append(round(delta.length*1000,4))
    key.value = 1.0
    key.mute = False
    return {
        "name": key_name,
        "changed_vertices": changed,
        "max_shift_mm": max(movements) if movements else 0.0,
        "median_shift_mm": sorted(movements)[len(movements)//2] if movements else 0.0,
    }


def prepare_lighting_and_cameras():
    for obj in list(bpy.data.objects):
        if obj.type in ("CAMERA","LIGHT"):
            bpy.data.objects.remove(obj,do_unlink=True)
    world = bpy.context.scene.world
    if world is None:
        world=bpy.data.worlds.new("Marta clay review")
        bpy.context.scene.world=world
    world.use_nodes=True
    bg=world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (.19,.175,.17,1)
        bg.inputs["Strength"].default_value = .60

    def light(name,pos,power,size):
        bpy.ops.object.light_add(type="AREA",location=pos)
        obj=bpy.context.object
        obj.name=name
        obj.data.energy=power
        obj.data.shape="DISK"
        obj.data.size=size

    light("Marta clay left",(-1.3,-1.75,2.5),180,1.2)
    light("Marta clay rim",(1.0,1.1,2.05),205,1.5)
    light("Marta clay soft fill",(1.6,-1.4,1.6),95,2.1)

    def cam(name,pos,look,scale=.41):
        bpy.ops.object.camera_add(location=pos)
        obj=bpy.context.object
        obj.name=name
        obj.rotation_euler=(Vector(look)-obj.location).to_track_quat("-Z","Y").to_euler()
        obj.data.type="ORTHO"
        obj.data.ortho_scale=scale
        return obj

    return [
        ("front",cam("B1_FRONT",(0,-2.2,1.535),(0,0,1.525))),
        ("three_quarter",cam("B1_THREE_QUARTER",(1.35,-1.95,1.59),(0,0,1.525))),
        ("profile",cam("B1_PROFILE",(2.4,-.03,1.56),(0,0,1.52))),
    ]


def render_quality_views(output,body,eyes,cameras):
    scene=bpy.context.scene
    scene.render.engine="CYCLES"
    scene.cycles.device="CPU"
    scene.cycles.samples=18
    scene.render.resolution_x=760
    scene.render.resolution_y=820
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format="PNG"

    vals=[body.data.shape_keys.key_blocks[name] for name in
          (BONE_NAME,AGE_NAME,EXPRESSION_NAME)]
    for shape in vals: shape.value=0.0
    # One identical 'before' camera preserves honest comparison.
    scene.camera=cameras[0][1]
    scene.render.filepath=str(output/"B1_before_front.png")
    bpy.ops.render.render(write_still=True)

    for shape in vals: shape.value=1.0
    results=["B1_before_front.png"]
    for name,camera in cameras:
        scene.camera=camera
        scene.render.filepath=str(output/("B1_after_"+name+".png"))
        bpy.ops.render.render(write_still=True)
        results.append("B1_after_"+name+".png")
    return results


def write_artist_notes():
    notes=bpy.data.texts.get("START_HERE_B1_NOT_APPROVED.txt")
    if notes is None:
        notes=bpy.data.texts.new("START_HERE_B1_NOT_APPROVED.txt")
    notes.write(
        "MARTA — B1 facial anatomy study (NOT approved / NOT final)\n"
        "\n"
        "Created from official CC0 Blender Studio Body Female - Realistic base.\n"
        "Three independent relative shape keys are applied at 1.0:\n"
        "  B1_01_Bone_And_Cheek_Planes: mature cheeks, jaw, temples, brow, nose.\n"
        "  B1_02_Wrinkles_And_Fold_Planes: eyelids, nasolabial folds, brow lines.\n"
        "  B1_03_Expression_Asymmetry: brow height and mouth corners.\n"
        "These are *parameterized preparatory forms*, NOT hand-sculpted likeness.\n"
        "\n"
        "REQUIRED ARTIST PASS BEFORE B1 ACCEPTANCE:\n"
        " - Sculpt actual age and characteristic bone structure to approved art.\n"
        " - Check orbital sockets, lids, mouth, chin, nose, ear, neck anatomy.\n"
        " - Individualize severe/warm facial acting across 4 emotions.\n"
        " - Hair / costume / keys are separate B2 work; do not fake with boxes.\n"
        " - Preserve topology and eyes; verify both eyes remain near z=1.55m.\n"
        "\n"
        "Do not expose nude CC0 anatomy as a finished in-game character.\n"
        "Do not replace Study3D/Marta without real artistic user review.\n"
    )


def main():
    args=arguments()
    if not args.base.is_file():
        raise FileNotFoundError(str(args.base))
    args.output.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=str(args.base))

    body=bpy.data.objects.get(SOURCE_MESH)
    eyes=[bpy.data.objects.get(name) for name in EYES]
    if body is None or body.type!="MESH" or any(o is None for o in eyes):
        raise RuntimeError("B0 anatomically correct body and eyes not found")
    if len(body.data.vertices)<9000:
        raise RuntimeError("B0 mesh vertex count unexpectedly low")

    # First verifying *original* source is still sculptable.
    for obj in (body,*eyes):
        obj.hide_viewport=False
        obj.hide_render=False

    stages=[
        set_shape_key(body,BONE_NAME,bone_and_cheeks),
        set_shape_key(body,AGE_NAME,folds_and_wrinkles),
        set_shape_key(body,EXPRESSION_NAME,expression_asymmetry),
    ]
    if min(stage["changed_vertices"] for stage in stages)<100:
        raise RuntimeError("A face study deformation did not affect real mesh vertices")

    write_artist_notes()
    cameras=prepare_lighting_and_cameras()

    # Keep original source topology and UVs; save native editable master first.
    bpy.context.preferences.filepaths.save_version=0
    filepath=args.output/(SCULPT_NAME+".blend")
    bpy.ops.wm.save_as_mainfile(filepath=str(filepath),compress=True)

    images=render_quality_views(args.output,body,eyes,cameras)
    # All relative keys remain visible and individually editable at 1.0.
    bpy.ops.wm.save_as_mainfile(filepath=str(filepath),compress=True)

    for other in bpy.context.selected_objects: other.select_set(False)
    for obj in (body,*eyes):obj.select_set(True)
    bpy.context.view_layer.objects.active=body
    preview=args.output/(SCULPT_NAME+"_preview.glb")
    bpy.ops.export_scene.gltf(
        filepath=str(preview),export_format="GLB",use_selection=True,
        export_apply=False,export_animations=False,export_morph=True
    )

    for filename in [str(filepath),str(preview),*(str(args.output/f) for f in images)]:
        if not Path(filename).is_file() or Path(filename).stat().st_size<=2000:
            raise RuntimeError("Expected real file missing/empty: "+filename)

    provenance={
        "phase":"B1 facial anatomy parametric study; NOT artist approved",
        "base":"Blender Studio CC0 Human Base Meshes v1.4.1",
        "source_mesh":SOURCE_MESH,
        "license":SOURCE_LICENSE,
        "creative_source":"Author-approved Marta character sheet in conversation; not stored in public repository",
        "basis_vertices":len(body.data.vertices),
        "editable_shapes":stages,
        "source_unchanged":True,
        "sculpt_status":"Preliminary editable landmark-guided blocking; manual sculpt and likeness review still required",
        "hair_and_costume_status":"Not built (B2); nude anatomical source never treated as finished game art",
        "Godot_integration_status":"Not integrated, no replacement of approved character",
        "output_blend":filepath.name,
        "output_glb":preview.name,
        "review_images":images,
        "art_approved":False,
    }
    (args.output/"B1_face_study_provenance.json").write_text(
        json.dumps(provenance,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    print("MARTA_B1_STUDY_OK",json.dumps(provenance,ensure_ascii=False))


if __name__=="__main__":
    main()
