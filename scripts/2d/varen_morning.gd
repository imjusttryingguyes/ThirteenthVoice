extends "res://scripts/main.gd"
## B10-1 2D presentation of the *existing* HouseState scenario.
## Inherits all dialogue, choice, save, clock and story behaviour.
const VarenMap2D = preload("res://scripts/2d/varen_map.gd")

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
    room_map.position = Vector2(155, 176)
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
