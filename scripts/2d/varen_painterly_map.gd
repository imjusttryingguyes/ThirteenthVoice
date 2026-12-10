extends "res://scripts/2d/varen_map.gd"
## B10-2: painterly in-engine art proof. The pathfinding, NPC and hotspot
## contracts stay in varen_map.gd; this script only draws the world.
## All strokes are deterministic: no random-looking visual flicker.
const NIGHT := Color("#24262c")
const INK_DEEP := Color("#302b2e")
const LINEN := Color("#d6c4a7")
const OAK := Color("#62473b")
const OAK_HI := Color("#99745a")
const COPPER := Color("#b79166")
const ASH := Color("#8b847b")
const LIGHT_BLUE := Color("#a2c0bb")
const PARCHMENT := Color("#e1d2b4")
const VELVET := Color("#70494b")
const FOCUS := Color("#edce92")

func _brush_line(a: Vector2, b: Vector2, c: Color, width: float = 1.0) -> void:
    draw_line(a, b, c, width, true)

func _polygon(points: Array[Vector2], color: Color, edge: Color = Color.TRANSPARENT, edge_width: float = 1.0) -> void:
    var poly := PackedVector2Array(points)
    draw_colored_polygon(poly, color)
    if edge.a > 0.0:
        var outline := poly.duplicate()
        outline.append(poly[0])
        draw_polyline(outline, edge, edge_width, true)

func _oval(c: Vector2, w: float, h: float, color: Color) -> void:
    var points: Array[Vector2] = []
    for i in range(21):
        var angle := TAU * float(i) / 20.0
        points.append(c + Vector2(cos(angle) * w, sin(angle) * h))
    _polygon(points, color)

func _paper_grain() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 9381427
    for i in range(290):
        var px := rng.randf_range(4.0, 666.0)
        var py := rng.randf_range(4.0, 390.0)
        var stroke := rng.randf_range(2.0, 9.0)
        var dark := Color(0.13, 0.10, 0.09, rng.randf_range(0.018, 0.07))
        _brush_line(Vector2(px, py), Vector2(px + stroke, py - stroke * 0.21), dark, rng.randf_range(0.5, 1.9))
    for i in range(40):
        var px := rng.randf_range(0.0, 672.0)
        var py := rng.randf_range(0.0, 390.0)
        draw_circle(Vector2(px, py), rng.randf_range(3.0, 13.0), Color(0.89, 0.74, 0.52, 0.014))

