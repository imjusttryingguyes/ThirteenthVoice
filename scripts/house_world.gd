extends Node2D
## Нарисованная кодом изометрическая мини-локация и контроллер ходьбы.
## Логические координаты (x, y), вид — косоугольная проекция, пути — BFS по клеткам.
signal arrived_at(target: String)
signal room_changed(room: String)

const TW = 34.0
const TH = 18.0
const MIN_X = 1
const MAX_X = 13
const MIN_Y = 1
const MAX_Y = 10
const BG = Color("0c151c")
var player_cell := Vector2i(7, 6)
var player_visual := Vector2(7.0, 6.0)
var route: Array[Vector2i] = []
var pending_target := ""
var last_room := ""
var npc_data: Dictionary = {
    "marta": {"pos": Vector2i(4, 4), "name": "Марта", "color": Color("b9c3a5")},
    "ruta": {"pos": Vector2i(2, 8), "name": "Посетительница", "color": Color("c39c84")},
    "nor": {"pos": Vector2i(3, 3), "name": "Посетитель", "color": Color("b5a0bc")}
}
var nor_visible := true
var ruta_visible := true
var nor_in_study := false
var nor_left := false
var active_hover := ""
var label_overrides: Dictionary = {}
var lights_time := 0.0
var walk_speed := 3.1
var held_step_cooldown := 0.0

const HOTSPOTS = {
    "desk": {"pos": Vector2i(8, 5), "name": "Письменный стол", "room": "study"},
    "drawer": {"pos": Vector2i(9, 6), "name": "Секретный ящик", "room": "study"},
    "ledger": {"pos": Vector2i(8, 3), "name": "Книга входов", "room": "study"},
    "window": {"pos": Vector2i(7, 2), "name": "Окно в сад", "room": "study"},
    "toy": {"pos": Vector2i(12, 5), "name": "Плюшевая акула", "room": "nursery"},
    "portrait": {"pos": Vector2i(12, 8), "name": "Семейный портрет", "room": "nursery"},
    "door": {"pos": Vector2i(2, 5), "name": "Парадная дверь", "room": "hall"},
    "bell": {"pos": Vector2i(3, 7), "name": "Скамья для посетителей", "room": "hall"}
}

func iso(c: Vector2) -> Vector2:
    return Vector2((c.x - c.y) * TW, (c.x + c.y) * TH)

func uniso(p: Vector2) -> Vector2i:
    var a := p.x / TW
    var b := p.y / TH
    return Vector2i(roundi((a + b) / 2.0), roundi((b - a) / 2.0))

func room_for(c: Vector2i) -> String:
    if c.x < 5:
        return "hall"
    if c.x < 10:
        return "study"
    return "nursery"

func cell_valid(c: Vector2i) -> bool:
    if c.x < MIN_X or c.x > MAX_X or c.y < MIN_Y or c.y > MAX_Y:
        return false
    if c.x == 5 and c.y != 5:
        return false
    if c.x == 10 and c.y != 6:
        return false
    # Стол, шкаф, кровать и сундук — реальные препятствия, а не картинки.
    if c in [Vector2i(8, 5), Vector2i(7, 3), Vector2i(12, 3), Vector2i(12, 9)]:
        return false
    return true

