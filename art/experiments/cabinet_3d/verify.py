"""Проверка сохранённого кабинета. Запуск указан в README.txt."""
import bpy

scenes = bpy.data.scenes
assert set(scenes.keys()) == {"01 Story", "02 Play"}
for name, camera_type in (("01 Story", "PERSP"), ("02 Play", "ORTHO")):
    scene = scenes[name]
    assert scene.camera and scene.camera.data.type == camera_type, name
    assert scene.render.engine == "CYCLES"
    assert (scene.render.resolution_x, scene.render.resolution_y) == (1600, 900)
    for prefix in ("03 | Branches", "04 | Archive", "06 | Correspondence",
                   "12 | Oak panelling", "13 | Armillary", "15 | Seal"):
        assert any(c.name.startswith(prefix) and len(c.objects)
                   for c in scene.collection.children), (name, prefix)
    meshes = [o for o in scene.objects if o.type == "MESH"]
    assert all(o.data.polygons and o.data.materials for o in meshes)
    assert any(o.type == "LIGHT" and o.data.type == "SUN" for o in scene.objects)
    print(name, len(meshes), "meshes")
assert not bpy.data.libraries
assert not any(i.source == "FILE" and i.filepath and not i.packed_file
               for i in bpy.data.images)

from pathlib import Path
import hashlib
expected = {"Cabinet": "tidy", "Searched": "searched"}[Path(bpy.data.filepath).stem]
for scene in scenes:
    assert scene["condition"] == expected
    searched = any(c.name.startswith("17 | Searched archive") and len(c.objects)
                   for c in scene.collection.children)
    assert searched == (expected == "searched")
    boards = [o for o in scene.objects if "floor_row" in o]
    assert {o["floor_row"] for o in boards} == set(range(19))
    assert all(o.data.materials[0].name.startswith("Oak board") for o in boards)
    floor = sorted((tuple(o.location), tuple(o.dimensions)) for o in boards)
    lights = sorted((tuple(o.location), tuple(o.rotation_euler), o.data.energy)
                    for o in scene.objects if o.type == "LIGHT")
    c = scene.camera
    fingerprint = (floor, lights, tuple(c.location), tuple(c.rotation_euler),
                   c.data.lens, c.data.ortho_scale)
    print("Layout", scene.name, hashlib.sha256(repr(fingerprint).encode()).hexdigest())
print("Cabinet OK", expected)
