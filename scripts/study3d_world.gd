class_name Study3DWorld
extends Node3D
## Procedural, *physical* 3D greybox with a restrained painterly palette.
## Every major piece is a real MeshInstance3D, not a 2D background.
var obstacles: Array[Rect2] = []
var targets: Dictionary = {}
var drawer: Node3D
var marta_visual: Node3D
var marta_node: StaticBody3D
var marta_encounter_model: PackedScene
var marta_motion: MartaEncounterMotion
var _work_sheet: MeshInstance3D
var _sheet_origin: Vector3
var elapsed: float = 0.0
const INK := Color("#282b2c")
const STONE := Color("#60645d")
const WOOD := Color("#594236")
const WOOD_LIGHT := Color("#80614c")
const RUG := Color("#673b38")
const BRASS := Color("#a48a59")
const CREAM := Color("#d8c9b0")
const LINEN := Color("#aa947c")
const LEATHER := Color("#3f302c")
const OLIVE := Color("#45493d")

func _ready() -> void:
    _build()

func _process(dt: float) -> void:
    if marta_motion != null:
        # The top page slips against the stack during the fingertip motion.
        _work_sheet.position = _sheet_origin + Vector3(-.027, 0, .012) \
                * marta_motion.work_stroke * marta_motion.work_amount
    elif marta_encounter_model == null and is_instance_valid(marta_visual):
        elapsed += dt
        marta_visual.rotation.y = sin(elapsed * 0.8) * 0.016

func _mat(color: Color, rough: float = 1.0) -> StandardMaterial3D:
    return Study3DPaint.make_material(color, 0.03 if rough > 0.6 else 0.55)

func _box(parent: Node3D, name: String, at: Vector3, dimensions: Vector3, color: Color) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    var obj := MeshInstance3D.new()
    obj.name = name
    obj.mesh = mesh
    obj.material_override = _mat(color)
    obj.position = at
    parent.add_child(obj)
    return obj

func _cylinder(parent: Node3D, name: String, at: Vector3, height: float, bottom: float, top: float, color: Color, segments: int = 10) -> MeshInstance3D:
    var mesh := CylinderMesh.new()
    mesh.height = height
    mesh.bottom_radius = bottom
    mesh.top_radius = top
    mesh.radial_segments = segments
    var obj := MeshInstance3D.new()
    obj.name = name
    obj.mesh = mesh
    obj.material_override = _mat(color)
    obj.position = at
    parent.add_child(obj)
    return obj

