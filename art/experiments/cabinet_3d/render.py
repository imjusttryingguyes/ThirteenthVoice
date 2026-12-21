"""Рендер обоих ракурсов открытого макета рядом с файлом Blender."""
import bpy

for name in ("02 Play", "01 Story"):
    scene = bpy.data.scenes[name]
    assert scene["condition"] in ("tidy", "searched")
    scene.cycles.samples = 40
    bpy.ops.render.render(scene=name, write_still=True)
