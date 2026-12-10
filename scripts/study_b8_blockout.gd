extends "res://scripts/study3d.gd"
## B8-A framing proof. Story and interaction remain those of the B7 controller.

const DIALOGUE_FRACTION := .35
var safe_panel: ColorRect
var _lamp_variant := false


func _make_room() -> Study3DWorld:
    return StudyB8World.new()


func _entrance() -> Vector3:
    return StudyB8World.ENTRY


func _make_camera() -> void:
    camera_zoom = 10.8
    super._make_camera()


func _exploration_pivot() -> Vector3:
    return Vector3(player.global_position.x * .21 - .48, 1.08, player.global_position.z * .21 - .35)


func _frame_marta_dialogue(marta: Vector3, separation: Vector3) -> void:
    var side := -1.0 if separation.x > .05 else 1.0
    _dialogue_focus = marta + separation * .37 + Vector3.UP * 1.1
    _dialogue_offset = Vector3(side * 3.8, 1.8, 6.4)
    _dialogue_zoom = 2.66 + .25 * separation.length()


func _update_camera(delta: float) -> void:
    super._update_camera(delta)
    var viewport := get_viewport().get_visible_rect().size
    var visible_width := camera.size * viewport.x / viewport.y
    var weight := smoothstep(0.0, 1.0, _dialogue_camera_weight)
    # Center an orthographic frame in the remaining 65% of the viewport.
    camera.h_offset = visible_width * DIALOGUE_FRACTION * .5 * weight
    safe_panel.visible = marta_dialogue.visible


func _make_ui() -> void:
    super._make_ui()
    marta_dialogue.anchor_left = .035
    marta_dialogue.anchor_right = .63
    safe_panel = ColorRect.new()
    safe_panel.name = "FutureDialogueArea"
    safe_panel.color = Color("#151c20ee")
    safe_panel.anchor_left = 1.0 - DIALOGUE_FRACTION
    safe_panel.anchor_right = 1.0
    safe_panel.anchor_bottom = 1.0
    safe_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    safe_panel.hide()
    ui_root.add_child(safe_panel)
    var edge := ColorRect.new()
    edge.color = Color("#8d7857")
    edge.anchor_bottom = 1.0
    edge.offset_right = 1
    edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
    safe_panel.add_child(edge)
    var caption := Label.new()
    caption.text = "БУДУЩИЙ ДИАЛОГ · 35%"
    caption.position = Vector2(25, 27)
    caption.add_theme_color_override("font_color", Color("#c1aa86"))
    safe_panel.add_child(caption)
    var review_label := Label.new()
    review_label.text = _review_caption()
    review_label.anchor_top = 1.0
    review_label.anchor_bottom = 1.0
    review_label.offset_top = -39.0
    review_label.offset_left = 16.0
    review_label.add_theme_color_override("font_color", Color("#b8a48a"))
    review_label.add_theme_font_size_override("font_size", 13)
    ui_root.add_child(review_label)
    _exploration_hud.append(review_label)
    help_text.get_parent().get_parent().anchor_right = .60
    review_label.anchor_left = .65
    review_label.anchor_right = .98

func _review_caption() -> String:
    return "B8-A   ·   БЛОК-АУТ   ·   L — СРАВНИТЬ СВЕТ"


func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_L:
        _lamp_variant = not _lamp_variant
        (room as StudyB8World).set_lamp_variant(_lamp_variant)
        status_text.text = "Вариант Б · основной свет от лампы" if _lamp_variant else "Вариант А · основной свет из окна"
        get_viewport().set_input_as_handled()
        return
    super._unhandled_input(event)