func _draw_foundations() -> void:
    draw_rect(Rect2(-18, -39, 710, 478), Color("#1d2127"))
    draw_rect(Rect2(-8, -18, 689, 427), Color("#3a3435"))
    # Hall's old, uneven limestone blocks; every row is deliberately staggered.
    draw_rect(Rect2(0, 0, 336, 392), Color("#817b71"))
    for y in range(8):
        var yy := float(y) * CELL_H
        _brush_line(Vector2(0, yy), Vector2(336, yy), Color("#4a4845", 0.59), 1.4)
        for x in range(5):
            var xx := float(x) * 67.0 + (33.0 if y % 2 == 0 else 0.0)
            _brush_line(Vector2(xx, yy + 1), Vector2(xx - 6, yy + CELL_H - 3), Color("#c2b3a0", 0.25), 2.0)
            _brush_line(Vector2(xx + 3, yy + 5), Vector2(xx - 3, yy + CELL_H - 6), Color("#393b3a", 0.42), 1.0)
    # Warm floorboards in the study, with a unified muted surface.
    draw_rect(Rect2(336, 0, 336, 392), Color("#756158"))
    for y in range(16):
        var yy := float(y) * 25.0 + 1.0
        var wood := Color("#8e7161", 0.55) if y % 3 == 0 else Color("#493c38", 0.4)
        _brush_line(Vector2(336, yy), Vector2(672, yy), wood, 1.5)
        for x in range(3):
            var xx := 336.0 + float(x) * 113.0 + (44.0 if y % 2 == 0 else 0.0)
            _brush_line(Vector2(xx, yy), Vector2(xx + 1.0, yy + 24), Color("#322f30", 0.27), 1.0)
    # Soft, pale light entering from an upper study window, on the floor.
    _polygon([
        Vector2(540, 11), Vector2(632, 11),
        Vector2(585, 240), Vector2(436, 225)
    ], Color(0.73, 0.86, 0.83, 0.105))
    _polygon([
        Vector2(540, 11), Vector2(576, 11),
        Vector2(480, 228), Vector2(437, 223)
    ], Color(0.82, 0.92, 0.89, 0.075))
    # A hand-made, faded textile, not a seamless procedural wallpaper.
    var rug := Rect2(403, 214, 219, 156)
    _polygon([
        rug.position + Vector2(0, 8), rug.position + Vector2(210, 0),
        rug.position + Vector2(219, 147), rug.position + Vector2(7, 156)
    ], Color("#6d4145", 0.90), Color("#b48d75", 0.72), 3.0)
    var inner := rug.grow(-12)
    draw_rect(inner, Color("#a27871", 0.24), false, 1.6)
    for i in range(6):
        var x := float(i) * 33.0 + 423.0
        _polygon([
            Vector2(x, 296), Vector2(x + 12, 269),
            Vector2(x + 24, 296), Vector2(x + 12, 326)
        ], Color("#c49c81", 0.16), Color("#d2ab87", 0.15))
    for i in range(20):
        _brush_line(Vector2(410 + i * 10, 370), Vector2(413 + i * 10, 375), Color("#c4a58f", 0.65), 1.2)

func _wall_panel(x: float, y: float, w: float, h: float) -> void:
    draw_rect(Rect2(x, y, w, h), Color("#51413b"))
    draw_rect(Rect2(x + 5, y + 5, w - 10, h - 10), Color("#786051"))
    draw_rect(Rect2(x + 9, y + 9, w - 18, h - 18), Color("#60473c"))
    draw_rect(Rect2(x + 12, y + 11, w - 24, h - 22), Color("#96765e", 0.22))
    _brush_line(Vector2(x + 7, y + h - 6), Vector2(x + w - 7, y + h - 6), Color("#c5a077", 0.38), 1.5)

