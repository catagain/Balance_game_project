extends Resource
class_name CharacterDatabase

@export var characters: Array[CharacterDef] = []

var _by_id: Dictionary = {}


func get_character(character_id: StringName) -> CharacterDef:
	if _by_id.is_empty():
		_rebuild_index()
	var found: Variant = _by_id.get(character_id)
	return found as CharacterDef


func build_unit_stats(character_id: StringName, overrides: Dictionary = {}) -> Dictionary:
	var character: CharacterDef = get_character(character_id)
	if character == null:
		push_warning("Missing CharacterDef for id: %s" % String(character_id))
		return _apply_overrides({
			"character_id": String(character_id),
			"display_name": String(character_id),
			"role": "fighter",
			"hp": 140.0,
			"atk": 26.0,
			"def": 8.0,
			"spd": 1.2,
			"collision_radius": 0.75,
			"skill_id": "",
			"skill_name": "",
			"skill_multiplier": 1.85,
			"skill_hits": 5,
			"visual_id": "",
			"tags": []
		}, overrides)

	var skill: SkillDef = character.skill
	return _apply_overrides({
		"character_id": String(character.id),
		"display_name": character.display_name,
		"role": String(character.role),
		"hp": character.max_hp,
		"atk": character.attack,
		"def": character.defense,
		"spd": character.speed,
		"collision_radius": character.collision_radius,
		"skill_id": "" if skill == null else String(skill.id),
		"skill_name": "" if skill == null else skill.display_name,
		"skill_multiplier": 1.85 if skill == null else skill.power_ratio,
		"skill_hits": 5 if skill == null else skill.trigger_hits,
		"visual_id": String(character.visual_id),
		"tags": character.tags.duplicate()
	}, overrides)


func _apply_overrides(base_stats: Dictionary, overrides: Dictionary) -> Dictionary:
	var stats: Dictionary = base_stats.duplicate(true)
	for key in overrides.keys():
		stats[key] = overrides[key]
	return stats


func _rebuild_index() -> void:
	_by_id.clear()
	for character in characters:
		if character == null:
			continue
		_by_id[character.id] = character