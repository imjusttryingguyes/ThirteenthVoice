"""Godot review meshes from staged Marta.blend, Blender 4.3."""
import bpy as b, bmesh
from pathlib import Path
from mathutils import Matrix,Vector
root=Path(__file__).resolve().parent/'game'
s=b.data.scenes['02 Play']
b.context.window.scene=s
dg=b.context.evaluated_depsgraph_get()
groups={}
scale=.85
anchor=Vector((.39,1.16,0))
def simple(src,marta=False):
    key=(src.name.split('.')[0] if not src.name.startswith('Oak board') else src.name[:12],marta)
    if key in groups:return groups[key]
    m=b.data.materials.new('Ink_'+key[0]);m.use_nodes=True
    shader=m.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value=src.diffuse_color
    shader.inputs['Roughness'].default_value=.92
    if key[0] in ['Mist','Flame']:
        shader.inputs['Emission Color'].default_value=src.diffuse_color
        shader.inputs['Emission Strength'].default_value=1.4
    if marta:
        old=src.node_tree.nodes.get('Principled BSDF').inputs['Base Color']
        if old.links:
            img=old.links[0].from_node.image.copy()
            if img.size[1]>512:img.scale(1024,1024)
            tex=m.node_tree.nodes.new('ShaderNodeTexImage');tex.image=img
            m.node_tree.links.new(tex.outputs[0],shader.inputs['Base Color'])
    groups[key]=m
    return m
def export(items,name):
    b.ops.object.select_all(action='DESELECT')
    for o in items:o.select_set(True)
    b.context.view_layer.objects.active=items[0]
    b.ops.export_scene.gltf(filepath=str(root/(name+'.glb')),use_selection=True,use_active_scene=True,export_skins=False,export_format='GLB',export_cameras=False,export_animations=False,export_yup=True,export_texcoords=True)
def spawn(mesh,name):
    o=b.data.objects.new(name,mesh);s.collection.objects.link(o);return o
room=bmesh.new()
props=bmesh.new()
materials=[]
for obj in list(s.objects):
    if obj.type!='MESH' or not obj.visible_camera or obj.hide_render:continue
    cast=obj.users_collection[0].name.startswith('18 |')
    ev=obj.evaluated_get(dg)
    mesh=b.data.meshes.new_from_object(ev)
    if cast and obj.data.shape_keys:
        mesh.transform(Matrix.Translation(-anchor)@ev.matrix_world)
        for i,mat in enumerate(mesh.materials):mesh.materials[i]=simple(mat,True)
        model=spawn(mesh,'Housekeeper')
        continue
    mesh.transform((Matrix.Translation(-anchor) if cast else Matrix.Scale(scale,4))@ev.matrix_world)
    m=simple(mesh.materials[0])
    if m not in materials:materials.append(m)
    index=materials.index(m)
    for p in mesh.polygons:p.material_index=index
    (props if cast else room).from_mesh(mesh)
    b.data.meshes.remove(mesh)
def finish(bm,name):
    mesh=b.data.meshes.new(name)
    for m in materials:mesh.materials.append(m)
    bm.to_mesh(mesh);bm.free()
    return spawn(mesh,name)
shell=finish(room,'Study')
sheets=finish(props,'Letters')
b.context.view_layer.objects.active=model
mod=model.modifiers.new('Game','DECIMATE');mod.ratio=.19
b.ops.object.modifier_apply(modifier=mod.name)
export([model,sheets],'housekeeper')
export([shell],'study')
