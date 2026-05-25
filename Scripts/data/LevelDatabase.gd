extends Resource
class_name LevelDatabase

@export var levels: Array[LevelDef] = []

var _by_id: Dictionary = {}


func get_level(level_id: StringName) -> LevelDef:
	if _by_id.is_empty():
		_rebuild_index()
	var found: Variant = _by_id.get(level_id)
	return found as LevelDef


func _rebuild_index() -> void:
	_by_id.clear()
	for level in levels:
		if level == null:
			continue
		_by_id[level.id] = level