func _draw_architecture() -> void:
    # Tall study wall, old timber panels and heavy stone in the hall.
    draw_rect(Rect2(333, -30, 345, 39), Color("#413a39"))
    draw_rect(Rect2(0, -30, 332, 39), Color("#625e57"))
    for i in range(6):
        _wall_panel(340 + float(i) * 54.0, -23, 53, 30)
    draw_rect(Rect2(-13, 0, 14, 392), Color("#514945"))
    draw_rect(Rect2(668, 0, 14, 392), Color("#392f31"))
    draw_rect(Rect2(-10, 388, 693, 16), Color("#4b403d"))
    _brush_line(Vector2(0, 4), Vector2(672, 4), Color("#c0a28a", 0.4), 2.0)
    _brush_line(Vector2(0, 389), Vector2(672, 389), Color("#211d22", 0.8), 3.0)

    # A thick, physical partition separating hall and father's study.
    draw_rect(Rect2(278, 0, 58, 148), Color("#514744"))
    draw_rect(Rect2(278, 196, 58, 196), Color("#514744"))
    for y in [3, 52, 101, 200, 250, 300, 349]:
        _wall_panel(284, float(y), 46, 43)
    draw_rect(Rect2(276, 143, 62, 12), Color("#312a2c"))
    draw_rect(Rect2(276, 191, 62, 11), Color("#312a2c"))
    _brush_line(Vector2(282, 145), Vector2(282, 198), Color("#b89873", 0.75), 3.0)
    _brush_line(Vector2(333, 145), Vector2(333, 198), Color("#b89873", 0.75), 3.0)

    # Heraldic tapestry in the hall, designed as a simple color mass.
    _polygon([
        Vector2(20, 8), Vector2(92, 8), Vector2(90, 68),
        Vector2(56, 84), Vector2(23, 65)
    ], Color("#684c50"), Color("#b89a78", 0.7), 2.0)
    _polygon([
        Vector2(40, 32), Vector2(56, 19), Vector2(75, 32),
        Vector2(67, 59), Vector2(56, 67), Vector2(46, 59)
    ], Color("#d0b590", 0.72), Color("#422f34", 0.55))
    _brush_line(Vector2(55, 18), Vector2(55, 69), Color("#684d4c"), 2.0)

    # Narrow stained-glass window and its believable light-bearing frame.
    draw_rect(Rect2(528, -20, 86, 48), Color("#272d33"))
    draw_rect(Rect2(534, -16, 74, 40), Color("#87a7a5"))
    _polygon([
        Vector2(538, -14), Vector2(572, -14),
        Vector2(562, 22), Vector2(538, 22)
    ], Color("#cad6c5", 0.77))
    _brush_line(Vector2(571, -16), Vector2(571, 24), Color("#484343"), 4.0)
    _brush_line(Vector2(534, 7), Vector2(608, 7), Color("#484343"), 3.0)
    draw_rect(Rect2(527, -21, 89, 50), Color("#b69c7d", 0.75), false, 4.0)
    draw_rect(Rect2(522, 25, 98, 8), Color("#5a463f"))
    # Curtain ends, kept away from player navigation.
    _polygon([Vector2(519, -14), Vector2(534, -14), Vector2(539, 41), Vector2(515, 50)], Color("#674b50"))
    _polygon([Vector2(609, -14), Vector2(621, -12), Vector2(630, 50), Vector2(607, 42)], Color("#674b50"))

    # Framed survey, a small landscape painting suggesting political history.
    draw_rect(Rect2(400, -22, 93, 61), Color("#4b3934"))
    draw_rect(Rect2(405, -17, 82, 53), Color("#b49b76"), false, 5.0)
    draw_rect(Rect2(410, -13, 74, 44), Color("#718382"))
    _polygon([
        Vector2(410, 25), Vector2(425, 14), Vector2(440, 20),
        Vector2(455, 7), Vector2(484, 27)
    ], Color("#3f5353", 0.83))
    _polygon([Vector2(426, 26), Vector2(435, 2), Vector2(446, 26)], Color("#3c4243"))
    _brush_line(Vector2(410, 29), Vector2(484, 29), Color("#d3bb93", 0.35), 1.6)

func _bookcase(x: float, y: float, width: float, height: float, seed: int) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed
    draw_rect(Rect2(x - 6, y - 7, width + 12, height + 14), Color("#352e30"))
    draw_rect(Rect2(x, y, width, height), Color("#705344"))
    draw_rect(Rect2(x + 7, y + 6, width - 14, height - 12), Color("#342d2e"))
    var rows := maxi(1, int(height / 27.0))
    for row in range(rows):
        var top := y + 8.0 + float(row) * 27.0
        var xx := x + 9.0
        while xx < x + width - 12:
            var thick := rng.randf_range(5.5, 10.5)
            var tall := rng.randf_range(13.0, 20.0)
            var choice := rng.randi_range(0, 4)
            var color: Color = [Color("#866851"), Color("#8c7971"), Color("#596c6a"), Color("#765057"), Color("#ae8c64")][choice]
            draw_rect(Rect2(xx, top + (20.0 - tall), thick, tall), color)
            _brush_line(Vector2(xx + thick * 0.35, top + 4), Vector2(xx + thick * 0.35, top + 14), Color("#e1c698", 0.31), 0.9)
            xx += thick + 1.0
        draw_rect(Rect2(x + 5, top + 20.0, width - 10, 5), Color("#9b775a"))
        _brush_line(Vector2(x + 6, top + 21), Vector2(x + width - 6, top + 21), Color("#ddba83", 0.3), 1.0)
    draw_rect(Rect2(x, y, width, height), Color("#b28d65", 0.51), false, 3.0)
    draw_rect(Rect2(x + 5, y + 2, width - 10, height - 4), Color("#302c30", 0.7), false, 1.3)

