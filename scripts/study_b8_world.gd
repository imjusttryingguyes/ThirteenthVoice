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
var floor_plan := ROOM
var ceiling_height := ROOM_HEIGHT
var north_window := WINDOW
var east_door := DOOR
var threshold := THRESHOLD
var rug_plan := RUG_PLAN
var archive_center := ARCHIVE
var archive_dimensions := ARCHIVE_SIZE
var archive_approach := Vector3(1.78, 0, -1.97)
var chair_footprint := CHAIR
var bench_footprint := BENCH


func _build() -> void:
    _build_shell()
    _build_desk()
    _build_archive()
    _build_seating()
    _build_marta()
    _build_lights()

func _build_marta() -> void:
    _place_marta(MARTA, Vector3(.93, 0, 1.04), .020)


func _on_floor(point: Vector2, height: float) -> Vector3:
    return Vector3(point.x, height, point.y)


func _build_shell() -> void:
    _solid("OakFloorCollider", Vector3(0, -.11, 0), Vector3(floor_plan.size.x + .30, .22, floor_plan.size.y + .30), DEEP_OAK, false)
    var board_width := floor_plan.size.x / 15.0
    var tints := [WOOD_BOARD, Color("#725d4b"), Color("#635446"), Color("#69594d"), Color("#68574a")]
    for index in range(15):
        var x := floor_plan.position.x + (index + .5) * board_width
        var board := _box(self, "OakBoard", Vector3(x, .001, 0),
                Vector3(board_width - .009, .008, floor_plan.size.y), tints[index % tints.size()])
        board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var underlay := _box(self, "RugEdge", _on_floor(rug_plan.get_center(), .008),
            Vector3(rug_plan.size.x, .006, rug_plan.size.y), Color("#58443e"))
    underlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var rug := _box(self, "WornBurgundyRug", _on_floor(rug_plan.get_center(), .014),
            Vector3(rug_plan.size.x - .20, .008, rug_plan.size.y - .20), Color("#764841"))
    rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    var window_left := north_window.x - WINDOW_SIZE.x * .5
    var window_right := north_window.x + WINDOW_SIZE.x * .5
    var window_top := WINDOW_SILL + WINDOW_SIZE.y
    var north := floor_plan.position.y - .16
    var west := floor_plan.position.x
    var east := floor_plan.end.x
    var half_height := ceiling_height * .5
    _solid("NorthWallWestPier", Vector3((west + window_left) * .5, half_height, north),
            Vector3(window_left - west, ceiling_height, .32), PAINTED_PLASTER, false)
    _solid("NorthWallEastPier", Vector3((east + window_right) * .5, half_height, north),
            Vector3(east - window_right, ceiling_height, .32), PAINTED_PLASTER, false)
    _solid("WindowBreast", _on_floor(Vector2(north_window.x, north), WINDOW_SILL * .5),
            Vector3(WINDOW_SIZE.x, WINDOW_SILL, .32), OAK_PANEL, false)
    _solid("WindowLintel", _on_floor(Vector2(north_window.x, north), (window_top + ceiling_height) * .5),
            Vector3(WINDOW_SIZE.x, ceiling_height - window_top, .32), PAINTED_PLASTER, false)
    _solid("WestWall", Vector3(west - .16, half_height, 0),
            Vector3(.32, ceiling_height, floor_plan.size.y + .32), PAINTED_PLASTER, false)
    _box(self, "WestWainscot", Vector3(west + .02, .73, 0), Vector3(.065, 1.46, floor_plan.size.y), OAK_PANEL)
    _box(self, "WestChairRail", Vector3(west + .07, 1.49, 0), Vector3(.14, .09, floor_plan.size.y), EDGE_OAK)
    for index in range(5):
        var z := floor_plan.position.y + .60 + index * floor_plan.size.y / 5.0
        _box(self, "WestPanelStile", Vector3(west + .07, .72, z), Vector3(.09, 1.33, .115), EDGE_OAK)
    _box(self, "NorthWainscot", Vector3((window_right + east) * .5, .74, north_window.y + .03),
            Vector3(east - window_right - .01, 1.48, .07), OAK_PANEL)
    _box(self, "NorthCornice", Vector3(0, ceiling_height - .21, north_window.y + .05), Vector3(floor_plan.size.x, .14, .18), EDGE_OAK)
    _box(self, "WestCornice", Vector3(west + .07, ceiling_height - .21, 0), Vector3(.18, .14, floor_plan.size.y), EDGE_OAK)
    _build_window()
    _build_door()


