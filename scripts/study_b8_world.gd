class_name StudyB8World
extends Study3DWorld
## Replaceable scale, circulation and lighting proxies for the B8-A review.

const ROOM := Rect2(-4.4, -3.6, 8.8, 7.2)
const ROOM_HEIGHT := 4.20
const WINDOW := Vector2(-2.40, -3.60)
const WINDOW_SIZE := Vector2(2.20, 2.50)
const WINDOW_SILL := .92
const DOOR := Vector2(4.40, 1.80)
const DOOR_SIZE := Vector2(1.40, 2.55)
const THRESHOLD := Rect2(3.95, 1.10, .97, 1.40)
const ENTRY := Vector3(3.50, 0, 2.20)
const DESK := Vector2(-1.00, -.72)
const DESK_SIZE := Vector3(2.36, 1.092, 1.26)
const ARCHIVE := Vector2(1.75, -3.20)
const ARCHIVE_SIZE := Vector3(3.26, 2.94, .66)
const MARTA := Vector3(.56, 0, -.59)
const CHAIR := Rect2(-2.96, .66, .82, .88)
const BENCH := Rect2(-3.43, -3.49, 1.13, .44)
const RUG_PLAN := Rect2(-3.28, -1.59, 5.19, 4.28)
const DRAWER_REST := .47
const DRAWER_TRAVEL := .33
const PAINTED_PLASTER := Color("#74786f")
const OAK_PANEL := Color("#514539")
const DEEP_OAK := Color("#3d342c")
const EDGE_OAK := Color("#6a5643")
const OXIDE := Color("#634d43")
const WOOD_BOARD := Color("#6b594a")

var window_key: SpotLight3D
var desk_lamp: OmniLight3D
var window_fill: OmniLight3D
var face_bounce: OmniLight3D
var ambient: Environment


func _build() -> void:
    _build_shell()
    _build_desk()
    _build_archive()
    _build_seating()
    _place_marta(MARTA, Vector3(.93, 0, 1.04), .020)
    _build_lights()


func _on_floor(point: Vector2, height: float) -> Vector3:
    return Vector3(point.x, height, point.y)


func _build_shell() -> void:
    _solid("OakFloorCollider", Vector3(0, -.11, 0), Vector3(ROOM.size.x + .30, .22, ROOM.size.y + .30), DEEP_OAK, false)
    var board_width := ROOM.size.x / 15.0
    var tints := [WOOD_BOARD, Color("#725d4b"), Color("#635446"), Color("#69594d"), Color("#68574a")]
    for index in range(15):
        var x := ROOM.position.x + (index + .5) * board_width
        var board := _box(self, "OakBoard", Vector3(x, .001, 0),
                Vector3(board_width - .009, .008, ROOM.size.y), tints[index % tints.size()])
        board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var underlay := _box(self, "RugEdge", _on_floor(RUG_PLAN.get_center(), .008),
            Vector3(RUG_PLAN.size.x, .006, RUG_PLAN.size.y), Color("#58443e"))
    underlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var rug := _box(self, "WornBurgundyRug", _on_floor(RUG_PLAN.get_center(), .014),
            Vector3(RUG_PLAN.size.x - .20, .008, RUG_PLAN.size.y - .20), Color("#764841"))
    rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    var window_left := WINDOW.x - WINDOW_SIZE.x * .5
    var window_right := WINDOW.x + WINDOW_SIZE.x * .5
    var window_top := WINDOW_SILL + WINDOW_SIZE.y
    var north := ROOM.position.y - .16
    _solid("NorthWallWestPier", Vector3((ROOM.position.x + window_left) * .5, ROOM_HEIGHT * .5, north),
            Vector3(window_left - ROOM.position.x, ROOM_HEIGHT, .32), PAINTED_PLASTER, false)
    _solid("NorthWallEastPier", Vector3((ROOM.end.x + window_right) * .5, ROOM_HEIGHT * .5, north),
            Vector3(ROOM.end.x - window_right, ROOM_HEIGHT, .32), PAINTED_PLASTER, false)
    _solid("WindowBreast", _on_floor(Vector2(WINDOW.x, north), WINDOW_SILL * .5),
            Vector3(WINDOW_SIZE.x, WINDOW_SILL, .32), OAK_PANEL, false)
    _solid("WindowLintel", _on_floor(Vector2(WINDOW.x, north), (window_top + ROOM_HEIGHT) * .5),
            Vector3(WINDOW_SIZE.x, ROOM_HEIGHT - window_top, .32), PAINTED_PLASTER, false)
    _solid("WestWall", Vector3(ROOM.position.x - .16, ROOM_HEIGHT * .5, 0),
            Vector3(.32, ROOM_HEIGHT, ROOM.size.y + .32), PAINTED_PLASTER, false)
    _box(self, "WestWainscot", Vector3(-4.38, .73, 0), Vector3(.065, 1.46, ROOM.size.y), OAK_PANEL)
    _box(self, "WestChairRail", Vector3(-4.33, 1.49, 0), Vector3(.14, .09, ROOM.size.y), EDGE_OAK)
    for z in [-3.0, -1.56, -.12, 1.32, 2.76]:
        _box(self, "WestPanelStile", Vector3(-4.33, .72, z), Vector3(.09, 1.33, .115), EDGE_OAK)
    _box(self, "NorthWainscot", Vector3(1.55, .74, -3.57), Vector3(5.69, 1.48, .07), OAK_PANEL)
    _box(self, "NorthCornice", Vector3(0, 3.99, -3.55), Vector3(8.8, .14, .18), EDGE_OAK)
    _box(self, "WestCornice", Vector3(-4.33, 3.99, 0), Vector3(.18, .14, 7.20), EDGE_OAK)
    _build_window()
    _build_door()


