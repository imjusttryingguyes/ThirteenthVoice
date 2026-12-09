#!/usr/bin/env python3
"""Build a comparative Blender atelier for Marta B1, WITHOUT replacing her mesh.

Requires Blender 4.5+, existing verified B1 .blend and CC0 age-head reference GLB.
This scene holds a properly scaled and separately named third-party reference
next to Marta's original *editable* anatomical sketch. It makes no sculptural
claims and must never be exported as the final game character.
"""
import argparse, hashlib, json, math, sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

MARTA="GEO-body_female_realistic"
BASENAME="Marta_B1_Age_Atelier_WIP_v01"
REF_URL="https://mint.gg/free-3d-models/old-woman-head"
REF_FILE_URL="https://cdn.mint.gg/owned-artifacts/3ac489e5fc771cda3e983fb4c71010095db7b6cdd2a3b21c7459e1cf20ae9fa6"

def args():
    argv=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    p=argparse.ArgumentParser()
    p.add_argument("--marta-blend",type=Path,required=True)
    p.add_argument("--reference-glb",type=Path,required=True)
    p.add_argument("--output",type=Path,required=True)
    return p.parse_args(argv)

def mesh_objects():
    return [o for o in bpy.data.objects if o.type=="MESH"]

def corners(objects):
    return [o.matrix_world@Vector(c) for o in objects for c in o.bound_box]

def bounds(objects):
    pts=corners(objects)
    if not pts: raise RuntimeError("Reference has no actual mesh geometry")
    return (Vector((min(p.x for p in pts),min(p.y for p in pts),min(p.z for p in pts))),
            Vector((max(p.x for p in pts),max(p.y for p in pts),max(p.z for p in pts))))

def collection_for_reference(imported):
    collection=bpy.data.collections.new("AGE_REFERENCE_ONLY_CC0_NOT_MARTA")
    bpy.context.scene.collection.children.link(collection)
    for obj in imported:
        if obj.type in ("MESH","EMPTY"):
            for old in list(obj.users_collection):
                old.objects.unlink(obj)
            collection.objects.link(obj)
        obj["license"]="CC0 1.0"
        obj["purpose"]="Age planes reference only; NEVER integrated into game"
        obj["source"]=REF_URL
    return collection

def clean_and_place(imported):
    meshes=[obj for obj in imported if obj.type=="MESH"]
    if not meshes: raise RuntimeError("The downloaded CC0 asset contains no 3D mesh")
    size=sum(len(o.data.polygons) for o in meshes)
    if size<3000:raise RuntimeError("Age reference is too sparse to be a serious 3D facial study")
    low,high=bounds(meshes)
    original_center=(low+high)*.5
    original_height=high.z-low.z
    if original_height<.1 or original_height>10:
        raise RuntimeError("Implausible old-woman GLB import height: "+str(original_height))
    # The CC0 head contains the neck/bust, hence 0.43m total.
    # The original B1 face center is around 1.52m, with body height ~1.66m.
    factor=.43/original_height
    target=Vector((.68,0,1.485))
    local_move=Matrix.Translation(-original_center)
    scale=Matrix.Diagonal((factor,factor,factor,1))
    place=Matrix.Translation(target)
    roots=[o for o in imported if o.parent not in imported]
    for obj in roots:
        obj.matrix_world=place@scale@local_move@obj.matrix_world
    # Save original imported UV/color and artist-generated age details as-is.
    low2,high2=bounds(meshes)
    if abs((high2.z-low2.z)-.43)>.012:
        raise RuntimeError("Referenced CC0 bust normalized to wrong height")
    return meshes, {"meshes":len(meshes),"polygons":size,
                    "size_m":(high2-low2)[:],"center_world_m":((high2+low2)*.5)[:]}

def age_lighting():
    for obj in list(bpy.data.objects):
        if obj.type in ("CAMERA","LIGHT"):
            bpy.data.objects.remove(obj,do_unlink=True)
    world=bpy.context.scene.world
    if world is None: world=bpy.data.worlds.new("B1 Atelier Overcast")
    bpy.context.scene.world=world
    world.use_nodes=True
    background=world.node_tree.nodes.get("Background")
    if background:
        background.inputs["Color"].default_value=(.31,.275,.24,1)
        background.inputs["Strength"].default_value=.65
    def light(name,power,pos,size):
        bpy.ops.object.light_add(type="AREA",location=pos)
        obj=bpy.context.object;obj.name=name
        obj.data.energy=power;obj.data.shape="DISK";obj.data.size=size
    light("Old window - matte key",240,(-2,-3,2.75),2.6)
    light("Soft neutral fill",140,(2.1,-2.1,2.15),2.4)
    light("Rim for jaw contours",110,(.2,1.7,2.0),2.2)

def camera(name,x,quarter=False):
    loc=(x+(1.25 if quarter else 0),-2.4,1.60)
    look=(x,0,1.51)
    bpy.ops.object.camera_add(location=loc)
    cam=bpy.context.object;cam.name=name
    cam.rotation_euler=(Vector(look)-cam.location).to_track_quat("-Z","Y").to_euler()
    cam.data.type="ORTHO";cam.data.ortho_scale=.62
    return cam

def make_material():
    mat=bpy.data.materials.new("CLAY_QA_NEUTRAL | NOT FINAL")
    mat.diffuse_color=(.42,.39,.37,1)
    mat.roughness=1.0
    mat.use_nodes=True
    bsdf=mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value=(.42,.39,.37,1)
        bsdf.inputs["Roughness"].default_value=.98
    return mat