func _build_window() -> void:
    var midpoint := WINDOW_SILL + WINDOW_SIZE.y * .5
    var glass := _box(self, "ColdWindowGlass", Vector3(north_window.x, midpoint, north_window.y - .10),
            Vector3(WINDOW_SIZE.x, WINDOW_SIZE.y, .04), Color("#94a8b1"))
    glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var pane := glass.material_override as StandardMaterial3D
    pane.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _box(self, "DeepWindowSeat", _on_floor(north_window, WINDOW_SILL), Vector3(2.49, .12, .60), EDGE_OAK)
    for x in [north_window.x - 1.10, north_window.x, north_window.x + 1.10]:
        _box(self, "WindowMullion", Vector3(x, midpoint, north_window.y + .03), Vector3(.069, 2.50, .16), DEEP_OAK)
    for y in [1.74, 2.58, 3.42]:
        _box(self, "WindowTransom", Vector3(north_window.x, y, north_window.y + .03), Vector3(2.23, .066, .15), DEEP_OAK)
    _cylinder(self, "CurtainRod", Vector3(north_window.x, 3.62, north_window.y + .22), 3.02, .027, .027, BRASS).rotation_degrees.z = 90.0
    for side: float in [-1.0, 1.0]:
        var edge := north_window.x + side * 1.17
        for fold in range(3):
            var pigment := Color("#475047").lightened(.022 * float(fold))
            _box(self, "CurtainFold", Vector3(edge + side * .12 * fold, 2.14, north_window.y + .21 + .025 * fold),
                    Vector3(.154, 2.91, .15), pigment)


func _build_door() -> void:
    # Full collision at the foreground walls. Low visible cuts preserve the view.
    var half_height := ceiling_height * .5
    var east := east_door.x
    var north_jamb := east_door.y - DOOR_SIZE.x * .5
    var south_jamb := east_door.y + DOOR_SIZE.x * .5
    _cut_wall("SouthWall", Vector3(0, half_height, floor_plan.end.y + .16),
            Vector3(floor_plan.size.x + .32, ceiling_height, .32))
    _cut_wall("EastWallNorth", Vector3(east + .16, half_height, (floor_plan.position.y + north_jamb) * .5),
            Vector3(.32, ceiling_height, north_jamb - floor_plan.position.y))
    _cut_wall("EastWallSouth", Vector3(east + .16, half_height, (floor_plan.end.y + south_jamb) * .5),
            Vector3(.32, ceiling_height, floor_plan.end.y - south_jamb))
    for z in [north_jamb, south_jamb]:
        _box(self, "DoorJamb", Vector3(east + .09, 1.28, z), Vector3(.29, 2.56, .12), EDGE_OAK)
    _box(self, "DoorHead", Vector3(east + .09, DOOR_SIZE.y + .085, east_door.y), Vector3(.29, .17, 1.55), EDGE_OAK)
    _solid("StoneThreshold", Vector3(east + .28, -.085, east_door.y), Vector3(.56, .17, DOOR_SIZE.x), Color("#77776b"), false)
    var door := _solid("HeavyDoorLeaf", Vector3(east + .36, 1.25, east_door.y + .66),
            Vector3(.72, 2.50, .12), OAK_PANEL, false)
    door.set_meta("context", "door")
    targets["door"] = Vector3(east - .35, 0, east_door.y)
    _box(door, "DoorInset", Vector3(0, .20, -.066), Vector3(.58, 1.72, .035), DEEP_OAK)
    _sphere(door, "DoorKnob", Vector3(.21, -.13, -.105), Vector3(.07, .075, .07), BRASS)
    var stop := _solid("ThresholdEnd", Vector3(east + .58, 1.0, east_door.y), Vector3(.12, 2.0, DOOR_SIZE.x), INK, false)
    stop.get_node("Shape").hide()