func _build_window() -> void:
    var midpoint := WINDOW_SILL + WINDOW_SIZE.y * .5
    var glass := _box(self, "ColdWindowGlass", Vector3(WINDOW.x, midpoint, -3.70),
            Vector3(WINDOW_SIZE.x, WINDOW_SIZE.y, .04), Color("#94a8b1"))
    glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var pane := glass.material_override as StandardMaterial3D
    pane.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _box(self, "DeepWindowSeat", _on_floor(WINDOW, WINDOW_SILL), Vector3(2.49, .12, .60), EDGE_OAK)
    for x in [WINDOW.x - 1.10, WINDOW.x, WINDOW.x + 1.10]:
        _box(self, "WindowMullion", Vector3(x, midpoint, -3.57), Vector3(.069, 2.50, .16), DEEP_OAK)
    for y in [1.74, 2.58, 3.42]:
        _box(self, "WindowTransom", Vector3(WINDOW.x, y, -3.57), Vector3(2.23, .066, .15), DEEP_OAK)
    _cylinder(self, "CurtainRod", Vector3(WINDOW.x, 3.62, -3.38), 3.02, .027, .027, BRASS).rotation_degrees.z = 90.0
    for side: float in [-1.0, 1.0]:
        var edge := WINDOW.x + side * 1.17
        for fold in range(3):
            var pigment := Color("#475047").lightened(.022 * float(fold))
            _box(self, "CurtainFold", Vector3(edge + side * .12 * fold, 2.14, -3.39 + .025 * fold),
                    Vector3(.154, 2.91, .15), pigment)


func _build_door() -> void:
    # Full collision at the foreground walls. Low visible cuts preserve the view.
    _cut_wall("SouthWall", Vector3(0, 2.10, 3.76), Vector3(9.12, 4.20, .32))
    _cut_wall("EastWallNorth", Vector3(4.56, 2.10, -1.25), Vector3(.32, 4.20, 4.70))
    _cut_wall("EastWallSouth", Vector3(4.56, 2.10, 3.05), Vector3(.32, 4.20, 1.10))
    for z in [DOOR.y - DOOR_SIZE.x * .5, DOOR.y + DOOR_SIZE.x * .5]:
        _box(self, "DoorJamb", Vector3(4.49, 1.28, z), Vector3(.29, 2.56, .12), EDGE_OAK)
    _box(self, "DoorHead", Vector3(4.49, DOOR_SIZE.y + .085, DOOR.y), Vector3(.29, .17, 1.55), EDGE_OAK)
    _solid("StoneThreshold", Vector3(4.68, -.085, DOOR.y), Vector3(.56, .17, DOOR_SIZE.x), Color("#77776b"), false)
    var door := _solid("HeavyDoorLeaf", Vector3(4.76, 1.25, 2.46),
            Vector3(.72, 2.50, .12), OAK_PANEL, false)
    door.set_meta("context", "door")
    targets["door"] = Vector3(4.05, 0, DOOR.y)
    _box(door, "DoorInset", Vector3(0, .20, -.066), Vector3(.58, 1.72, .035), DEEP_OAK)
    _sphere(door, "DoorKnob", Vector3(.21, -.13, -.105), Vector3(.07, .075, .07), BRASS)
    var stop := _solid("ThresholdEnd", Vector3(4.98, 1.0, DOOR.y), Vector3(.12, 2.0, 1.4), INK, false)
    stop.get_node("Shape").hide()


