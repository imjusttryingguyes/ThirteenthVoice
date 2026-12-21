"""Постановка Марты в отдельной копии кабинета. Запуск описан в Marta.md."""
import sys
from pathlib import Path
from math import radians
import bpy
from mathutils import Vector

base = Path(__file__).resolve().parent
sys.path.insert(0, str(base.parents[2] / "tools" / "blender"))
sys.path.insert(0, str(base.parent))
from marta_b6_rig import place

source, dest = [Path(arg).resolve() for arg in sys.argv[sys.argv.index("--")+1:][:2]]
assert dest not in (source, Path(bpy.data.filepath).resolve())
with bpy.data.libraries.load(str(source), link=False) as (library, loaded):
    loaded.collections = ["01 Marta B6 | character and controls"]
cast, = loaded.collections
rig, = [o for o in cast.objects if o.type == "ARMATURE"]
body, = [o for o in cast.objects if o.type == "MESH"]
assert body.parent == rig
rig.animation_data_clear()
keys = body.data.shape_keys
keys.animation_data_clear()
rig.location = (.39, 1.16, 0)
rig.rotation_euler.z = radians(-12)
pose = dict(yaw=6, pitch=5, roll=-4, shift=-1.8, breath=.5,
            raiseL=-18, raiseR=-20, forwardL=8, forwardR=2,
            elbowL=68, elbowR=63, wristL=8, wristR=6, curlL=19, curlR=17)
place(rig, keys.key_blocks, pose)
# Свести предплечья к краям сложенной бумаги в координатах рига.
from mathutils import Matrix
def direct(bone, target):
    bpy.context.view_layer.update()
    turn = (bone.tail-bone.head).rotation_difference(Vector(target)-bone.head)
    matrix = bone.matrix.copy()
    matrix = turn.to_matrix().to_4x4() @ matrix
    matrix.translation = bone.head
    bone.matrix = matrix
    bpy.context.view_layer.update()

bpy.context.scene.collection.children.link(cast)
bpy.context.view_layer.update()
for side,sign in [('L',1),('R',-1)]:
    elbow=rig.pose.bones['forearm.'+side]
    direct(elbow,(sign*.105,-.282,1.10+.028*sign))
    hand=rig.pose.bones['hand.'+side]
    direct(hand,hand.head+Vector((-sign*.072,-.033,.024)))
    finger=rig.pose.bones['fingers.'+side]
    direct(finger,finger.head+Vector((-sign*.075,.009,.016)))
    print(side,'wrist',tuple(hand.head),'knuckles',tuple(hand.tail),'fingers',tuple(finger.tail))
bpy.context.scene.collection.children.unlink(cast)
# Несколько сложенных листов без сюжетного текста.
from math import sin
for i in range(3):
    mesh = bpy.data.meshes.new('Folded papers')
    verts = []
    for j in range(10):
        z = 1.0343+.032*j
        for k in range(9):
            x=(k-4)*.01914
            verts.append((x+.00139+.006*i+.13*(z-1.14),-.23613+.38*(z-1.14)+.0568*x+.004*i+.004*sin(k*.78),z+.008*i+.09*x))
    faces=[(j*9+k,j*9+k+1,j*9+k+10,j*9+k+9) for j in range(9) for k in range(8)]
    mesh.from_pydata(verts,[],faces)
    mesh.materials.append(bpy.data.materials[['Flax','Flax','Vellum'][i]])
    obj=bpy.data.objects.new('Papers',mesh)
    obj.parent=rig
    cast.objects.link(obj)
    obj.modifiers.new("Thickness",'SOLIDIFY').thickness=.001

cast.name = "18 | Marta"
for scene in bpy.data.scenes:
    scene.collection.children.link(cast)
    scene.render.filepath = "//Marta" + scene.name.split()[1] + ".png"
    scene.render.use_file_extension = True
    scene.cycles.samples = 40
    scene['Marta'] = 'B5 / B6 | static encounter'
    scene.view_layers[0].update()

def aim(obj, location, target):
    obj.location = location
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()

light = bpy.data.lights.new('Window bounce','AREA')
light.energy = 40
light.color = (1,.85,.69)
light.shape = 'DISK'
light.size = 1.6
lamp = bpy.data.objects.new('Window bounce',light)
aim(lamp,(-.68,-.8,2.52),(.38,1.1,1.42))
cast.objects.link(lamp)
story = bpy.data.scenes['01 Story']
bpy.context.window.scene = story
bpy.ops.scene.new(type='LINK_COPY')
portrait = bpy.context.scene
portrait.name = '03 Portrait'
camera = story.camera.copy()
camera.data = camera.data.copy()
camera.name = 'Portrait'
portrait.collection.objects.link(camera)
portrait.camera = camera
camera.data.lens = 53
aim(camera,(.72,-1.11,1.56),(.35,1.12,1.31))
portrait.render.filepath = '//MartaPortrait.png'
bpy.context.window.scene = story
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == "VIEW_3D":
            area.spaces.active.overlay.show_overlays=False
            area.spaces.active.region_3d.view_perspective='CAMERA'
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(dest), compress=True)
