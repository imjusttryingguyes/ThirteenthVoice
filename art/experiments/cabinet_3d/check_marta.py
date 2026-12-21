"""Проверить камеры, постановку, карты и несвязанный с внешними файлами риг."""
from pathlib import Path
import sys
import bpy
from mathutils import Vector

scenes=bpy.data.scenes
assert set(scenes.keys()) == {'01 Story','02 Play','03 Portrait'}
assert len({s.camera for s in scenes}) == 3
for s in scenes:
    assert s['condition']=='searched'
    rig, = [o for o in s.objects if o.type=='ARMATURE']
    assert len(rig.pose.bones) == 16
    body, = [o for o in s.objects if o.parent == rig and o.type=='MESH' and o.data.shape_keys]
    assert len(body.data.materials)==3
    assert body.data.shape_keys and body.data.uv_layers.active
    for m in body.data.materials:
        maps = [n.image for n in m.node_tree.nodes if n.type=='TEX_IMAGE']
        assert maps and all(i and i.packed_file and i.size[0]>0 for i in maps)
    assert not bpy.data.libraries
    print('OK',s.name,body.name,len(body.data.polygons),tuple(rig.location))
    bpy.context.window.scene=s
    deps=bpy.context.evaluated_depsgraph_get()
    obj=body.evaluated_get(deps)
    z=[(obj.matrix_world@Vector(p)).z for p in obj.bound_box]
    print('Extents', min(z), max(z))
    assert abs(min(z))<.008 and 1.60<max(z)<1.74
from mathutils.bvhtree import BVHTree
def surface(o):
    m=o.evaluated_get(deps)
    return BVHTree.FromPolygons([m.matrix_world@v.co for v in m.data.vertices],[p.vertices[:] for p in m.data.polygons])
tree=surface(body)
for o in rig.children:
    if o.name.startswith('Papers'):
        hits=tree.overlap(surface(o))
        print('CONTACT',o.name,len(hits),sorted(set(j//8 for i,j in hits))[:10])
        assert not hits, "Paper intersects Marta"
if '--preview' in sys.argv or '--render' in sys.argv:
    for s in [scenes[n] for n in ('03 Portrait','01 Story','02 Play')]:
        if '--preview' in sys.argv:
            s.render.resolution_percentage=50
            s.cycles.samples=6
            s.render.filepath='/tmp/'+Path(s.render.filepath).name
        bpy.ops.render.render(scene=s.name,write_still=True)
