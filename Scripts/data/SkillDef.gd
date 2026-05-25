extends Resource
class_name SkillDef

@export var id: StringName = &""
@export var display_name: String = ""
@export var trigger_hits: int = 5
@export var power_ratio: float = 1.85
@export var target_rule: StringName = &"nearest_enemy"
@export var effect_type: StringName = &"damage"
@export var params: Dictionary = {}