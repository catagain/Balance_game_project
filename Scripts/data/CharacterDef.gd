extends Resource
class_name CharacterDef

@export var id: StringName = &""
@export var display_name: String = ""
@export var role: StringName = &"fighter"
@export var max_hp: float = 140.0
@export var attack: float = 26.0
@export var defense: float = 8.0
@export var speed: float = 1.2
@export var collision_radius: float = 0.75
@export var skill: SkillDef
@export var visual_id: StringName = &""
@export var tags: Array[StringName] = []