func _sphere(parent: Node3D, name: String, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
    var mesh := SphereMesh.new()
    mesh.radius = 0.5
    mesh.height = 1.0
    mesh.radial_segments = 12
    mesh.rings = 6
    var obj := MeshInstance3D.new()
    obj.name = name
    obj.mesh = mesh
    obj.material_override = _mat(color)
    obj.position = at
    obj.scale = size
    parent.add_child(obj)
    return obj

func _solid(name: String, at: Vector3, dimensions: Vector3, color: Color, block_nav: bool = true) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.name = name
    body.position = at
    add_child(body)
    _box(body, "Shape", Vector3.ZERO, dimensions, color)
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = dimensions
    collision.shape = shape
    body.add_child(collision)
    if block_nav:
        obstacles.append(Rect2(Vector2(at.x - dimensions.x / 2.0, at.z - dimensions.z / 2.0), Vector2(dimensions.x, dimensions.z)))
    return body

func _prop(id: String, name: String, at: Vector3, dimensions: Vector3, color: Color, approach: Vector3) -> StaticBody3D:
    var body := _solid(name, at, dimensions, color, true)
    body.set_meta("context", id)
    body.set_meta("label", name)
    targets[id] = approach
    return body

func _light(at: Vector3, color: Color, energy: float, range_value: float) -> OmniLight3D:
    var lamp := OmniLight3D.new()
    lamp.position = at
    lamp.light_color = color
    lamp.light_energy = energy
    lamp.omni_range = range_value
    lamp.shadow_enabled = false
    add_child(lamp)
    return lamp

func _build() -> void:
    var encounter := marta_encounter_model != null
    # The floor is one physical mesh; the fine strips are decoration, not grid UI.
    _solid("StoneFloor", Vector3(0,-0.16,0), Vector3(16,0.3,12), Color("#625b50") if encounter else Color("#615c52"), false)
    if not encounter:
        for i in range(16):
            _box(self,"FloorPlank%02d" % i, Vector3(-7.5 + i,0.003,0),Vector3(0.025,0.012,11.7),Color("#514a42"))
    _box(self,"OldCarpet",Vector3(0.1,0.025,0.6),Vector3(7.3,0.04,6.7),RUG)
    _box(self,"CarpetCentre",Vector3(0.1,0.051,0.6),Vector3(6.55,0.01,5.9),Color("#714841"))
    for x in [-3.35,3.55]:
        _box(self,"WornOchreTrim",Vector3(x,0.058,0.6),Vector3(0.065,0.01,6.15),BRASS.darkened(.2))
    for z in [-2.3,3.55]:
        _box(self,"WornOchreTrim",Vector3(0.1,0.058,z),Vector3(6.95,0.01,0.065),BRASS.darkened(.2))
    # Thick *real* walls and a window opening on the back wall.
    _solid("BackWallWest",Vector3(-6.25,2.05,-5.95),Vector3(3.5,4.1,.42),Color("#554943"))
    _solid("BackWallCentre",Vector3(-0.7,2.05,-5.95),Vector3(5.1,4.1,.42),Color("#554943"))
    _solid("BackWallEast",Vector3(5.45,2.05,-5.95),Vector3(5.1,4.1,.42),Color("#554943"))
    _solid("WindowSill",Vector3(-4.35,.97,-5.78),Vector3(1.8,.15,.35),WOOD_LIGHT,false)
    _box(self,"WindowGlass",Vector3(-4.35,2.4,-5.98),Vector3(1.7,2.65,.08),Color("#96a39b"))
    for dx in [-0.88,0,0.88]:
        _box(self,"WindowMullion",Vector3(-4.35+dx,2.45,-5.83),Vector3(.085,2.9,.14),WOOD)
    for dy in [1.3,2.45,3.75]:
        _box(self,"WindowCrossbar",Vector3(-4.35,dy,-5.83),Vector3(1.85,.09,.13),WOOD)
    _solid("LeftWall",Vector3(-7.85,2,0),Vector3(.36,4,12),Color("#5b5048"))
    # Far right wall has a doorway: geometry makes the doorway real.
    _solid("RightWallFar",Vector3(7.86,2,-3.85),Vector3(.34,4,4.2),Color("#5b5048"))
    var foreground := _solid("RightWallNear", Vector3(7.86,2,3.6), Vector3(.34,4,4.8), Color("#5b5048"))
    if encounter:
        foreground.get_node("Shape").hide()
        # The exploration camera looks over this cutaway. The 4 m wall collider stays.
        _box(self, "ForegroundWallCutaway", Vector3(7.86, .48, 3.6), Vector3(.34, .96, 4.8), Color("#5b5048"))
        _box(self, "ForegroundWallCap", Vector3(7.86, .99, 3.6), Vector3(.39, .07, 4.8), WOOD)
    _box(self,"DoorLintel",Vector3(7.7,3.55,-.2),Vector3(.45,.34,3.4),WOOD)
    _box(self,"DoorframeEdge",Vector3(7.7,1.75,-1.9),Vector3(.45,3.5,.18),BRASS.darkened(.45))
    _box(self,"DoorframeEdge",Vector3(7.7,1.75,1.5),Vector3(.45,3.5,.18),BRASS.darkened(.45))
    # Tall bookcase and its many individual volumes.
    _solid("Shelving",Vector3(4.3,1.8,-5.22),Vector3(4.7,3.6,1),WOOD)
    for shelf in range(4):
        _box(self,"Shelf",Vector3(4.3,0.48+shelf*.87,-4.60),Vector3(4.65,.09,.8),WOOD_LIGHT)
        for i in range(17):
            var w := .17 + float((i+shelf)%3)*.035
            var x := 2.16 + i*.25
            var h := .45 + float((i*7+shelf)%5)*.06
            var colors := [Color("#493b38"),Color("#694b3c"),Color("#353b40"),Color("#827058"),Color("#523b39")]
            _box(self,"Book",Vector3(x,.59+shelf*.87+h/2,-4.77),Vector3(w,h,.52),colors[(i+shelf)%5])
    # Edric's desk: actual collision geometry and a real sliding drawer.
    var desk := _prop("desk","Стол Эдрика",Vector3(-1.75,.96,-.95),Vector3(3.55,.20,1.85),WOOD_LIGHT,Vector3(-1.5,0,1.0))
    for x in [-1.55,1.55]:
        for z in [-.65,.65]:
            _box(desk,"DeskLeg",Vector3(x,-.53,z),Vector3(.19,1.07,.21),WOOD)
    _box(desk,"DeskLip",Vector3(0,-.17,0.81),Vector3(3.6,.26,.13),WOOD)
    drawer = Node3D.new()
    drawer.name = "ActualSlidingDrawer"
    drawer.position = Vector3(-.25,-.25,.99)
    desk.add_child(drawer)
    _box(drawer,"DrawerCase",Vector3(0,-.05,0),Vector3(.95,.23,.66),Color("#714c39"))
    _box(drawer,"DrawerFront",Vector3(0,-.04,.32),Vector3(1.1,.29,.085),WOOD)
    _sphere(drawer,"DrawerKnob",Vector3(0,-.03,.39),Vector3(.09,.09,.09),BRASS)
    # Separate clickable 3D drawer, even when the desk itself is inspected.
    var drawer_hit := StaticBody3D.new()
    drawer_hit.name = "Drawer"
    drawer_hit.position = Vector3(-2.0,.70,.09)
    drawer_hit.set_meta("context","drawer")
    drawer_hit.set_meta("label","Выдвижной ящик")
    add_child(drawer_hit)
    var drawer_shape := CollisionShape3D.new()
    var dshape := BoxShape3D.new()
    dshape.size = Vector3(.92,.35,.62)
    drawer_shape.shape = dshape
    drawer_hit.add_child(drawer_shape)
    targets["drawer"] = Vector3(-2.1,0,1.0)
    # Ink, archive seals, papers, an austere habit of organization, interrupted.
    for i in range(6 if encounter else 8):
        var sx := -3.1 + float((i*17)%13)*.20
        var sz := -1.24 + float((i*11)%7)*.12 if encounter else -.96 + float((i*11)%7)*.20
        var pigment := Color("#bca689") if encounter else CREAM
        var paper := _box(self,"DisplacedPaper",Vector3(sx,1.153,sz),Vector3(.38,.009,.52),pigment)
        paper.rotation.y = float(i%5)*.16
    _box(self,"OpenArchiveBook",Vector3(-1.0,1.173 if encounter else 1.185,-1.18),Vector3(.48,.055,.62),LINEN)
    _box(self,"InkBottle",Vector3(-2.9,1.254 if encounter else 1.28,-1.58),Vector3(.24,.22,.22),INK)
    _cylinder(self,"WaxStamp",Vector3(-.6,1.275 if encounter else 1.29,-.55),.26,.13,.13,BRASS)
    # Torn paper, shifted chair, stripped shelves: an invasive search, not decor.
    var chair := _solid("MovedChair",Vector3(-1.5,.56,1.9),Vector3(.78,1.12,.7),LEATHER)
    _box(chair,"ChairBack",Vector3(0,.50,-.27),Vector3(.79,.92,.16),WOOD)
    for i in range(8 if encounter else 17):
        var fx := -5.9 + float((i*13)%49)*.25
        var fz := -.1 + float((i*7)%29)*.18
        if Vector2(fx,fz).distance_to(Vector2(2.2,-.8)) > .85:
            var sheet := _box(self,"RansackedPage",Vector3(fx,.09,fz),Vector3(.32,.015,.46),CREAM.darkened(float(i%4)*.035))
            sheet.rotation.y = .3 + i*.19
    # Window shafts; visible paper tones but no fake 2D background.
    # Lighting must come from actual 3D lights, not a bright rectangular floor decal.
    var archive := _prop("ledger","Вскрытая картотека",Vector3(4.0,.52,-3.65),Vector3(1.6,.95,.75),WOOD_LIGHT,Vector3(3.6,0,-2.2))
    _box(archive,"BrokenLock",Vector3(.5,.25,.46),Vector3(.12,.15,.10),BRASS)
    _build_marta()
    _light(Vector3(-4.4,3.45,-3.9), Color("#b7c8d9") if encounter else Color("#f7d5a2"),
            .75 if encounter else 1.2, 9.0).name = "WindowBounce"
    _light(Vector3(-.7,2.85,-1.0),Color("#ffcc8c"),.38,4.3).name = "DeskFill"
    if encounter:
        _light(Vector3(.62, 2.05, 1.10), Color("#ffe0bc"), 1.18, 4.4).name = "MartaKey"
        _light(Vector3(-.78, 2.48, -2.36), Color("#a8c5dd"), .78, 4.4).name = "MartaCoolRim"
    var sun := DirectionalLight3D.new()
    sun.name = "WindowDirection"
    sun.rotation_degrees=Vector3(-62,-32,0)
    sun.light_color=Color("#b8c5cf") if encounter else Color("#dfc6a6")
    sun.light_energy=.46 if encounter else .8
    sun.shadow_enabled=true
    add_child(sun)
    var world_env := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode=Environment.BG_COLOR
    env.background_color=Color("#171b1d")
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color("#81908f")
    env.ambient_light_energy=.41 if encounter else .31
    world_env.environment=env
    add_child(world_env)
    # One practical click target for the physical entrance.
    var door := _prop("door","Дверной проём",Vector3(7.6,1.35,-.2),Vector3(.12,2.7,2.6),Color("#594236"),Vector3(6.45,0,-.2))
    door.visible=false
    # Decorative arch is visible; invisible collider is intentional.
    _box(self,"DoorArch",Vector3(7.55,3.15,-.2),Vector3(.44,.22,2.9),WOOD_LIGHT)
    var art := Study3DArt.new()
    art.name = "ArtDressing"
    add_child(art)
    art.build()
    _install_authored_models(desk, art)

func _build_marta() -> void:
    _place_marta(Vector3(.51, 0, -.76), Vector3(.89, 0, .85))

func _place_marta(at: Vector3, approach: Vector3, soles_height: float = .058,
        document_offset: Vector3 = Vector3.ZERO) -> void:
    var encounter := marta_encounter_model != null
    marta_node = StaticBody3D.new()
    marta_node.name = "Marta"
    marta_node.position = at if encounter else Vector3(1.65, 0, -.65)
    marta_node.set_meta("context", "marta")
    marta_node.set_meta("label", "Марта")
    add_child(marta_node)
    var cs := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = .36 if encounter else .4
    capsule.height = 1.74 if encounter else 1.83
    cs.shape = capsule
    cs.position.y = capsule.height * .5
    marta_node.add_child(cs)
    var center := Vector2(marta_node.position.x, marta_node.position.z)
    obstacles.append(Rect2(center - Vector2(.45, .5), Vector2(.9, 1.0)))
    targets["marta"] = approach if encounter else Vector3(1.6, 0, .65)
    marta_visual = Node3D.new()
    marta_visual.name = "Marta3D"
    marta_node.add_child(marta_visual)
    if not encounter:
        _make_legacy_marta()
        return

    # The imported metre scale is preserved. Put the soles on the dressed rug.
    marta_visual.position.y = soles_height
    marta_visual.rotation_degrees.y = -15.0
    var model := marta_encounter_model.instantiate() as Node3D
    model.name = "MartaB6"
    marta_visual.add_child(model)
    var skeleton := model.find_children("*", "Skeleton3D", true, false)
    var players := model.find_children("*", "AnimationPlayer", true, false)
    var meshes := model.find_children("*", "MeshInstance3D", true, false)
    var station_offset := at - Vector3(.51, .058 - soles_height, -.76) + document_offset
    var bundle := _box(self, "MartaDocumentBundle", Vector3(-.046, 1.145, -.50) + station_offset,
            Vector3(.229, .030, .31), Color("#a79170"))
    bundle.rotation.y = -.05
    _sheet_origin = Vector3(-.033, 1.162, -.479) + station_offset
    _work_sheet = _box(self, "MartaWorkingSheet", _sheet_origin, Vector3(.21, .005, .275), Color("#c6b08d"))
    _work_sheet.rotation.y = -.06
    if not skeleton.is_empty() and not meshes.is_empty():
        marta_motion = MartaEncounterMotion.new()
        marta_motion.name = "MartaMotion"
        skeleton[0].add_child(marta_motion)
        var animation: AnimationPlayer = players[0] as AnimationPlayer if not players.is_empty() else null
        marta_motion.bind_model(animation, meshes[0] as MeshInstance3D)

func _make_legacy_marta() -> void:
    _cylinder(marta_visual,"PatchworkSkirt",Vector3(0,.68,0),1.23,.62,.32,Color("#373036"),12)
    _box(marta_visual,"Apron",Vector3(0,.78,.31),Vector3(.54,1.08,.09),LINEN)
    _box(marta_visual,"Collar",Vector3(0,1.48,.22),Vector3(.57,.18,.14),CREAM)
    _box(marta_visual,"BurgundyScarf",Vector3(0,1.44,.32),Vector3(.36,.20,.14),RUG)
    _sphere(marta_visual,"Face",Vector3(0,1.77,0),Vector3(.46,.53,.39),Color("#bd967b"))
    _sphere(marta_visual,"GreyHair",Vector3(0,1.94,-.12),Vector3(.50,.28,.49),Color("#85847d"))
    _sphere(marta_visual,"HairBun",Vector3(0,1.88,-.32),Vector3(.37,.36,.31),Color("#85847d"))
    for x in [-.37,.37]:
        var arm := _box(marta_visual,"Sleeve",Vector3(x,1.17,.03),Vector3(.23,.68,.25),Color("#373337"))
        arm.rotation.z = -.17 if x < 0 else .17
        _sphere(marta_visual,"Hand",Vector3(x,0.85,.14),Vector3(.20,.22,.20),Color("#bd967b"))
    _cylinder(marta_visual,"KeyRing",Vector3(.42,.63,.32),.05,.16,.16,BRASS)
    for k in range(3):
        _box(marta_visual,"Key",Vector3(.32+k*.11,.47,.37),Vector3(.055,.30,.055),BRASS)

func drawer_open_amount(value: float) -> void:
    if is_instance_valid(drawer):
        drawer.position.z = .99 + .53*clampf(value,0.0,1.0)

func walkable(at: Vector2, pad: float = .35) -> bool:
    if abs(at.x) > 7.35 or abs(at.y) > 5.45:
        return false
    for r in obstacles:
        if Rect2(r.position-Vector2.ONE*pad,r.size+Vector2.ONE*pad*2.0).has_point(at):
            return false
    return true

func _install_authored_models(desk: StaticBody3D, art: Study3DArt) -> void:
    # Imported indexed glTF meshes replace the original blockout visuals.
    # Collision bodies and the HouseState interaction target IDs stay unchanged.
    var study_resource: PackedScene = load("res://assets/models/edric_desk_v01.gltf") as PackedScene
    if study_resource != null:
        var desk_sculpt: Node3D = study_resource.instantiate() as Node3D
        if desk_sculpt != null:
            desk_sculpt.name = "SculptedEdricDesk"
            desk_sculpt.position = Vector3(-1.75, 0, -.95)
            add_child(desk_sculpt)
            _calibrate_model_pigments(desk_sculpt, .33)
            if marta_encounter_model != null:
                _dress_encounter_desk(desk_sculpt)
            for piece in desk.get_children():
                if piece is VisualInstance3D:
                    piece.visible = false
            var old_joinery: Node3D = art.get_node_or_null("EdricDeskJoinery") as Node3D
            if old_joinery != null:
                old_joinery.visible = false

    var drawer_resource: PackedScene = load("res://assets/models/edric_drawer_v01.gltf") as PackedScene
    if drawer_resource != null and is_instance_valid(drawer):
        var carved_drawer: Node3D = drawer_resource.instantiate() as Node3D
        if carved_drawer != null:
            for old_piece in drawer.get_children():
                if old_piece is VisualInstance3D:
                    old_piece.visible = false
            carved_drawer.name = "CarvedDrawerVisual"
            drawer.add_child(carved_drawer)
            _calibrate_model_pigments(carved_drawer, .28)

    if marta_encounter_model != null:
        return
    var marta_resource: PackedScene = load("res://assets/models/marta_v01.gltf") as PackedScene
    if marta_resource != null and is_instance_valid(marta_visual):
        var marta_sculpt: Node3D = marta_resource.instantiate() as Node3D
        if marta_sculpt != null:
            for primitive in marta_visual.get_children():
                if primitive is VisualInstance3D:
                    primitive.visible = false
            marta_sculpt.name = "MartaSculpt"
            marta_visual.add_child(marta_sculpt)
            _calibrate_model_pigments(marta_sculpt, .29)

func _dress_encounter_desk(desk: Node3D) -> void:
    var oak := Study3DPaint.make_material(Color("#69513f"))
    var calfskin := Study3DPaint.make_material(Color("#4f3a36"))
    for piece: MeshInstance3D in desk.find_children("*", "MeshInstance3D", true, false):
        var label := str(piece.name)
        if label.contains("desktop") or label.contains("carved leg"):
            piece.material_override = oak
        elif label.contains("calfskin blotter"):
            piece.material_override = calfskin

func _calibrate_model_pigments(sculpt: Node3D, base_darken: float) -> void:
    # Imported glTF swatches look brighter than the same pigments in the
    # technical room under our directional lighting. Keep material identities,
    # but bring them into the restrained painting palette (no shiny porcelain).
    for node in sculpt.find_children("*", "MeshInstance3D", true, false):
        var mesh_part: MeshInstance3D = node as MeshInstance3D
        if mesh_part == null:
            continue
        var imported_material: BaseMaterial3D = mesh_part.get_active_material(0) as BaseMaterial3D
        if imported_material == null:
            continue
        var paint_material: BaseMaterial3D = imported_material.duplicate() as BaseMaterial3D
        var name_lower: String = str(mesh_part.name).to_lower()
        var shade: float = base_darken
        if name_lower.contains("hair") or name_lower.contains("grey") or name_lower.contains("silver"):
            shade = .43
        elif name_lower.contains("brass") or name_lower.contains("gilt") or name_lower.contains("gold"):
            shade = .47
        elif name_lower.contains("face") or name_lower.contains("hand") or name_lower.contains("cheek") or name_lower.contains("nose"):
            shade = .18
        paint_material.albedo_color = paint_material.albedo_color.darkened(shade)
        paint_material.roughness = 1.0
        mesh_part.material_override = paint_material
