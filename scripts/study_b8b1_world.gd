class_name StudyB8B1World
extends StudyB8World

const COMPACT_ENTRY := Vector3(3.24, 0, 2.19)
const TABLE_AT := Vector2(-.90, -.61)
const TABLE_SIZE := Vector3(2.20, .80, 1.18)
const WORK_STATION := Vector3(.57, 0, -.55)
const SLIDE := .32

var desk_model: PackedScene
var desk_visual: Node3D
var _closed_drawer_z: float


func _init() -> void:
    floor_plan = Rect2(-3.80, -3.25, 7.60, 6.50)
    ceiling_height = 3.70
    north_window = Vector2(-2.10, floor_plan.position.y)
    east_door = Vector2(floor_plan.end.x, 1.68)
    threshold = Rect2(east_door.x - .45, east_door.y - DOOR_SIZE.x * .5, .97, DOOR_SIZE.x)
    rug_plan = Rect2(-2.96, -1.38, 4.80, 3.96)
    archive_center = Vector2(1.42, -2.87)
    archive_dimensions = Vector3(2.96, 2.75, .64)
    archive_approach = Vector3(1.65, 0, -1.75)
    chair_footprint = Rect2(-2.26, .49, .82, .88)
    bench_footprint = Rect2(-3.16, -3.14, 1.13, .44)


func _build_desk() -> void:
    var table := StaticBody3D.new()
    table.name = "EdricMeshyDesk"
    table.position = _on_floor(TABLE_AT, 0)
    table.set_meta("context", "desk")
    add_child(table)
    _collision_box(table, "Tabletop", Vector3(0, .769, 0), Vector3(2.20, .064, 1.18))
    for x in [-.76, .76]:
        _collision_box(table, "Pedestal", Vector3(x, .365, 0), Vector3(.66, .73, 1.11))
    _collision_box(table, "RearPanel", Vector3(0, .39, -.37), Vector3(.91, .67, .25))

    desk_visual = desk_model.instantiate() as Node3D
    desk_visual.name = "EdricDeskGLB"
    table.add_child(desk_visual)
    drawer = desk_visual.find_child("CentralDrawer", true, false) as MeshInstance3D
    assert(drawer != null, "The imported desk requires its original moving drawer submesh.")
    _closed_drawer_z = drawer.position.z
    var drawer_body := StaticBody3D.new()
    drawer_body.name = "DrawerCollision"
    drawer_body.set_meta("context", "drawer")
    drawer.add_child(drawer_body)
    _collision_box(drawer_body, "OriginalFacia", Vector3(0, 0, .016), Vector3(.724, .164, .106))
    _collision_box(drawer_body, "TravelingTray", Vector3(0, -.020, -.233), Vector3(.69, .099, .424))

    var footprint := Vector2(TABLE_SIZE.x, TABLE_SIZE.z)
    obstacles.append(Rect2(TABLE_AT - footprint * .5, footprint))
    obstacles.append(Rect2(TABLE_AT + Vector2(-.368, .515), Vector2(.736, .390)))
    targets["desk"] = Vector3(-1.03, 0, .91)
    targets["drawer"] = Vector3(-.86, 0, .87)
    _dress_desktop(TABLE_AT, TABLE_SIZE.y)


func _collision_box(body: StaticBody3D, label: String, at: Vector3, dimensions: Vector3) -> void:
    var collision := CollisionShape3D.new()
    collision.name = label
    collision.position = at
    var shape := BoxShape3D.new()
    shape.size = dimensions
    collision.shape = shape
    body.add_child(collision)


func drawer_open_amount(value: float) -> void:
    drawer.position.z = _closed_drawer_z + SLIDE * clampf(value, 0.0, 1.0)


func _build_marta() -> void:
    _place_marta(WORK_STATION, Vector3(1.00, 0, .98), .020, Vector3(.044, TABLE_SIZE.y - DESK_SIZE.y, -.12))
    marta_motion.work_arm_pose = Vector3(3.0, 1.0, 11.0)
    marta_motion.work_arm_stroke = Vector3(.65, .45, -3.1)


func _build_lights() -> void:
    super._build_lights()
    window_key.position = Vector3(north_window.x - .10, 3.44, north_window.y - .63)
    window_key.look_at(Vector3(-.69, .43, 1.18))
    window_key.spot_range = 8.2
    window_fill.position = Vector3(north_window.x, 2.13, north_window.y + .37)
    desk_lamp.position = _on_floor(TABLE_AT, TABLE_SIZE.y) + Vector3(.69, .35, -.14)
    desk_lamp.omni_range = 3.1
    face_bounce.position = Vector3(1.12, 1.99, 1.24)


func set_lamp_variant(warm: bool) -> void:
    window_key.light_energy = .86 if warm else 2.40
    window_fill.light_energy = .42 if warm else 1.05
    desk_lamp.light_energy = 1.32 if warm else .71
    face_bounce.light_energy = .42 if warm else .53
    ambient.ambient_light_energy = .41 if warm else .50
