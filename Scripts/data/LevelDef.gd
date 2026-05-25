extends Resource
class_name LevelDef

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""

@export var map_scene: PackedScene
@export var map_id: StringName = &"default_board"
@export var tile_size: float = 2.0
@export var round_time_limit: float = 90.0
@export var map_rotation_speed: float = 1.2

@export var left_team: TeamSetupDef
@export var right_team: TeamSetupDef

@export var rules_overrides: Dictionary = {}
@export var meta: Dictionary = {}
