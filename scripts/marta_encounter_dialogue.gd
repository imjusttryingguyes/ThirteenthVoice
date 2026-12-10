class_name MartaEncounterDialogue
extends PanelContainer

signal answered(index: int)
signal closed

const SCRIPT_PATH := "res://story/marta_b7.json"

@onready var speaker: Label = %MartaSpeaker
@onready var line: Label = %MartaLine
@onready var options: Array[Button] = [%QuestionOne, %QuestionTwo]
@onready var close_button: Button = %LeaveDialogue

var _data: Dictionary
var _met := false
var _read: Array[int] = []
var _fade: Tween


func _ready() -> void:
    var source: Variant = JSON.parse_string(FileAccess.get_file_as_string(SCRIPT_PATH))
    if source is Dictionary:
        _data = source
    for index in range(options.size()):
        options[index].pressed.connect(answer.bind(index))
    close_button.pressed.connect(func() -> void: closed.emit())


func open() -> bool:
    if visible or not is_available():
        return false
    speaker.text = _data["speaker"]
    line.text = _data["repeat_line"] if _met else _data["first_line"]
    _met = true
    _set_questions()
    show()
    modulate.a = 0.0
    _fade = create_tween()
    _fade.tween_property(self, "modulate:a", 1.0, .16)
    options[0].grab_focus()
    return true


func is_available() -> bool:
    return _data.get("options", []).size() == options.size()


func answer(index: int) -> void:
    if not visible or index < 0 or index >= options.size():
        return
    line.text = _data["options"][index]["reply"]
    if index not in _read:
        _read.append(index)
    _set_questions()
    answered.emit(index)


func dismiss() -> void:
    if _fade and _fade.is_valid():
        _fade.kill()
    var focused := get_viewport().gui_get_focus_owner()
    if focused != null and is_ancestor_of(focused):
        focused.release_focus()
    hide()


func reset_history() -> void:
    _met = false
    _read.clear()


func _set_questions() -> void:
    for index in range(options.size()):
        var marker := " · " if index not in _read else " ✓ "
        options[index].text = "%d%s%s" % [index + 1, marker, _data["options"][index]["question"]]


func _unhandled_key_input(event: InputEvent) -> void:
    if visible and event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_1 or event.keycode == KEY_2:
            answer(int(event.keycode - KEY_1))
            get_viewport().set_input_as_handled()
