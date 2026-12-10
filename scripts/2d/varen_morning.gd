extends "res://scripts/main.gd"
## B10-1 2D presentation of the *existing* HouseState scenario.
## Inherits all dialogue, choice, save, clock and story behaviour.
const VarenMap2D = preload("res://scripts/2d/varen_painterly_map.gd")
var _intro_hidden_hud: Array[Control] = []

func _create_scene() -> void:
    var bg := ColorRect.new()
    bg.color = Color("191d23")
    bg.position = Vector2.ZERO
    bg.size = Vector2(1366, 768)
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bg.z_index = -10
    add_child(bg)
    room_map = VarenMap2D.new()
    room_map.name = "Varen2DMap"
    room_map.position = Vector2(91, 166)
    room_map.scale = Vector2(1.18, 1.18)
    room_map.player_cell = Vector2i(3, 6)
    room_map.player_visual = Vector2(3, 6)
    add_child(room_map)
    room_map.arrived_at.connect(_on_arrived)
    room_map.room_changed.connect(_on_room_changed)

func _process(delta: float) -> void:
    if room_map != null:
        room_map.controls_enabled = (
            intro_layer == null
            and aftermath_layer == null
            and journal_panel != null
            and not journal_panel.visible
            and confirm_box != null
            and not confirm_box.visible
            and scene_context == ""
        )
    super._process(delta)

func _unhandled_input(event: InputEvent) -> void:
    # Clicking the world while reading a long conversation should not interrupt it.
    if scene_context != "" or (confirm_box != null and confirm_box.visible):
        if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
            _close_context()
        return
    super._unhandled_input(event)

# Visual direction on the existing literary UI: dark warm leather, faded paper,
# restrained gilt and squarer book-like panels rather than generic blue sci-fi UI.
func _panel_style(_bg: Color, _edge: Color = Color("6e6554")) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color("#211e20", 1.0)
    style.border_color = Color("#9a7757", 0.82)
    style.set_border_width_all(1)
    style.set_corner_radius_all(4)
    style.content_margin_left = 15
    style.content_margin_right = 15
    style.content_margin_top = 12
    style.content_margin_bottom = 12
    return style

func _button_style(fill: Color, outline: Color) -> StyleBoxFlat:
    var style := _panel_style(fill, outline)
    style.bg_color = Color("#524039") if fill.g > 0.25 else Color("#342c2b")
    style.border_color = Color("#bc986a") if outline == GOLD else Color("#67554b")
    style.set_corner_radius_all(3)
    style.content_margin_top = 8
    style.content_margin_bottom = 8
    return style

func _label(text_value: String, px: int, color: Color = TEXT) -> Label:
    var label: Label = super._label(text_value, px, color)
    if color == GOLD:
        label.add_theme_color_override("font_color", Color("#e7c693"))
    elif color == MUTED:
        label.add_theme_color_override("font_color", Color("#afa79a"))
    else:
        label.add_theme_color_override("font_color", Color("#e7d9c3"))
    return label

func _create_ui() -> void:
    super._create_ui()
    if portrait != null:
        portrait.modulate = Color("#e2cbb0")
    if response_text != null:
        response_text.add_theme_color_override("default_color", Color("#e9dbc6"))
        response_text.add_theme_stylebox_override(
            "normal", _panel_style(Color("#292522"), Color("#886c50"))
        )
    if tip_label != null:
        tip_label.add_theme_color_override("font_color", Color("#aca496"))

func _show_intro() -> void:
    # The old 3D concept cover belongs to the archived art approach.
    # Use the *real playable map* behind the opening copy instead,
    # so the player's first frame promises exactly the same art language.
    super._show_intro()
    if intro_layer == null:
        return
    intro_layer.color = Color("#141116", 0.23)
    for child in intro_layer.get_children():
        if child is TextureRect:
            child.visible = false
    # The old UI must not show through the opening illustration.
    # Hide only initially visible controls; restore them on entering the house.
    _intro_hidden_hud.clear()
    for child in interface.get_children():
        if child is Control and child != intro_layer and child.visible:
            child.visible = false
            _intro_hidden_hud.append(child)

func _start_demo() -> void:
    super._start_demo()
    for child in _intro_hidden_hud:
        if is_instance_valid(child):
            child.visible = true
    _intro_hidden_hud.clear()

func _close_context() -> void:
    super._close_context()
    if options == null:
        return
    var small_title: Label = _label("ДОМ ПОСЛЕ ОБЫСКА", 13, GOLD)
    options.add_child(small_title)
    var ambience_note: Label = _label(
        "Из кабинета ещё пахнет холодной золой. В передней ждут люди, которым от тебя что-то нужно.",
        16, MUTED
    )
    options.add_child(ambience_note)
    var hint: Label = _label(
        "Пройди через дверь, расспроси Марту или осмотри бумаги. За разговоры и обычный осмотр время не тратится.",
        15, MUTED
    )
    options.add_child(hint)
