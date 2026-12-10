extends Node2D
## B10-1: a genuinely explorable 2D floorplan (not static clickable backgrounds).
## Art is deliberately cheap blockout; narrative is the existing HouseState.
signal arrived_at(target: String)
signal room_changed(room: String)

const CELL_W := 56.0
const CELL_H := 49.0
const WIDTH := 12
const HEIGHT := 8
const STEP_SPEED := 5.2
const INK := Color("342d30")
const PAPER := Color("cdbb9b")
const WOOD := Color("6a4c42")
const COLD := Color("71888c")
const HALL := Color("897d72")
const STUDY := Color("74655b")
const GOLD := Color("e8cb9e")
const OFFSETS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

const HOTSPOTS := {
    "desk": {"pos": Vector2i(10, 5), "name": "Стол Эдрика"},
    "drawer": {"pos": Vector2i(11, 5), "name": "Ящик"},
    "ledger": {"pos": Vector2i(9, 3), "name": "Реестр"},
    "window": {"pos": Vector2i(10, 1), "name": "Окно в сад"},
    "door": {"pos": Vector2i(2, 5), "name": "Входная дверь"}
}

var player_cell := Vector2i(3, 6)
var player_visual := Vector2(3.0, 6.0)
var route: Array[Vector2i] = []
var pending_target := ""
var active_hover := ""
var last_room := "hall"
var controls_enabled := true
var held_step_cooldown := 0.0
var walk_anim := 0.0
var npc_data: Dictionary = {
    "marta": {"pos": Vector2i(9, 7), "color": Color("adae9e"), "name": "Марта"},
    "nor": {"pos": Vector2i(3, 3), "color": Color("98839b"), "name": "Посетитель"},
    "ruta": {"pos": Vector2i(2, 7), "color": Color("a87564"), "name": "Посетительница"}
}
var nor_visible := true
var nor_left := false
var ruta_visible := true
var label_overrides: Dictionary = {}

func _ready() -> void:
    last_room = room_for(player_cell)

func cell_center(c: Vector2i) -> Vector2:
    return Vector2((float(c.x) - 0.5) * CELL_W, (float(c.y) - 0.5) * CELL_H)

func cell_from_point(point: Vector2) -> Vector2i:
    return Vector2i(floori(point.x / CELL_W) + 1, floori(point.y / CELL_H) + 1)

func room_for(c: Vector2i) -> String:
    return "hall" if c.x <= 6 else "study"

func cell_valid(c: Vector2i) -> bool:
    if c.x < 1 or c.x > WIDTH or c.y < 1 or c.y > HEIGHT:
        return false
    # A wall separates the entrance hall and study. One real doorway.
    if c.x == 6 and c.y != 4:
        return false
    # Wardrobe / bookcases and the writing desk really block walking.
    if c in [Vector2i(8, 2), Vector2i(9, 2), Vector2i(11, 2),
             Vector2i(10, 5), Vector2i(11, 5)]:
        return false
    return true