func _cut_wall(label: String, at: Vector3, size: Vector3) -> void:
    var wall := _solid(label, at, size, PAINTED_PLASTER, false)
    wall.get_node("Shape").hide()
    _box(wall, "CameraCutaway", Vector3(0, -1.79, 0), Vector3(size.x, .62, size.z), OAK_PANEL)
    _box(wall, "CutawayCap", Vector3(0, -1.46, 0), Vector3(size.x + .04, .05, size.z + .04), EDGE_OAK)


func _build_desk() -> void:
    var desk := _prop("desk", "EdricWritingDesk", _on_floor(DESK, DESK_SIZE.y * .5),
            DESK_SIZE, OAK_PANEL, Vector3(-1.00, 0, .95))
    desk.get_node("Shape").hide()
    _box(desk, "DeskSlab", Vector3(0, .49, 0), Vector3(2.36, .112, 1.26), EDGE_OAK)
    _box(desk, "DeskApron", Vector3(0, .351, 0), Vector3(2.22, .17, 1.12), OAK_PANEL)
    for x in [-.91, .91]:
        _box(desk, "DeskPedestal", Vector3(x, -.125, 0), Vector3(.39, .83, 1.08), DEEP_OAK)
        _box(desk, "DeskFoot", Vector3(x, -.480, 0), Vector3(.43, .13, 1.13), EDGE_OAK)
    _box(desk, "WritingLeather", Vector3(0, .55, -.03), Vector3(1.38, .008, .85), OXIDE)
    var active_drawer := StaticBody3D.new()
    active_drawer.name = "ActualSlidingDrawer"
    active_drawer.position = Vector3(.03, .28, DRAWER_REST)
    active_drawer.set_meta("context", "drawer")
    desk.add_child(active_drawer)
    drawer = active_drawer
    _box(drawer, "DrawerTray", Vector3(0, -.026, 0), Vector3(.76, .085, .34), EDGE_OAK)
    _box(drawer, "DrawerFace", Vector3(0, 0, .177), Vector3(.81, .18, .044), DEEP_OAK)
    _sphere(drawer, "DrawerPull", Vector3(0, 0, .212), Vector3(.12, .064, .071), BRASS)
    var drawer_shape := CollisionShape3D.new()
    var drawer_box := BoxShape3D.new()
    drawer_box.size = Vector3(.81, .18, .175)
    drawer_shape.shape = drawer_box
    drawer_shape.position.z = .15
    drawer.add_child(drawer_shape)
    targets["drawer"] = Vector3(-.68, 0, .87)
    obstacles.append(Rect2(DESK.x - .40, DESK.y + .58, .88, DRAWER_TRAVEL + .10))

    var table_top := DESK_SIZE.y
    _box(self, "DocumentFolio", Vector3(-1.62, table_top + .020, -.95), Vector3(.47, .04, .33), Color("#8d7a60")).rotation.y = -.12
    _box(self, "SeparatedLeaf", Vector3(-.94, table_top + .010, -.65), Vector3(.28, .008, .33), CREAM).rotation.y = .22
    _box(self, "OpenedDocket", Vector3(-.94, table_top + .023, -.94), Vector3(.48, .024, .29), LINEN).rotation.y = -.12
    _cylinder(self, "Inkpot", Vector3(-1.91, table_top + .056, -1.08), .112, .069, .08, INK, 8)
    _cylinder(self, "LampFoot", Vector3(-.30, table_top + .035, -.91), .07, .087, .115, BRASS, 12)
    _cylinder(self, "LampStem", Vector3(-.30, table_top + .202, -.91), .291, .029, .037, BRASS, 8)
    var shade := _cylinder(self, "LampShade", Vector3(-.30, table_top + .393, -.91), .11, .095, .174, Color("#927951"), 12)
    shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_archive() -> void:
    var casework := _prop("ledger", "MainArchive", _on_floor(ARCHIVE, ARCHIVE_SIZE.y * .5),
            ARCHIVE_SIZE, DEEP_OAK, Vector3(1.78, 0, -1.97))
    casework.get_node("Shape").hide()
    var decoration := Node3D.new()
    decoration.position = _on_floor(ARCHIVE, 0)
    add_child(decoration)
    _box(decoration, "ArchiveBack", Vector3(0, 1.47, -.28), Vector3(3.22, 2.94, .08), OAK_PANEL)
    _box(decoration, "ArchiveDoors", Vector3(0, .41, 0), Vector3(3.22, .82, .63), DEEP_OAK)
    for x in [-1.58, -.54, .54, 1.58]:
        _box(decoration, "ArchiveStile", Vector3(x, 1.83, 0), Vector3(.10, 2.24, .66), EDGE_OAK)
    for y in [.83, 1.50, 2.18, 2.91]:
        _box(decoration, "ArchiveShelf", Vector3(0, y, 0), Vector3(3.26, .09, .66), EDGE_OAK)
    for bay: int in [-1, 0, 1]:
        for shelf in range(3):
            if bay == 1 and shelf == 1:
                continue  # One deliberately emptied bay.
            for volume in range(5):
                var width := .125 + .015 * ((volume + shelf) % 3)
                var height := .27 + .048 * ((volume + bay + 6) % 5)
                var x := float(bay) * 1.06 - .34 + volume * .156
                var y := .877 + shelf * .675 + height * .5
                var pigment: Color = [OXIDE, Color("#49564e"), Color("#45444b"), Color("#7b6957")][(volume + shelf) % 4]
                _box(decoration, "BookOrFolder", Vector3(x, y, .021), Vector3(width, height, .39), pigment)
    _box(decoration, "DisplacedFileBox", Vector3(1.07, 1.617, .171), Vector3(.39, .14, .39), LINEN).rotation.y = -.24
    _box(decoration, "ArchiveBadge", Vector3(-.74, .50, .326), Vector3(.14, .07, .025), BRASS)
    _box(decoration, "ArchiveBadge", Vector3(.74, .50, .326), Vector3(.14, .07, .025), BRASS)