def render_views(output,source,reference):
    render=bpy.context.scene.render
    render.engine="CYCLES"
    bpy.context.scene.cycles.device="CPU"
    bpy.context.scene.cycles.samples=16
    render.resolution_x=660
    render.resolution_y=800
    render.resolution_percentage=100
    render.image_settings.file_format="PNG"

    created=[]
    cameras=[
        ("marta_b1_clay_front",source,False,"marta"),
        ("age_head_textured_front",reference,False,"ref"),
        ("age_head_textured_three_quarter",reference,True,"ref"),
        ("age_head_clay_front",reference,False,"clay"),
        ("age_head_clay_three_quarter",reference,True,"clay"),
    ]
    matte=make_material()
    original_slots={}
    for obj in reference:
        original_slots[obj.name]=[m for m in obj.data.materials]
    for name,active,angled,mode in cameras:
        for obj in mesh_objects():
            obj.hide_render=obj not in active
        for obj in reference:
            obj.data.materials.clear()
            if mode=="clay":obj.data.materials.append(matte)
            else:
                for material in original_slots[obj.name]:
                    if material is not None:obj.data.materials.append(material)
        at=.68 if mode in ("ref","clay") else 0
        bpy.context.scene.camera=camera("QA_"+name,at,angled)
        render.filepath=str(output/(name+".png"))
        bpy.ops.render.render(write_still=True)
        created.append(name+".png")
    # Restore true CC0 source materials, save both meshes visible side by side.
    for obj in reference:
        obj.data.materials.clear()
        for material in original_slots[obj.name]:
            if material is not None:obj.data.materials.append(material)
    for obj in mesh_objects():obj.hide_render=False
    return created

def note_in_blender(stats):
    content=(
        "MARTA / B1.5 ATELIER — REFERENCE ONLY\n"
        "Marta face (x=0) = unchanged editable B1 clay study.\n"
        "Elderly head (x=+0.68) = SEPARATE Mint-generated CC0 age reference.\n"
        "This is NOT Marta, not a manual sculpt, not suitable as a game character.\n"
        "Use reference only for primary forehead/orbit/cheek/nasolabial structure.\n"
        "Do not copy the older head's hairstyle, relaxed eyes, face identity or texture.\n"
        "To hand-sculpt Marta: switch to Sculpt Mode on the B1 body, use\n"
        "Draw Sharp, Clay Strips, Scrape/Peaks, Grab, Smooth thoughtfully.\n"
        "Compare actual ages without counting polygons or scripted wrinkles.\n"
        "Never export AGE_REFERENCE_ONLY_CC0_NOT_MARTA into the game.\n"
        "Author-approved Marta concept lives in the user conversation, NOT GitHub.\n"
        "Source: "+REF_URL+"\n"
        "License: CC0 1.0; reference by model creator Mint.\n"
        "Imported ref polygon count: "+str(stats["polygons"])+"\n"
    )
    text=bpy.data.texts.get("READ_FIRST__AGE_REFERENCE_NOT_MARTA.txt")
    if text is None:text=bpy.data.texts.new("READ_FIRST__AGE_REFERENCE_NOT_MARTA.txt")
    text.write(content)

def main():
    a=args()
    if not a.marta_blend.is_file() or not a.reference_glb.is_file():
        raise FileNotFoundError("Both native B1 and CC0 external GLB are required")
    a.output.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=str(a.marta_blend))
    marta=bpy.data.objects.get(MARTA)
    if marta is None or marta.type!="MESH" or len(marta.data.vertices)<9000:
        raise RuntimeError("Unmodified B1 master with real human topology not found")
    names=("B1_01_Bone_And_Cheek_Planes","B1_02_Wrinkles_And_Fold_Planes","B1_03_Expression_Asymmetry")
    if marta.data.shape_keys is None or any(n not in marta.data.shape_keys.key_blocks for n in names):
        raise RuntimeError("Existing face B1 editable sculpt shape keys are missing")
    existing=set(bpy.data.objects.keys())
    bpy.ops.import_scene.gltf(filepath=str(a.reference_glb))
    imported=[o for o in bpy.data.objects if o.name not in existing]
    reference,stats=clean_and_place(imported)
    collection_for_reference(imported)
    age_lighting()
    note_in_blender(stats)
    original_ref_sha=hashlib.sha256(a.reference_glb.read_bytes()).hexdigest()

    bpy.context.preferences.filepaths.save_version=0
    filepath=a.output/(BASENAME+".blend")
    bpy.ops.wm.save_as_mainfile(filepath=str(filepath),compress=True)
    shots=render_views(a.output,[marta]+[bpy.data.objects[n] for n in (
        "GEO-body_female_realistic.eye.L","GEO-body_female_realistic.eye.R"
    ) if bpy.data.objects.get(n)],reference)
    bpy.ops.wm.save_as_mainfile(filepath=str(filepath),compress=True)
    metadata={
        "atelier":"B1.5: external age-anatomy comparison, not Marta sculpt",
        "base":"Marta B1 source BLEND with unchanged three editable shape keys",
        "reference_provider":"Mint",
        "reference_url":REF_URL,
        "reference_direct_file":REF_FILE_URL,
        "reference_license":"CC0 1.0 (declared by Mint)",
        "reference_sha256":original_ref_sha,
        "reference_mesh_stats":stats,
        "master_blend":filepath.name,
        "review_renders":shots,
        "character_changed":False,
        "game_model_changed":False,
        "art_approved":False,
        "manual_sculpt_completed":False,
    }
    (a.output/"B1_age_reference_provenance.json").write_text(
        json.dumps(metadata,indent=2,ensure_ascii=False)+"\n",encoding="utf-8")
    print("MARTA_AGE_ATELIER_OK",json.dumps(metadata,ensure_ascii=False))

if __name__=="__main__":main()