func _find_path(start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
    var q: Array[Vector2i] = [start]
    var came: Dictionary = {start: start}
    var idx := 0
    var offsets := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
    while idx < q.size():
        var current := q[idx]
        idx += 1
        if current == goal:
            break
        for d in offsets:
            var n: Vector2i = current + d
            if cell_valid(n) and not came.has(n):
                came[n] = current
                q.append(n)
    if not came.has(goal):
        return []
    var out: Array[Vector2i] = []
    var cur: Vector2i = goal
    while cur != start:
        out.push_front(cur)
        cur = came[cur]
    return out

func _nearest_accessible(c: Vector2i) -> Vector2i:
    if cell_valid(c):
        return c
    for radius in range(1, 5):
        for dx in range(-radius, radius + 1):
            for dy in range(-radius, radius + 1):
                if abs(dx) + abs(dy) != radius:
                    continue
                var probe := c + Vector2i(dx, dy)
                if cell_valid(probe):
                    return probe
    return player_cell

func go_to_cell(c: Vector2i, on_arrival: String = "") -> void:
    var target := _nearest_accessible(c)
    var possible := _find_path(player_cell, target)
    if possible.is_empty() and player_cell != target:
        return
    route = possible
    pending_target = on_arrival
    if route.is_empty() and pending_target != "":
        var stored := pending_target
        pending_target = ""
        arrived_at.emit(stored)

func goto_hotspot(id: String) -> void:
    var pos: Vector2i
    if HOTSPOTS.has(id):
        pos = HOTSPOTS[id]["pos"]
    elif npc_data.has(id):
        pos = Vector2i(npc_data[id]["pos"])
    else:
        return
    go_to_cell(pos, id)

func target_at(global_point: Vector2) -> String:
    var p := to_local(global_point)
    var best := 38.0
    var result := ""
    for id in HOTSPOTS.keys():
        var dist := p.distance_to(iso(HOTSPOTS[id]["pos"]))
        if dist < best:
            best = dist
            result = id
    for id in npc_data.keys():
        if (id == "nor" and (not nor_visible or nor_left)) or (id == "ruta" and not ruta_visible):
            continue
        var dist := p.distance_to(iso(npc_data[id]["pos"]) + Vector2(0, -14))
        if dist < best:
            best = dist
            result = id
    return result

func click_at(global_point: Vector2) -> void:
    var id := target_at(global_point)
    if id != "":
        goto_hotspot(id)
    else:
        go_to_cell(uniso(to_local(global_point)))

func _process(delta: float) -> void:
    held_step_cooldown -= delta
    # WASD / стрелки: отдельно от навигации кликом, но через общие препятствия.
    if held_step_cooldown <= 0.0 and route.is_empty():
        var motion := Vector2i.ZERO
        if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
            motion += Vector2i(-1, 0)
        elif Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
            motion += Vector2i(1, 0)
        elif Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
            motion += Vector2i(0, -1)
        elif Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
            motion += Vector2i(0, 1)
        if motion != Vector2i.ZERO:
            var wanted := player_cell + motion
            if cell_valid(wanted):
                route = [wanted]
                pending_target = ""
            held_step_cooldown = 0.12
    if not route.is_empty():
        var next: Vector2i = route[0]
        player_visual = player_visual.move_toward(Vector2(next), delta * walk_speed)
        if player_visual.distance_to(Vector2(next)) < 0.012:
            player_visual = Vector2(next)
            player_cell = next
            route.remove_at(0)
            var room := room_for(player_cell)
            if room != last_room:
                last_room = room
                room_changed.emit(room)
            if route.is_empty() and pending_target != "":
                var id := pending_target
                pending_target = ""
                arrived_at.emit(id)
    lights_time += delta
    queue_redraw()

func _ready() -> void:
    last_room = room_for(player_cell)

func _diamond(c: Vector2, left: float, top: float, fill: Color, outline: Color = Color.TRANSPARENT) -> void:
    var shape := PackedVector2Array([c + Vector2(0, -top), c + Vector2(left, 0), c + Vector2(0, top), c + Vector2(-left, 0)])
    draw_colored_polygon(shape, fill)
    if outline.a > 0.0:
        var border_points := shape.duplicate()
        border_points.append(shape[0])
        draw_polyline(border_points, outline, 1.1, true)

func _wall_between(a: Vector2i, b: Vector2i, color: Color) -> void:
    var v1 := iso(Vector2(a))
    var v2 := iso(Vector2(b))
    draw_line(v1, v2, color, 7.0, true)
    draw_line(v1 + Vector2(0, -12), v2 + Vector2(0, -12), color.darkened(0.22), 3.0, true)

func _draw() -> void:
    # Фон, каменный пол, два частных пространства, обысканный кабинет.
    for x in range(MIN_X, MAX_X + 1):
        for y in range(MIN_Y, MAX_Y + 1):
            var c := Vector2i(x, y)
            var base := Color("34444c")
            if c.x >= 5 and c.x < 10:
                base = Color("4e423b")
            elif c.x >= 10:
                base = Color("404a43")
            if ((x + y) % 2) == 0:
                base = base.lightened(0.075)
            _diamond(iso(Vector2(c)), TW, TH, base, Color("1b292d"))
    # Ковры, вытоптанная тропа и следы вчерашнего обыска.
    for p in [Vector2(7, 5), Vector2(7, 6), Vector2(8, 6), Vector2(9, 5)]:
        _diamond(iso(p), TW - 5, TH - 3, Color("653f3d", 0.52))
    for x in range(1, 14):
        _wall_between(Vector2i(x, 1), Vector2i(x + 1, 1), Color("667077"))
        _wall_between(Vector2i(x, 11), Vector2i(x + 1, 11), Color("596263"))
    for y in range(1, 11):
        if y != 5:
            _wall_between(Vector2i(5, y), Vector2i(5, y + 1), Color("90877b"))
        if y != 6:
            _wall_between(Vector2i(10, y), Vector2i(10, y + 1), Color("7c8576"))
    # Тёплый свет свечей и беспорядок после ночного обыска.
    var glow_a: Vector2 = iso(Vector2(8, 2))
    var glow_b: Vector2 = iso(Vector2(3, 5))
    for radius in range(90, 10, -10):
        draw_circle(glow_a + Vector2(0, -25), float(radius), Color(0.99, 0.70, 0.33, 0.005))
        draw_circle(glow_b + Vector2(0, -20), float(radius) * 0.78, Color(0.99, 0.70, 0.33, 0.005))
    for scrap in [Vector2(7.4, 4.7), Vector2(8.4, 6.4), Vector2(9.2, 5.2), Vector2(8.3, 3.7)]:
        var sp := iso(scrap)
        draw_colored_polygon(PackedVector2Array([sp + Vector2(-8, -5), sp + Vector2(4, -8), sp + Vector2(11, 0), sp + Vector2(-2, 4)]), Color("d6c4a2", 0.78))
    # Миниатюрные предметы; подписи и подсветка покажут, куда можно подойти.
    for id in HOTSPOTS.keys():
        var h: Dictionary = HOTSPOTS[id]
        var p := iso(h["pos"])
        var tone := Color("b99a77")
        if id in ["drawer", "desk", "ledger"]:
            tone = Color("d9ac77")
        elif id in ["toy", "portrait"]:
            tone = Color("b7c1ad")
        if active_hover == id:
            _diamond(p, 23.0, 12.0, Color("d9b884", 0.22))
        match id:
            "desk":
                draw_rect(Rect2(p + Vector2(-29, -22), Vector2(58, 22)), Color("554034"), true)
                draw_rect(Rect2(p + Vector2(-29, -22), Vector2(58, 22)), Color("ad8d68"), false, 2.0)
                draw_line(p + Vector2(-14, -16), p + Vector2(19, -14), Color("dfd0a8"), 3)
            "drawer":
                draw_rect(Rect2(p + Vector2(-16, -12), Vector2(32, 17)), Color("624738"), true)
                draw_circle(p + Vector2(0, -4), 3, Color("e1b77b"))
            "ledger":
                draw_rect(Rect2(p + Vector2(-18, -15), Vector2(36, 20)), Color("697c66"), true)
                draw_line(p + Vector2(-5, -15), p + Vector2(-5, 5), Color("d2b88e"), 2)
            "window":
                draw_rect(Rect2(p + Vector2(-22, -38), Vector2(44, 32)), Color("88b6b5", 0.55), true)
                draw_line(p + Vector2(0, -38), p + Vector2(0, -6), Color("d1c39c"), 3)
            "toy":
                draw_circle(p + Vector2(-7, -10), 13, Color("768f9b"))
                draw_colored_polygon(PackedVector2Array([p + Vector2(0, -28), p + Vector2(13, -5), p + Vector2(-12, -5)]), Color("6b8390"))
            "portrait":
                draw_rect(Rect2(p + Vector2(-13, -41), Vector2(26, 32)), Color("b6a27a"), true)
                draw_rect(Rect2(p + Vector2(-9, -37), Vector2(18, 24)), Color("554a44"), true)
            "door":
                draw_rect(Rect2(p + Vector2(-20, -33), Vector2(40, 32)), Color("7c5945"), true)
                draw_circle(p + Vector2(12, -13), 2.5, Color("d7c497"))
            "bell":
                draw_rect(Rect2(p + Vector2(-26, -17), Vector2(52, 17)), Color("6e5848"), true)
        if id not in ["desk", "drawer", "ledger", "window", "toy", "portrait", "door", "bell"]:
            draw_circle(p, 8, tone)
        draw_circle(p + Vector2(0, 12), 3.5, tone)
    # Персонажи; сортировка для корректной окклюзии по высоте.
    var sprites: Array = []
    for id in npc_data.keys():
        if (id == "nor" and (not nor_visible or nor_left)) or (id == "ruta" and not ruta_visible):
            continue
        sprites.append({"id": id, "pos": iso(npc_data[id]["pos"]), "color": npc_data[id]["color"]})
    sprites.append({"id": "player", "pos": iso(player_visual), "color": Color("c4aa84")})
    sprites.sort_custom(func(a, b): return a["pos"].y < b["pos"].y)
    for item in sprites:
        var p_base: Vector2 = item["pos"]
        var wobble: float = sin(lights_time * 1.45 + p_base.x * 0.11) * 1.15
        var p: Vector2 = p_base + Vector2(0, wobble)
        draw_set_transform(Vector2.ZERO)
        _draw_ellipse(p + Vector2(0, 7), Vector2(17, 7), Color(0, 0, 0, 0.35))
        draw_colored_polygon(PackedVector2Array([p + Vector2(-10, 6), p + Vector2(0, -16), p + Vector2(10, 6)]), item["color"])
        draw_circle(p + Vector2(0, -23), 7, Color("d2b6a0"))
        draw_circle(p + Vector2(0, -27), 7, Color("292a2d"))
        if item["id"] == "player":
            draw_arc(p + Vector2(0, -11), 16, 0, TAU, 20, Color("efc983"), 2.0)
        else:
            var actor_name: String = str(label_overrides.get(item["id"], npc_data[item["id"]]["name"]))
            draw_string(ThemeDB.fallback_font, p + Vector2(-22, -43), actor_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("f3e3cb"))
    # Краткие подписи рядом с героем — не список активных квестов.
    for id in HOTSPOTS.keys():
        var h: Dictionary = HOTSPOTS[id]
        if Vector2(h["pos"]).distance_to(player_visual) <= 1.8:
            var p := iso(h["pos"])
            draw_string(ThemeDB.fallback_font, p + Vector2(-36, 29), str(h["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("eee1c9", 0.88))

func _draw_ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
    var poly := PackedVector2Array()
    for i in range(17):
        var angle := float(i) / 16.0 * TAU
        poly.append(center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
    draw_colored_polygon(poly, color)
