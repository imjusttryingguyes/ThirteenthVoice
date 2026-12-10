extends "res://scripts/study_b8_blockout.gd"

@export var desk_model: PackedScene


func _make_room() -> Study3DWorld:
    var compact := StudyB8B1World.new()
    compact.desk_model = desk_model
    return compact


func _entrance() -> Vector3:
    return StudyB8B1World.COMPACT_ENTRY


func _exploration_pivot() -> Vector3:
    return Vector3(player.global_position.x * .18 - .37, .97, player.global_position.z * .18 - .25)


func _marta_visibility_height() -> float:
    return .73


func _review_caption() -> String:
    return "B8-B1   ·   КАБИНЕТ   ·   L — СРАВНИТЬ СВЕТ"