func _draw_furniture() -> void:
    # Shelves occupy real blocked cells at (8,2), (9,2) and (11,2).
    _bookcase(393, 49, 105, 68, 38)
    _bookcase(561, 49, 51, 68, 481)

    # Writing desk: rich silhouette without Meshy or a unique 3D prop.
    draw_rect(Rect2(488, 204, 133, 100), Color(0.12, 0.10, 0.10, 0.4))
    _polygon([
        Vector2(487, 208), Vector2(630, 204),
        Vector2(633, 273), Vector2(489, 279)
    ], Color("#583f35"), Color("#352e2b"), 2.6)
    _polygon([
        Vector2(483, 198), Vector2(624, 196),
        Vector2(627, 251), Vector2(484, 257)
    ], Color("#977357"), Color("#3e3130"), 3.0)
    draw_rect(Rect2(490, 203, 129, 44), Color("#654d43", 0.42), false, 2.0)
    # Leather writing inset.
    _polygon([
        Vector2(517, 210), Vector2(597, 208),
        Vector2(602, 242), Vector2(512, 245)
    ], Color("#4b5650"), Color("#b39670", 0.65), 1.5)
    for i in range(7):
        _brush_line(Vector2(495 + i * 18, 253), Vector2(497 + i * 18, 271), Color("#2c2528", 0.4), 1.2)
    # Physical drawer, integrated at same hotspot as the old prototype.
    draw_rect(Rect2(578, 257, 40, 17), Color("#44332f"))
    draw_rect(Rect2(581, 259, 34, 13), Color("#79594a"), false, 1.6)
    draw_circle(Vector2(597, 266), 3.2, COPPER)
    # Ledger, sealed letter, inkstand and candle on desktop.
    _polygon([
        Vector2(517, 212), Vector2(549, 210),
        Vector2(551, 234), Vector2(519, 237)
    ], Color("#cfc1a3"), Color("#6d574a"), 1.4)
    _brush_line(Vector2(524, 218), Vector2(544, 216), Color("#71665d"), 1.1)
    _brush_line(Vector2(524, 224), Vector2(542, 223), Color("#71665d"), 1.1)
    draw_rect(Rect2(594, 216, 16, 16), Color("#342f35"))
    draw_circle(Vector2(603, 220), 5, Color("#b08e60"))
    _brush_line(Vector2(606, 214), Vector2(613, 198), Color("#c8b08d"), 2.0)
    draw_rect(Rect2(609, 225, 8, 13), Color("#e2c398"))
    draw_circle(Vector2(613, 222), 4.1, Color("#eec47b", 0.92))

    # Small sideboard in hall and a bench for visitors.
    _polygon([
        Vector2(37, 143), Vector2(145, 143),
        Vector2(147, 167), Vector2(39, 170)
    ], Color("#554039"), Color("#302d2f"), 2.0)
    draw_rect(Rect2(45, 151, 92, 12), Color("#8d6e57"))
    _brush_line(Vector2(60, 165), Vector2(61, 184), Color("#342b2b"), 5.0)
    _brush_line(Vector2(129, 165), Vector2(129, 184), Color("#342b2b"), 5.0)
    draw_rect(Rect2(64, 135, 40, 14), Color("#bca788"))
    _brush_line(Vector2(67, 142), Vector2(98, 142), Color("#6e6458"), 1.0)

    # Heavy entry door from the rainy street.
    draw_rect(Rect2(47, 189, 67, 82), Color("#342c2e"))
    draw_rect(Rect2(53, 193, 55, 74), Color("#754f3e"))
    draw_rect(Rect2(59, 200, 43, 60), Color("#342a2c", 0.67), false, 3.0)
    _brush_line(Vector2(82, 195), Vector2(82, 264), Color("#a87b58", 0.3), 1.0)
    draw_circle(Vector2(96, 232), 4.0, COPPER)

    # Documents abandoned after a royal search.
    var papers := [
        Vector2(388, 190), Vector2(452, 162), Vector2(638, 319),
        Vector2(381, 343), Vector2(235, 282)
    ]
    var angles := [-0.14, 0.07, 0.16, -0.21, 0.10]
    for i in range(papers.size()):
        var p: Vector2 = papers[i]
        var tilt: float = angles[i]
        draw_set_transform(p, tilt, Vector2.ONE)
        draw_rect(Rect2(-13, -8, 26, 17), Color("#dbc9a9"))
        for row in range(3):
            _brush_line(Vector2(-9, -4 + row * 4), Vector2(7, -4 + row * 4), Color("#675e53", 0.55), 0.9)
        draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_lighting() -> void:
    # A local amber glow, controlled enough not to erase interaction silhouettes.
    for i in range(7, 0, -1):
        var radius := 16.0 + float(i) * 18.0
        draw_circle(Vector2(617, 215), radius, Color(0.98, 0.73, 0.39, 0.012))
    for i in range(5, 0, -1):
        draw_circle(Vector2(560, 55), float(i) * 17.0, Color(0.67, 0.82, 0.79, 0.009))
    # Transparent, hand-laid brown vignette on the lower edges.
    for i in range(5):
        var alpha := 0.035 + float(i) * 0.008
        draw_rect(Rect2(0, 388 - float(i) * 5, 672, 5), Color(0.14, 0.11, 0.12, alpha))