func _cut_wall(label: String, at: Vector3, size: Vector3) -> void:
    var wall := _solid(label, at, size, PAINTED_PLASTER, false)
    wall.get_node("Shape").hide()
    _box(wall, "CameraCutaway", Vector3(0, .31 - at.y, 0), Vector3(size.x, .62, size.z), OAK_PANEL)
    _box(wall, "CutawayCap", Vector3(0, .64 - at.y, 0), Vector3(size.x + .04, .05, size.z + .04), EDGE_OAK)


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

    _dress_desktop(DESK, DESK_SIZE.y)


func _dress_desktop(at: Vector2, table_top: float) -> void:
    var top := _on_floor(at, table_top)
    _box(self, "DocumentFolio", top + Vector3(-.62, .020, -.23), Vector3(.47, .04, .33), Color("#8d7a60")).rotation.y = -.12
    _box(self, "SeparatedLeaf", top + Vector3(.06, .010, .07), Vector3(.28, .008, .33), CREAM).rotation.y = .22
    _box(self, "OpenedDocket", top + Vector3(.06, .023, -.22), Vector3(.48, .024, .29), LINEN).rotation.y = -.12
    _cylinder(self, "Inkpot", top + Vector3(-.91, .056, -.36), .112, .069, .08, INK, 8)
    _cylinder(self, "LampFoot", top + Vector3(.70, .035, -.19), .07, .087, .115, BRASS, 12)
    _cylinder(self, "LampStem", top + Vector3(.70, .202, -.19), .291, .029, .037, BRASS, 8)
    var shade := _cylinder(self, "LampShade", top + Vector3(.70, .393, -.19), .11, .095, .174, Color("#927951"), 12)
    shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_archive() -> void:
    var casework := _prop("ledger", "MainArchive", _on_floor(archive_center, archive_dimensions.y * .5),
            archive_dimensions, DEEP_OAK, archive_approach)
    casework.get_node("Shape").hide()
    var decoration := Node3D.new()
    decoration.position = _on_floor(archive_center, 0)
    decoration.scale = archive_dimensions / ARCHIVE_SIZE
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
    var chair := _solid("DisplacedChair", _on_floor(chair_footprint.get_center(), .58),
            Vector3(chair_footprint.size.x, 1.16, chair_footprint.size.y), OAK_PANEL)
    chair.get_node("Shape").hide()
    _box(chair, "ChairSeat", Vector3(0, -.074, 0), Vector3(.77, .15, .72), OXIDE)
    _box(chair, "ChairBack", Vector3(0, .265, .378), Vector3(.72, .65, .093), DEEP_OAK)
    for x in [-.29, .29]:
        for z in [-.28, .28]:
            _box(chair, "ChairLeg", Vector3(x, -.36, z), Vector3(.085, .44, .091), DEEP_OAK)
    var bench := _solid("WindowBench", _on_floor(bench_footprint.get_center(), .23),
            Vector3(bench_footprint.size.x, .46, bench_footprint.size.y), OAK_PANEL)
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
    var approach := Rect2(threshold.position + Vector2(-clearance, clearance),
            threshold.size - Vector2(0, 2.0 * clearance))
    if not floor_plan.grow(-clearance).has_point(at) and not approach.has_point(at):
        return false
    for obstacle in obstacles:
        if obstacle.grow(clearance).has_point(at):
            return false
    return true