func find_path(start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
    if not cell_valid(goal) or not cell_valid(start):
        return []
    var open: Array[Vector2i] = [start]
    var previous: Dictionary = {start: start}
    var front := 0
    while front < open.size():
        var current: Vector2i = open[front]
        front += 1
        if current == goal:
            break
        for offset in OFFSETS:
            var next: Vector2i = current + offset
            if cell_valid(next) and not previous.has(next):
                previous[next] = current
                open.append(next)
    if not previous.has(goal):
        return []
    var path: Array[Vector2i] = []
    var cell := goal
    while cell != start:
        path.push_front(cell)
        cell = previous[cell]
    return path

func _approach_cell(target: Vector2i) -> Vector2i:
    var best := Vector2i.ZERO
    var length := 100000
    for offset in OFFSETS:
        var candidate: Vector2i = target + offset
        if not cell_valid(candidate):
            continue
        var possible := find_path(player_cell, candidate)
        if possible.is_empty() and candidate != player_cell:
            continue
        if possible.size() < length:
            best = candidate
            length = possible.size()
    return best

func go_to_cell(target: Vector2i, arrive: String = "") -> void:
    if not cell_valid(target):
        return
    var possible := find_path(player_cell, target)
    if possible.is_empty() and target != player_cell:
        return
    route = possible
    pending_target = arrive
    if route.is_empty() and pending_target != "":
        var callback := pending_target
        pending_target = ""
        arrived_at.emit(callback)

func goto_hotspot(id: String) -> void:
    var target := Vector2i.ZERO
    if HOTSPOTS.has(id):
        target = HOTSPOTS[id]["pos"]
    elif npc_data.has(id):
        if (id == "nor" and (not nor_visible or nor_left)) or (id == "ruta" and not ruta_visible):
            return
        target = npc_data[id]["pos"]
    else:
        return
    var access := _approach_cell(target)
    if access != Vector2i.ZERO:
        go_to_cell(access, id)

func target_at(global_point: Vector2) -> String:
    var point := to_local(global_point)
    var best_distance := 26.0
    var best_id := ""
    for id in HOTSPOTS:
        var position: Vector2 = cell_center(HOTSPOTS[id]["pos"])
        var distance := point.distance_to(position)
        if distance < best_distance:
            best_distance = distance
            best_id = id
    for id in npc_data:
        if (id == "nor" and (not nor_visible or nor_left)) or (id == "ruta" and not ruta_visible):
            continue
        var position: Vector2 = cell_center(npc_data[id]["pos"]) + Vector2(0, -12)
        var distance := point.distance_to(position)
        if distance < best_distance:
            best_distance = distance
            best_id = id
    return best_id

func click_at(global_point: Vector2) -> void:
    if not controls_enabled:
        return
    var id := target_at(global_point)
    if id != "":
        goto_hotspot(id)
    else:
        go_to_cell(cell_from_point(to_local(global_point)))

func _process(delta: float) -> void:
    if not controls_enabled:
        return
    held_step_cooldown -= delta
    if route.is_empty() and held_step_cooldown <= 0.0:
        var motion := Vector2i.ZERO
        if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
            motion = Vector2i(-1, 0)
        elif Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
            motion = Vector2i(1, 0)
        elif Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
            motion = Vector2i(0, -1)
        elif Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
            motion = Vector2i(0, 1)
        if motion != Vector2i.ZERO:
            var next: Vector2i = player_cell + motion
            if cell_valid(next):
                route = [next]
                pending_target = ""
            held_step_cooldown = 0.13
    if not route.is_empty():
        var next_cell: Vector2i = route[0]
        player_visual = player_visual.move_toward(Vector2(next_cell), STEP_SPEED * delta)
        if player_visual.distance_to(Vector2(next_cell)) < 0.015:
            player_visual = Vector2(next_cell)
            player_cell = next_cell
            route.pop_front()
            var new_room := room_for(player_cell)
            if new_room != last_room:
                last_room = new_room
                room_changed.emit(new_room)
            if route.is_empty() and pending_target != "":
                var id := pending_target
                pending_target = ""
                arrived_at.emit(id)
    walk_anim += delta
    queue_redraw()

func _draw() -> void:
    # Two actual connected rooms; this is a temporary Godot-native draw pass.
    draw_rect(Rect2(-10, -10, 694, 412), Color("24282d"))
    for x in range(1, WIDTH + 1):
        for y in range(1, HEIGHT + 1):
            var cell := Vector2i(x, y)
            if x == 6 and y != 4:
                continue
            var top_left := cell_center(cell) - Vector2(CELL_W, CELL_H) / 2.0
            var tint: Color = HALL if x <= 6 else STUDY
            if (x + y) % 2 == 0:
                tint = tint.lightened(0.06)
            draw_rect(Rect2(top_left, Vector2(CELL_W - 1, CELL_H - 1)), tint)
            # Deliberate, low-density ink and wood-grain details.
            if x >= 7 and y % 2 == 0:
                draw_line(top_left + Vector2(10, 22), top_left + Vector2(CELL_W - 7, 22), INK.darkened(0.05), 1.0)
    # Wall volume; centre door remains walkable and visually open.
    draw_rect(Rect2(5.0 * CELL_W, 0, CELL_W, 3.0 * CELL_H), Color("4d4645"))
    draw_rect(Rect2(5.0 * CELL_W, 4.0 * CELL_H, CELL_W, 4.0 * CELL_H), Color("4d4645"))
    draw_line(Vector2(5.0 * CELL_W, 3.0 * CELL_H), Vector2(5.0 * CELL_W, 4.0 * CELL_H), GOLD, 3.0)
    draw_line(Vector2(6.0 * CELL_W, 3.0 * CELL_H), Vector2(6.0 * CELL_W, 4.0 * CELL_H), GOLD, 3.0)
    draw_rect(Rect2(0, -12, WIDTH * CELL_W, 15), Color("494247"))
    draw_rect(Rect2(0, HEIGHT * CELL_H - 5, WIDTH * CELL_W, 11), Color("433e43"))
    draw_rect(Rect2(-8, 0, 10, HEIGHT * CELL_H), Color("494247"))
    draw_rect(Rect2(WIDTH * CELL_W - 2, 0, 10, HEIGHT * CELL_H), Color("494247"))
    # The study's faded rug.
    var rug := Rect2(cell_center(Vector2i(9, 6)) - Vector2(94, 60), Vector2(175, 124))
    draw_rect(rug, Color("764c49", 0.64))
    draw_rect(rug.grow(-6), Color("aa8574", 0.9), false, 2.0)
    for i in range(4):
        draw_line(rug.position + Vector2(15 + 42 * i, 14), rug.position + Vector2(30 + 42 * i, 106), Color("c09b81", 0.24), 2.0)
    # Archive shelving (walls and collisions share grid).
    for cell in [Vector2i(8, 2), Vector2i(9, 2), Vector2i(11, 2)]:
        var pos := cell_center(cell)
        draw_rect(Rect2(pos - Vector2(25, 30), Vector2(50, 48)), WOOD.darkened(0.2))
        for k in range(6):
            var spine := Color("a98466") if k % 2 == 0 else Color("65736d")
            draw_rect(Rect2(pos + Vector2(-22 + k * 7, -23), Vector2(5, 28)), spine)
        draw_rect(Rect2(pos - Vector2(25, 30), Vector2(50, 48)), GOLD.darkened(0.3), false, 2.0)
    # The actual desk is an obstacle; the ledger and drawer have own hotspots.
    var desk_p := cell_center(Vector2i(10, 5))
    draw_rect(Rect2(desk_p - Vector2(24, 25), Vector2(105, 65)), Color("4c352f"))
    draw_rect(Rect2(desk_p - Vector2(29, 30), Vector2(115, 45)), WOOD)
    draw_rect(Rect2(desk_p - Vector2(25, 26), Vector2(107, 38)), Color("936f58"), false, 2.0)
    draw_rect(Rect2(desk_p + Vector2(32, -4), Vector2(28, 19)), Color("4d3833"))
    draw_circle(desk_p + Vector2(45, 6), 3, GOLD)
    var paper := cell_center(Vector2i(9, 3))
    draw_rect(Rect2(paper - Vector2(18, 13), Vector2(37, 27)), PAPER)
    draw_line(paper + Vector2(-10, -4), paper + Vector2(13, -4), Color("78665b"), 1.0)
    draw_line(paper + Vector2(-10, 3), paper + Vector2(8, 3), Color("78665b"), 1.0)
    var window_p := cell_center(Vector2i(10, 1))
    draw_rect(Rect2(window_p - Vector2(34, 22), Vector2(68, 24)), COLD)
    draw_line(window_p + Vector2(0, -22), window_p + Vector2(0, 2), GOLD, 2.0)
    draw_rect(Rect2(window_p - Vector2(34, 22), Vector2(68, 24)), GOLD, false, 2.0)
    var door_p := cell_center(Vector2i(2, 5))
    draw_rect(Rect2(door_p - Vector2(24, 24), Vector2(48, 48)), WOOD)
    draw_circle(door_p + Vector2(15, 0), 3, GOLD)
    # A few displaced papers after the search: authored context, not decoration for its own sake.
    for point in [Vector2i(8, 5), Vector2i(12, 6), Vector2i(8, 8)]:
        var p := cell_center(point)
        draw_rect(Rect2(p - Vector2(13, 7), Vector2(23, 15)), Color("d2c4a9", 0.8))
    # A hover outline and visible destination help the early gameplay test.
    if active_hover != "":
        var target := Vector2i.ZERO
        if HOTSPOTS.has(active_hover):
            target = HOTSPOTS[active_hover]["pos"]
        elif npc_data.has(active_hover):
            target = npc_data[active_hover]["pos"]
        if target != Vector2i.ZERO:
            draw_arc(cell_center(target) + Vector2(0, 9), 23.0, 0.0, TAU, 28, GOLD, 2.0)
    # Simple expressive paper-doll figures, ordered by floor Y.
    var actors: Array[Dictionary] = []
    for id in npc_data:
        if (id == "nor" and (not nor_visible or nor_left)) or (id == "ruta" and not ruta_visible):
            continue
        actors.append({"id": id, "pos": cell_center(npc_data[id]["pos"]), "color": npc_data[id]["color"]})
    actors.append({"id": "player", "pos": Vector2((player_visual.x - 0.5) * CELL_W, (player_visual.y - 0.5) * CELL_H), "color": Color("bd9d73")})
    actors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["pos"].y < b["pos"].y)
    for actor in actors:
        var p: Vector2 = actor["pos"]
        draw_set_transform(Vector2.ZERO)
        draw_circle(p + Vector2(0, 14), 15.0, Color(0.15, 0.10, 0.11, 0.35))
        draw_colored_polygon(PackedVector2Array([p + Vector2(-13, 13), p + Vector2(-8, -18), p + Vector2(8, -18), p + Vector2(13, 13)]), actor["color"])
        draw_rect(Rect2(p + Vector2(-8, -16), Vector2(16, 13)), actor["color"].darkened(0.25))
        draw_circle(p + Vector2(0, -25), 9.0, Color("c4a08b"))
        draw_arc(p + Vector2(0, -28), 10.0, PI, TAU, 12, INK, 4.0)
        if actor["id"] == "player":
            draw_arc(p + Vector2(0, 7), 20.0, 0, TAU, 30, GOLD, 2.0)
        else:
            var actor_name: String = str(label_overrides.get(actor["id"], npc_data[actor["id"]]["name"]))
            draw_string(ThemeDB.fallback_font, p + Vector2(-30, -44), actor_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("f5e9d4"))
    for id in HOTSPOTS:
        var h: Dictionary = HOTSPOTS[id]
        if Vector2(h["pos"]).distance_to(player_visual) < 2.0:
            var p := cell_center(h["pos"])
            draw_string(ThemeDB.fallback_font, p + Vector2(-30, 34), str(h["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GOLD)