func _character(id: String, ground: Vector2, shade: Color) -> void:
    var p := ground
    var moving := id == "player" and not route.is_empty()
    var bob := sin(walk_anim * 11.0) * 1.5 if moving else 0.0
    p.y += bob
    _oval(p + Vector2(0, 10), 16.0, 5.3, Color(0.10, 0.08, 0.09, 0.40))
    var cloak := shade.darkened(0.13)
    # Broad coat/dress silhouette, deliberate simplified 3/4 perspective.
    _polygon([
        p + Vector2(-9, -20), p + Vector2(9, -20),
        p + Vector2(17, 12), p + Vector2(-17, 12)
    ], cloak, INK_DEEP, 2.0)
    _polygon([
        p + Vector2(-4, -16), p + Vector2(6, -16),
        p + Vector2(11, 7), p + Vector2(-11, 7)
    ], shade, Color("#ebd5ae", 0.19), 0.9)
    # Shoulder and hands.
    _brush_line(p + Vector2(-10, -12), p + Vector2(-15, -2), cloak.lightened(0.05), 5.0)
    _brush_line(p + Vector2(11, -12), p + Vector2(16, -4), cloak.lightened(0.04), 5.0)
    draw_circle(p + Vector2(-15, 0), 3.2, Color("#b99b83"))
    draw_circle(p + Vector2(16, -1), 3.2, Color("#b99b83"))
    # Face, hair and neck silhouette (larger than real-world anatomy for legibility).
    draw_circle(p + Vector2(0, -27), 10.0, Color("#cbb09a"))
    draw_circle(p + Vector2(-2, -31), 8.1, Color("#51413c"))
    _polygon([
        p + Vector2(-6, -26), p + Vector2(7, -29),
        p + Vector2(6, -20), p + Vector2(-2, -17)
    ], Color("#d5b69b"))
    draw_circle(p + Vector2(5, -26), 1.2, INK_DEEP)
    if id == "marta":
        draw_circle(p + Vector2(-5, -31), 8.0, Color("#b7b2a6"))
        draw_circle(p + Vector2(-10, -36), 5.0, Color("#c4c0b4"))
        _polygon([
            p + Vector2(-6, -12), p + Vector2(7, -12),
            p + Vector2(11, 9), p + Vector2(-10, 9)
        ], Color("#d1c4a9"), Color("#7c7066", 0.7), 1.2)
        _brush_line(p + Vector2(9, -9), p + Vector2(14, 2), Color("#c7a979"), 2.2)
        for k in range(3):
            draw_circle(p + Vector2(13 + float(k) * 2.2, 2), 1.6, COPPER)
    elif id == "ruta":
        _polygon([
            p + Vector2(-10, -29), p + Vector2(0, -43),
            p + Vector2(11, -29), p + Vector2(12, -14),
            p + Vector2(-11, -14)
        ], Color("#8c6c60", 0.92), Color("#523f3d", 0.85), 1.1)
        draw_circle(p + Vector2(0, -25), 8.0, Color("#c9a891"))
        draw_rect(Rect2(p + Vector2(-5, -10), Vector2(10, 12)), Color("#dfc5ac"))
    elif id == "nor":
        _brush_line(p + Vector2(-7, -29), p + Vector2(8, -29), Color("#3e3536"), 4.0)
        for xx in [-3.0, 5.0]:
            draw_arc(p + Vector2(xx, -25), 3.3, 0, TAU, 12, Color("#b6a589"), 1.4)
        draw_rect(Rect2(p + Vector2(-3, -10), Vector2(5, 13)), Color("#d0bbaa"))
    else:
        _polygon([p + Vector2(-10, -33), p + Vector2(-5, -40), p + Vector2(7, -36), p + Vector2(8, -24)], Color("#3d3534"))
        _brush_line(p + Vector2(-1, -15), p + Vector2(7, 10), Color("#c3a17c"), 2.8)
        draw_arc(p + Vector2(0, 6), 21.0, 0.0, TAU, 28, FOCUS, 1.8)
    if id != "player":
        var name: String = str(label_overrides.get(id, npc_data[id]["name"]))
        var label_pos := p + Vector2(-34, -51)
        draw_string(ThemeDB.fallback_font, label_pos + Vector2(1, 1), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#2c2525"))
        draw_string(ThemeDB.fallback_font, label_pos, name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#f5e4c2"))

func _draw_people() -> void:
    var actors: Array[Dictionary] = []
    for id in npc_data.keys():
        if (id == "nor" and (not nor_visible or nor_left)) or (id == "ruta" and not ruta_visible):
            continue
        var p := cell_center(npc_data[id]["pos"])
        actors.append({"id": id, "pos": p, "color": npc_data[id]["color"]})
    actors.append({
        "id": "player",
        "pos": Vector2((player_visual.x - 0.5) * CELL_W, (player_visual.y - 0.5) * CELL_H),
        "color": Color("#917a68")
    })
    actors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["pos"].y < b["pos"].y)
    for item in actors:
        _character(str(item["id"]), item["pos"], item["color"])

func _draw_hotspots() -> void:
    if active_hover != "":
        var target := Vector2i.ZERO
        if HOTSPOTS.has(active_hover):
            target = HOTSPOTS[active_hover]["pos"]
        elif npc_data.has(active_hover):
            target = npc_data[active_hover]["pos"]
        if target != Vector2i.ZERO:
            draw_arc(cell_center(target), 25.0, 0, TAU, 32, FOCUS, 2.7, true)
    for id in HOTSPOTS:
        var h: Dictionary = HOTSPOTS[id]
        if Vector2(h["pos"]).distance_to(player_visual) < 2.3:
            var p := cell_center(h["pos"])
            var title := str(h["name"])
            var at := p + Vector2(-37, 37)
            draw_string(ThemeDB.fallback_font, at + Vector2(1, 1), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK_DEEP)
            draw_string(ThemeDB.fallback_font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, PARCHMENT)
    # Quiet engraved titles are part of the physical place, not floating quest UI.
    draw_string(ThemeDB.fallback_font, Vector2(124, 23), "ПЕРЕДНЯЯ", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#ede0c6", 0.64))
    draw_string(ThemeDB.fallback_font, Vector2(385, 23), "КАБИНЕТ ЭДРИКА", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#e4d2b7", 0.67))

func _draw() -> void:
    _draw_foundations()
    _paper_grain()
    _draw_architecture()
    _draw_furniture()
    _draw_lighting()
    _draw_people()
    _draw_hotspots()