func _build_seating() -> void:
    var chair := _solid("DisplacedChair", _on_floor(CHAIR.get_center(), .58),
            Vector3(CHAIR.size.x, 1.16, CHAIR.size.y), OAK_PANEL)
    chair.get_node("Shape").hide()
    _box(chair, "ChairSeat", Vector3(0, -.074, 0), Vector3(.77, .15, .72), OXIDE)
    _box(chair, "ChairBack", Vector3(0, .265, .378), Vector3(.72, .65, .093), DEEP_OAK)
    for x in [-.29, .29]:
        for z in [-.28, .28]:
            _box(chair, "ChairLeg", Vector3(x, -.36, z), Vector3(.085, .44, .091), DEEP_OAK)
    var bench := _solid("WindowBench", _on_floor(BENCH.get_center(), .23),
            Vector3(BENCH.size.x, .46, BENCH.size.y), OAK_PANEL)
    _box(bench, "BenchSeat", Vector3(0, .24, 0), Vector3(1.17, .08, .48), EDGE_OAK)


func _build_lights() -> void:
    ambient = Environment.new()
    ambient.background_mode = Environment.BG_COLOR
    ambient.background_color = Color("#20272b")
    ambient.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    ambient.ambient_light_color = Color("#a7b1b8")
    var world := WorldEnvironment.new()
    world.environment = ambient
    add_child(world)

    window_key = SpotLight3D.new()
    window_key.name = "WindowDaylight"
    window_key.position = Vector3(-2.50, 3.54, -4.22)
    window_key.light_color = Color("#bed5ec")
    window_key.spot_range = 10.0
    window_key.spot_angle = 40.0
    window_key.spot_angle_attenuation = .8
    window_key.shadow_enabled = true
    window_key.shadow_blur = 2.0
    add_child(window_key)
    window_key.look_at(Vector3(-.60, .55, 1.25))
    window_fill = _light(Vector3(-2.32, 2.25, -3.27), Color("#b5c8db"), .6, 5.8)
    window_fill.name = "WindowBounce"
    desk_lamp = _light(Vector3(-.18, 1.52, -.66), Color("#ffc68b"), 1.2, 3.6)
    desk_lamp.name = "DeskLamp"
    face_bounce = _light(Vector3(1.24, 1.89, 1.12), Color("#e7dccc"), .42, 4.0)
    face_bounce.name = "FaceBounce"
    set_lamp_variant(false)


func set_lamp_variant(warm: bool) -> void:
    window_key.light_energy = .78 if warm else 2.50
    window_fill.light_energy = .37 if warm else 1.02
    desk_lamp.light_energy = 2.10 if warm else 1.08
    face_bounce.light_energy = .47 if warm else .54
    ambient.ambient_light_energy = .36 if warm else .50


func drawer_open_amount(value: float) -> void:
    drawer.position.z = DRAWER_REST + DRAWER_TRAVEL * clampf(value, 0.0, 1.0)


func walkable(at: Vector2, pad: float = .35) -> bool:
    var clearance := maxf(.34, pad)
    var approach := Rect2(THRESHOLD.position + Vector2(-clearance, clearance),
            THRESHOLD.size - Vector2(0, 2.0 * clearance))
    if not ROOM.grow(-clearance).has_point(at) and not approach.has_point(at):
        return false
    for obstacle in obstacles:
        if obstacle.grow(clearance).has_point(at):
            return false
    return true
