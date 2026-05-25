extends Node3D

const SLOT_OVERRIDE_KEYS := ["hp", "atk", "def", "spd", "skill_multiplier", "skill_hits"]
const ATTACK_RANGE := 2.6
const ATTACK_RANGE_FIGHTER := 1.9
const MOVE_BASE_SPEED := 2.2

const ATTACK_ANIM_DUR := 0.22
const HIT_FLASH_DUR := 0.14
const CAST_ANIM_DUR := 0.36

const MANA_MAX := 100.0
const BASIC_MANA_GAIN := 22.0
const TAKEN_MANA_GAIN := 12.0
const SKILL_MULTIPLIER := 1.85
const SKILL_DEF_RATIO := 0.45
const HEAL_RANGE       := 2.8
const TAUNT_RANGE      := 5.5
const TAUNT_DURATION   := 6.0
const DEF_BOOST        := 12.0
const SKILL_HEAL_RANGE := 8.0
const RETREAT_BORDER_X    := 15.0
const RETREAT_HITS_TO_STUN := 3
const STUN_DURATION        := 2.5
const HP2_RATIO            := 0.5

const EPSILON := 0.001
const ROUND_TIME_LIMIT := 90.0
const MAP_ROTATION_SPEED := 1.2
const CAMERA_ZOOM_MIN := 0.65
const CAMERA_ZOOM_MAX := 1.65
const CAMERA_ZOOM_STEP := 0.08
const CAMERA_ZOOM_LERP_SPEED := 10.0
const CAMERA_PAN_SPEED := 11.0
const CAMERA_PAN_MARGIN := 5.0
const DRAG_START_THRESHOLD_PX := 6.0
const UNIT_PICK_TOLERANCE_PX := 42.0
const TOTAL_BALANCE_POINTS := 20
const POINT_STEP := {"hp": 5.0, "atk": 5.0, "def": 5.0, "spd": 0.2, "skill_multiplier": 0.1, "skill_hits": 1.0}
const COLLISION_RING_ALPHA := 0.20
const BALANCED_FIGHTING_RATIO_THRESHOLD := 0.20
const ATTACK_RANGE_RANGED := 7.0
const PREFERRED_RANGE_ARCHER := 5.0
const PREFERRED_RANGE_ARCHER_MIN := 3.0
const FLAG_BASE_HP := 520.0
const FLAG_NEAR_ENEMY_RANGE_MELEE := 3.2
const FLAG_NEAR_ENEMY_RANGE_RANGED := 4.4
const FLAG_CARRIER_PROTECT_RANGE_MELEE := 5.2
const FLAG_CARRIER_PROTECT_RANGE_RANGED := 7.0
const FLAG_CARRIER_ESCORT_FOLLOW_DISTANCE := 1.35
const FLAG_CARRIER_RETREAT_PUSH_DISTANCE := 2.6
const FLAG_CARRIER_ESCAPE_REACH_EPS := 0.45
const FLAG_CARRIER_TRANSFER_MAX_DISTANCE := 4.6
const FLAG_CARRIER_HANDOFF_RANGE := 2.2
const RETREAT_SPEED_MULTIPLIER := 1.2
const ROLE_AVOIDANCE_LOOKAHEAD := {"fighter": 2.1, "tank": 2.6, "healer": 1.7, "archer": 2.5}
const ROLE_AVOIDANCE_WEIGHT := {"fighter": 0.95, "tank": 1.15, "healer": 0.65, "archer": 0.80}
const ROLE_SLOT_COUNT := {"fighter": 10, "tank": 8, "healer": 6, "archer": 8}
const ROLE_SLOT_LATERAL_STEP := {"fighter": 1.05, "tank": 1.25, "healer": 0.9, "archer": 1.1}
const ROLE_SLOT_FORWARD_BIAS := {"fighter": 0.12, "tank": 0.2, "healer": 0.08, "archer": 0.05}
const TANK_KNOCKBACK_RADIUS := 4.8
const TANK_KNOCKBACK_DISTANCE := 7.0
const TANK_KNOCKBACK_AIR_TIME := 0.42
const TANK_KNOCKBACK_ARC_HEIGHT := 1.8
const HERO_DEFENSE_BONUS := 8.0
const HERO_VISUAL_SCALE := 1.28
const HERO_COLLISION_RADIUS_SCALE := 1.18
const SIDE_MISSION_OPTIONS := [
	{"id": "none", "label": "無支線"},
	{"id": "capture_flag", "label": "奪取旗幟"},
	{"id": "assassinate_leader", "label": "刺殺首領"}
]

var team_defaults := {"hp": 140.0, "atk": 26.0, "def": 8.0, "spd": 1.2}
var character_db: CharacterDatabase = preload("res://Data/characters_db.tres")
var levels_db: LevelDatabase = preload("res://Data/levels_db.tres")
var fallback_map_scene: PackedScene = preload("res://Scenes/Maps/default_board.tscn")

var round_index: int = 1
var score: int = 0
var fail_streak: int = 0
var battle_running: bool = false
var battle_elapsed: float = 0.0
var combat_feed: Array[String] = []
var current_level_index: int = 0
var current_level: LevelDef
var current_round_time_limit: float = ROUND_TIME_LIMIT
var current_map_rotation_speed: float = MAP_ROTATION_SPEED
var current_retreat_border_x: float = RETREAT_BORDER_X
var current_retreat_left_x: float = -RETREAT_BORDER_X
var current_retreat_right_x: float = RETREAT_BORDER_X
var current_map_bounds: Dictionary = {"min_x": -13.0, "max_x": 13.0, "min_z": -10.0, "max_z": 10.0}
var current_map_scene: Node3D
var pending_advance_level: bool = false

var left_units: Array = []
var right_units: Array = []

var header_label: Label
var score_label: Label
var result_label: RichTextLabel
var run_button: Button
var combat_status_label: Label
var ui_root_margin: MarginContainer

var left_hp_bar: ProgressBar
var right_hp_bar: ProgressBar
var left_skill_bar: ProgressBar
var right_skill_bar: ProgressBar

var map_pivot: Node3D
var battle_camera: Camera3D
var camera_base_position: Vector3 = Vector3(0, 13, 19)
var camera_zoom_current: float = 1.0
var camera_zoom_target: float = 1.0

# unit_positions[team_id][unit_index] = {"x": float, "z": float}
var unit_positions := {
	"left":  [{"x": -10.0, "z": -3.0}, {"x": -10.0, "z": 0.0}, {"x": -10.0, "z": 3.0}, {"x": -12.0, "z":  0.0}],
	"right": [{"x":  10.0, "z": -3.0}, {"x":  10.0, "z": 0.0}, {"x":  10.0, "z": 3.0}, {"x":  12.0, "z":  0.0}]
}
var team_rosters := {
	"left":  [
		{"character_id": "fighter_basic", "overrides": {}},
		{"character_id": "fighter_basic", "overrides": {}},
		{"character_id": "fighter_basic", "overrides": {}},
		{"character_id": "healer_basic", "overrides": {}}
	],
	"right": [
		{"character_id": "fighter_basic", "overrides": {}},
		{"character_id": "fighter_basic", "overrides": {}},
		{"character_id": "fighter_basic", "overrides": {}},
		{"character_id": "tank_basic", "overrides": {}}
	]
}
var setup_tokens: Dictionary = {"left": [], "right": []} # Array of unit dictionaries
var selected_team: String = ""
var selected_index: int = -1
var selected_units: Array = [] # Array of {"team": String, "index": int}
var hover_team: String = ""
var hover_index: int = -1
var dragging_unit: bool = false
var drag_candidate: bool = false
var drag_start_mouse: Vector2 = Vector2.ZERO
var drag_pick_offset: Vector2 = Vector2.ZERO
var drag_group_offsets: Dictionary = {} # key: "team:index" -> Vector2
var drag_plane_y: float = 0.0
var box_select_candidate: bool = false
var box_selecting: bool = false
var box_select_start_mouse: Vector2 = Vector2.ZERO
var box_select_current_mouse: Vector2 = Vector2.ZERO
var menu_syncing: bool = false
var level_selector_syncing: bool = false

var settlement_overlay: Control
var settlement_text: RichTextLabel
var settlement_continue_btn: Button
var level_selector: OptionButton
var level_badge_label: Label
var left_mission_selector: OptionButton
var right_mission_selector: OptionButton
var selection_box_rect: ColorRect

var unit_menu_panel: PanelContainer
var unit_menu_title: Label
var unit_menu_x_spin: SpinBox
var unit_menu_z_spin: SpinBox
var unit_menu_skill_damage_value: Label
var unit_menu_skill_cd_value: Label
var points_remaining: int = 0
var point_allocations: Dictionary = {}
var points_remaining_label: Label
var point_row_labels: Dictionary = {}
var point_row_val_labels: Dictionary = {}
var point_row_minus_btns: Dictionary = {}
var point_row_plus_btns: Dictionary = {}
var side_mission_configs: Dictionary = {"left": "none", "right": "none"}
var side_missions: Dictionary = {}


# ─────────────────── Bootstrap ───────────────────────────────

func _ready() -> void:
	randomize()
	_build_25d_world()
	_build_ui()
	_populate_level_selector()
	_load_level_by_index(0)
	_update_header()
	_update_live_bars()


func _process(delta: float) -> void:
	_handle_map_rotation_input(delta)
	_update_camera_zoom(delta)
	_update_unit_menu_follow()
	_update_hp_bar_sprites()
	if not battle_running:
		_update_hover_ring()
	if not battle_running:
		return
	battle_elapsed += delta
	_update_all_units(delta)
	_update_all_animations(delta)
	_update_side_missions(delta)
	_update_live_bars()
	_check_battle_finished()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_adjust_camera_zoom(-CAMERA_ZOOM_STEP)
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_adjust_camera_zoom(CAMERA_ZOOM_STEP)
			return

	if battle_running:
		return

	if _is_pointer_over_ui():
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_try_select_or_begin_drag(event.position, event.ctrl_pressed)
		else:
			if box_select_candidate or box_selecting:
				_finish_box_select()
			dragging_unit = false
			drag_candidate = false
			box_select_candidate = false
			box_selecting = false
			_set_selection_box_visible(false)
	elif event is InputEventMouseMotion:
		if box_select_candidate and not box_selecting:
			if event.position.distance_to(box_select_start_mouse) >= DRAG_START_THRESHOLD_PX:
				box_selecting = true
				box_select_current_mouse = event.position
				_update_selection_box_visual()
		if box_selecting:
			box_select_current_mouse = event.position
			_update_selection_box_visual()
			return
		if drag_candidate and not dragging_unit and selected_index >= 0:
			if event.position.distance_to(drag_start_mouse) >= DRAG_START_THRESHOLD_PX:
				dragging_unit = true
				var start_hit: Dictionary = _mouse_to_world(event.position, drag_plane_y)
				if bool(start_hit["ok"]):
					var local_hit: Vector3 = map_pivot.to_local(start_hit["pos"])
					_prepare_group_drag_offsets(local_hit)
		if dragging_unit and selected_index >= 0:
			_drag_selected_unit(event.position)
		if not _is_pointer_over_ui():
			_update_hover_state(event.position)


func _is_pointer_over_ui() -> bool:
	var hovered: Control = get_viewport().gui_get_hovered_control()
	if _is_unit_menu_passthrough_hover(hovered):
		return false
	return hovered != null


func _is_unit_menu_passthrough_hover(hovered: Control) -> bool:
	if hovered == null:
		return false
	if unit_menu_panel == null or not unit_menu_panel.visible:
		return false
	if not unit_menu_panel.is_ancestor_of(hovered) and hovered != unit_menu_panel:
		return false
	# Keep interactive widgets blocking; allow panel/label/empty layout areas to pass through.
	if hovered is Button or hovered is OptionButton or hovered is SpinBox or hovered is LineEdit:
		return false
	return true


# ─────────────────── 3D World ────────────────────────────────

func _build_25d_world() -> void:
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.4
	sun.rotation_degrees = Vector3(-56, 38, 0)
	add_child(sun)

	map_pivot = Node3D.new()
	map_pivot.name = "MapPivot"
	add_child(map_pivot)

	battle_camera = Camera3D.new()
	battle_camera.position = camera_base_position
	battle_camera.rotation_degrees = Vector3(-30, 0, 0)
	battle_camera.current = true
	add_child(battle_camera)
	camera_zoom_current = 1.0
	camera_zoom_target = 1.0


func _surface_y(world_x: float, world_z: float) -> float:
	if current_map_scene != null and is_instance_valid(current_map_scene) and current_map_scene.has_method("sample_surface_y"):
		return float(current_map_scene.call("sample_surface_y", world_x, world_z))
	return 0.0


func _refresh_map_bounds_and_retreat_edges() -> void:
	if current_map_scene != null and is_instance_valid(current_map_scene) and current_map_scene.has_method("get_world_bounds"):
		var scene_bounds: Dictionary = current_map_scene.call("get_world_bounds")
		current_map_bounds = {
			"min_x": float(scene_bounds.get("min_x", -13.0)),
			"max_x": float(scene_bounds.get("max_x", 13.0)),
			"min_z": float(scene_bounds.get("min_z", -10.0)),
			"max_z": float(scene_bounds.get("max_z", 10.0))
		}
	if current_map_scene != null and is_instance_valid(current_map_scene) and current_map_scene.has_method("get_retreat_edges"):
		var edges: Dictionary = current_map_scene.call("get_retreat_edges")
		current_retreat_left_x = float(edges.get("left_x", current_map_bounds["min_x"]))
		current_retreat_right_x = float(edges.get("right_x", current_map_bounds["max_x"]))
	else:
		current_retreat_left_x = float(current_map_bounds["min_x"])
		current_retreat_right_x = float(current_map_bounds["max_x"])
	current_retreat_border_x = max(absf(current_retreat_left_x), absf(current_retreat_right_x))


func _apply_level_retreat_edges(level: LevelDef) -> void:
	_refresh_map_bounds_and_retreat_edges()
	if level == null:
		return
	var inset: float = float(level.rules_overrides.get("retreat_edge_inset", 0.0))
	if inset <= 0.0:
		return
	current_retreat_left_x = min(current_retreat_right_x, float(current_map_bounds["min_x"]) + inset)
	current_retreat_right_x = max(current_retreat_left_x, float(current_map_bounds["max_x"]) - inset)
	current_retreat_border_x = max(absf(current_retreat_left_x), absf(current_retreat_right_x))


func _clamp_to_map_bounds(pos: Vector3) -> Vector3:
	var p: Vector3 = pos
	p.x = clamp(p.x, float(current_map_bounds.get("min_x", -13.0)), float(current_map_bounds.get("max_x", 13.0)))
	p.z = clamp(p.z, float(current_map_bounds.get("min_z", -10.0)), float(current_map_bounds.get("max_z", 10.0)))
	p.y = _surface_y(p.x, p.z) + 1.1
	return p


func _get_setup_x_range(team_id: String) -> Vector2:
	var min_x: float = float(current_map_bounds.get("min_x", -13.0))
	var max_x: float = float(current_map_bounds.get("max_x", 13.0))
	if team_id == "left":
		return Vector2(min_x, min(-1.0, max_x))
	return Vector2(max(1.0, min_x), max_x)


func _get_setup_z_range() -> Vector2:
	return Vector2(float(current_map_bounds.get("min_z", -10.0)), float(current_map_bounds.get("max_z", 10.0)))


func _handle_map_rotation_input(delta: float) -> void:
	if Input.is_key_pressed(KEY_Q):
		map_pivot.rotate_y(current_map_rotation_speed * delta)
	elif Input.is_key_pressed(KEY_E):
		map_pivot.rotate_y(-current_map_rotation_speed * delta)
	if battle_camera == null or not is_instance_valid(battle_camera):
		return
	var move2: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_A):
		move2.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		move2.x += 1.0
	if Input.is_key_pressed(KEY_W):
		move2.y += 1.0
	if Input.is_key_pressed(KEY_S):
		move2.y -= 1.0
	if move2.length() <= EPSILON:
		return
	move2 = move2.normalized()
	var cam_basis: Basis = battle_camera.global_transform.basis
	var right: Vector3 = Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
	var forward: Vector3 = Vector3(-cam_basis.z.x, 0.0, -cam_basis.z.z).normalized()
	var move3: Vector3 = (right * move2.x + forward * move2.y) * CAMERA_PAN_SPEED * delta
	camera_base_position.x += move3.x
	camera_base_position.z += move3.z
	var min_x: float = float(current_map_bounds.get("min_x", -13.0)) - CAMERA_PAN_MARGIN
	var max_x: float = float(current_map_bounds.get("max_x", 13.0)) + CAMERA_PAN_MARGIN
	var min_z: float = float(current_map_bounds.get("min_z", -10.0)) - CAMERA_PAN_MARGIN
	var max_z: float = float(current_map_bounds.get("max_z", 10.0)) + CAMERA_PAN_MARGIN
	camera_base_position.x = clamp(camera_base_position.x, min_x, max_x)
	camera_base_position.z = clamp(camera_base_position.z, min_z, max_z)


func _adjust_camera_zoom(delta_zoom: float) -> void:
	camera_zoom_target = clamp(camera_zoom_target + delta_zoom, CAMERA_ZOOM_MIN, CAMERA_ZOOM_MAX)


func _update_camera_zoom(delta: float) -> void:
	if battle_camera == null or not is_instance_valid(battle_camera):
		return
	camera_zoom_current = lerp(camera_zoom_current, camera_zoom_target, clamp(delta * CAMERA_ZOOM_LERP_SPEED, 0.0, 1.0))
	battle_camera.position = camera_base_position * camera_zoom_current


func _get_team_size(team_id: String) -> int:
	return int(team_rosters.get(team_id, []).size())


func _populate_level_selector() -> void:
	if level_selector == null or levels_db == null:
		return
	level_selector_syncing = true
	level_selector.clear()
	for i in range(levels_db.levels.size()):
		var level: LevelDef = levels_db.levels[i]
		if level == null:
			continue
		level_selector.add_item("%02d. %s" % [i + 1, level.display_name], i)
	level_selector.select(current_level_index)
	level_selector_syncing = false
	_populate_side_mission_selectors()


func _populate_side_mission_selectors() -> void:
	if left_mission_selector == null or right_mission_selector == null:
		return
	for selector in [left_mission_selector, right_mission_selector]:
		selector.clear()
		for i in range(SIDE_MISSION_OPTIONS.size()):
			var option: Dictionary = SIDE_MISSION_OPTIONS[i]
			selector.add_item(String(option.get("label", "")), i)
	_set_side_mission_selector_value("left", String(side_mission_configs.get("left", "none")))
	_set_side_mission_selector_value("right", String(side_mission_configs.get("right", "none")))


func _set_side_mission_selector_value(team_id: String, mission_id: String) -> void:
	var selector: OptionButton = left_mission_selector if team_id == "left" else right_mission_selector
	if selector == null:
		return
	var safe_id: String = _sanitize_side_mission_id(mission_id)
	for i in range(SIDE_MISSION_OPTIONS.size()):
		if String(SIDE_MISSION_OPTIONS[i].get("id", "none")) == safe_id:
			selector.select(i)
			return
	selector.select(0)


func _sanitize_side_mission_id(mission_id: String) -> String:
	for option in SIDE_MISSION_OPTIONS:
		if String(option.get("id", "none")) == mission_id:
			return mission_id
	return "none"


func _get_side_mission_label(mission_id: String) -> String:
	for option in SIDE_MISSION_OPTIONS:
		if String(option.get("id", "none")) == mission_id:
			return String(option.get("label", "無支線"))
	return "無支線"


func _apply_level_side_mission_defaults(level: LevelDef) -> void:
	var left_default: String = "none"
	var right_default: String = "none"
	if level != null:
		left_default = _sanitize_side_mission_id(String(level.meta.get("left_side_mission", "none")))
		right_default = _sanitize_side_mission_id(String(level.meta.get("right_side_mission", "none")))
	side_mission_configs["left"] = left_default
	side_mission_configs["right"] = right_default
	_populate_side_mission_selectors()


func _on_left_side_mission_selected(index: int) -> void:
	_on_side_mission_selected("left", index)


func _on_right_side_mission_selected(index: int) -> void:
	_on_side_mission_selected("right", index)


func _on_side_mission_selected(team_id: String, index: int) -> void:
	if battle_running:
		return
	if index < 0 or index >= SIDE_MISSION_OPTIONS.size():
		return
	var option: Dictionary = SIDE_MISSION_OPTIONS[index]
	side_mission_configs[team_id] = String(option.get("id", "none"))
	_show_current_level_message()


func _load_level_by_index(index: int) -> void:
	if levels_db == null or levels_db.levels.is_empty():
		return
	var safe_index: int = clamp(index, 0, levels_db.levels.size() - 1)
	current_level_index = safe_index
	current_level = levels_db.levels[safe_index]
	current_round_time_limit = current_level.round_time_limit if current_level.round_time_limit > 0.0 else ROUND_TIME_LIMIT
	current_map_rotation_speed = current_level.map_rotation_speed if current_level.map_rotation_speed > 0.0 else MAP_ROTATION_SPEED
	pending_advance_level = false
	if settlement_overlay != null:
		settlement_overlay.visible = false
	_clear_team(left_units)
	_clear_team(right_units)
	_clear_setup_units()
	_load_level_map(current_level)
	_apply_level_retreat_edges(current_level)
	_apply_level_team_setup(current_level)
	_apply_level_side_mission_defaults(current_level)
	_reset_side_missions_runtime()
	point_allocations = {}
	points_remaining = TOTAL_BALANCE_POINTS
	_spawn_setup_units()
	_set_menu_visible(true)
	if level_selector != null:
		level_selector_syncing = true
		level_selector.select(current_level_index)
		level_selector_syncing = false
	combat_status_label.text = "待機中 - %s" % current_level.display_name
	_show_current_level_message()
	_update_header()
	_update_live_bars()
	_update_points_ui()


func _load_level_map(level: LevelDef) -> void:
	if current_map_scene != null and is_instance_valid(current_map_scene):
		current_map_scene.queue_free()
		current_map_scene = null
	map_pivot.rotation = Vector3.ZERO
	var scene_to_load: PackedScene = level.map_scene if level != null and level.map_scene != null else fallback_map_scene
	current_map_scene = scene_to_load.instantiate() as Node3D
	current_map_scene.name = "LevelMap"
	map_pivot.add_child(current_map_scene)
	_refresh_map_bounds_and_retreat_edges()


func _apply_level_team_setup(level: LevelDef) -> void:
	var left_data: Dictionary = _build_level_team_data(level.left_team)
	var right_data: Dictionary = _build_level_team_data(level.right_team)
	team_rosters = {
		"left": left_data["roster"],
		"right": right_data["roster"]
	}
	unit_positions = {
		"left": left_data["positions"],
		"right": right_data["positions"]
	}


func _get_level_team_setup(team_id: String) -> TeamSetupDef:
	if current_level == null:
		return null
	return current_level.left_team if team_id == "left" else current_level.right_team


func _build_level_team_data(team_setup: TeamSetupDef) -> Dictionary:
	var roster: Array = []
	var positions: Array = []
	if team_setup == null:
		return {"roster": roster, "positions": positions}
	for placement in team_setup.units:
		if placement == null:
			continue
		roster.append({
			"character_id": String(placement.character_id),
			"overrides": placement.overrides.duplicate(true)
		})
		positions.append({
			"x": placement.position.x,
			"z": placement.position.y
		})
	return {"roster": roster, "positions": positions}


func _show_current_level_message() -> void:
	if current_level == null:
		return
	_show_message("[b]%s[/b]\n%s\n左方 %d 名，右方 %d 名。\n用 Q / E 旋轉視角、滑鼠滾輪拉近拉遠；滑鼠點擊角色可開啟個別選單，並可拖曳調整站位。" % [
		current_level.display_name,
		current_level.description,
		_get_team_size("left"),
		_get_team_size("right")
	])
	if result_label != null:
		result_label.append_text("\n\n支線（左/右）: %s / %s" % [_get_side_mission_label(String(side_mission_configs.get("left", "none"))), _get_side_mission_label(String(side_mission_configs.get("right", "none")))])


func _has_next_level() -> bool:
	return levels_db != null and current_level_index + 1 < levels_db.levels.size()


func _on_level_selected(index: int) -> void:
	if level_selector_syncing or battle_running or index == current_level_index:
		return
	_load_level_by_index(index)


func _get_team_slot_entry(team_id: String, unit_index: int) -> Dictionary:
	return team_rosters[team_id][unit_index]


func _get_team_slot_stats(team_id: String, unit_index: int) -> Dictionary:
	var entry: Dictionary = _get_team_slot_entry(team_id, unit_index)
	var character_id: StringName = StringName(String(entry.get("character_id", "")))
	var overrides: Dictionary = entry.get("overrides", {})
	return character_db.build_unit_stats(character_id, overrides)


func _get_base_team_slot_stats(team_id: String, unit_index: int) -> Dictionary:
	var team_setup: TeamSetupDef = _get_level_team_setup(team_id)
	if team_setup == null or unit_index < 0 or unit_index >= team_setup.units.size():
		return _get_team_slot_stats(team_id, unit_index)
	var placement: UnitPlacementDef = team_setup.units[unit_index]
	if placement == null:
		return _get_team_slot_stats(team_id, unit_index)
	return character_db.build_unit_stats(placement.character_id, placement.overrides)


func _set_team_slot_override(team_id: String, unit_index: int, key: String, value: Variant) -> void:
	var entry: Dictionary = _get_team_slot_entry(team_id, unit_index)
	var overrides: Dictionary = entry.get("overrides", {}).duplicate(true)
	overrides[key] = value
	entry["overrides"] = overrides
	team_rosters[team_id][unit_index] = entry


func _set_team_same_role_override(team_id: String, source_index: int, key: String, value: Variant) -> void:
	var source_stats: Dictionary = _get_team_slot_stats(team_id, source_index)
	var source_group: String = _get_stat_sync_group_key(source_stats)
	for i in range(_get_team_size(team_id)):
		var stats: Dictionary = _get_team_slot_stats(team_id, i)
		if _get_stat_sync_group_key(stats) != source_group:
			continue
		_set_team_slot_override(team_id, i, key, value)


func _get_stat_sync_group_key(stats: Dictionary) -> String:
	var character_id: String = String(stats.get("character_id", ""))
	if character_id != "":
		return character_id
	return String(stats.get("role", "fighter"))


func _apply_slot_stats(team_id: String, unit_index: int, stats: Dictionary) -> void:
	for key in SLOT_OVERRIDE_KEYS:
		if not stats.has(key):
			continue
		_set_team_slot_override(team_id, unit_index, key, stats[key])


# ─────────────────── Unit Spawning ───────────────────────────

func _spawn_team(team_id: String) -> Array:
	var units: Array = []

	for i in range(_get_team_size(team_id)):
		var pos_data: Dictionary = unit_positions[team_id][i]
		var stats: Dictionary = _get_team_slot_stats(team_id, i)
		var wx: float = float(pos_data["x"])
		var wz: float = float(pos_data["z"])
		var wy: float = _surface_y(wx, wz) + 1.1
		var color: Color = _unit_color(team_id, stats)
		var unit := _create_unit_visual(color, Vector3(wx, wy, wz))
		var is_hero: bool = _is_hero_stats(stats)
		unit["character_id"] = String(stats.get("character_id", ""))
		unit["display_name"] = String(stats.get("display_name", ""))
		unit["skill_id"] = String(stats.get("skill_id", ""))
		# Load skill parameters if available
		var skill_id: StringName = StringName(unit["skill_id"])
		if skill_id != &"":
			var char_def: CharacterDef = character_db.get_character(StringName(stats.get("character_id", "")))
			if char_def != null and char_def.skill != null:
				var skill_params: Dictionary = char_def.skill.params
				unit["_skill_params_duration"] = skill_params.get("duration", 5.0)
				unit["_skill_params_atk_mult"] = skill_params.get("atk_multiplier", 1.0)
				unit["_skill_params_spd_mult"] = skill_params.get("spd_multiplier", 1.0)
				unit["_skill_params_drain_per_sec"] = skill_params.get("drain_per_sec", 0.0)
				unit["_skill_params_lifesteal"] = skill_params.get("lifesteal_ratio", 0.0)
		unit["max_hp"]       = float(stats["hp"])
		unit["hp"]           = float(stats["hp"])
		unit["atk"]          = float(stats["atk"])
		var base_def: float = float(stats["def"])
		if is_hero:
			base_def += HERO_DEFENSE_BONUS
		unit["def"]          = base_def
		unit["def_base"]     = base_def
		unit["spd"]          = max(float(stats["spd"]), 0.2)
		var col_radius: float = float(stats.get("collision_radius", 0.75))
		if is_hero:
			col_radius *= HERO_COLLISION_RADIUS_SCALE
		unit["collision_radius"] = col_radius
		unit["index"]        = i
		unit["role"]         = String(stats.get("role", "fighter"))
		unit["skill_multiplier"] = float(stats.get("skill_multiplier", SKILL_MULTIPLIER))
		unit["skill_hits"] = max(1, int(stats.get("skill_hits", 5)))
		unit["hits_since_skill"] = 0
		unit["mana"]         = 0.0
		unit["attack_timer"] = 1.0 / max(float(stats["spd"]), 0.2)
		unit["alive"]        = true
		unit["state"]        = "MOVING"
		unit["team"]         = team_id
		unit["taunting"]     = false
		unit["taunt_timer"]  = 0.0
		unit["normal_count"] = 0
		unit["skill_count"]  = 0
		unit["phase"]        = 1
		unit["max_hp2"]      = float(stats["hp"]) * HP2_RATIO
		unit["hp2"]          = 0.0
		unit["retreat_hit_count"] = 0
		unit["stun_timer"]   = 0.0
		unit["escaped"]      = false
		if is_hero:
			var sprite: Sprite3D = unit.get("sprite", null)
			if sprite != null and is_instance_valid(sprite):
				sprite.scale = Vector3.ONE * HERO_VISUAL_SCALE
		_set_collision_ring_radius(unit.get("collision_ring", null), float(unit["collision_radius"]))
		unit["root"].position = _resolve_unit_overlap(unit["root"].position, unit["collision_radius"], units, unit["root"])
		units.append(unit)

	return units


func _create_unit_visual(color: Color, start_pos: Vector3) -> Dictionary:
	var root := Node3D.new()
	root.position = start_pos
	map_pivot.add_child(root)

	var sprite := Sprite3D.new()
	sprite.texture = _make_fighter_texture(color)
	sprite.pixel_size = 0.018
	sprite.centered = true
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(sprite)

	var aura := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.46
	cyl.bottom_radius = 0.72
	cyl.height = 0.07
	aura.mesh = cyl
	aura.position = Vector3(0, -0.95, 0)
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(color.r, color.g, color.b, 0.0)
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amat.shading_mode  = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura.material_override = amat
	root.add_child(aura)

	# World-space HP bar rendered via SubViewport -> Sprite3D
	var hp_bar_data: Dictionary = _create_hp_bar_sprite(color)
	var hp_bar_sprite: Sprite3D = hp_bar_data["sprite"]
	hp_bar_sprite.position = Vector3(0, 1.45, 0)
	hp_bar_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hp_bar_sprite.pixel_size = 0.012
	root.add_child(hp_bar_sprite)
	var collision_ring := _create_collision_ring_mesh(color, 0.75, COLLISION_RING_ALPHA)
	root.add_child(collision_ring)

	return {
		"root": root, "sprite": sprite, "aura": aura,
		"collision_ring": collision_ring,
		"hp_bar_sprite": hp_bar_sprite,
		"hp_bar_viewport": hp_bar_data["viewport"],
		"hp_bar_fill": hp_bar_data["fill"],
		"character_id": "", "display_name": "", "skill_id": "",
		"base_color": color,
		"attack_anim": 0.0, "hit_anim": 0.0, "cast_anim": 0.0,
		"max_hp": 0.0, "hp": 0.0, "atk": 0.0, "def": 0.0, "def_base": 0.0,
		"spd": 1.0, "skill_multiplier": SKILL_MULTIPLIER, "skill_hits": 5,
		"role": "fighter", "taunting": false, "taunt_timer": 0.0,
		"hits_since_skill": 0, "mana": 0.0, "attack_timer": 0.0,
		"alive": false, "state": "DEAD", "team": "",
		"normal_count": 0, "skill_count": 0,
		"phase": 1, "max_hp2": 0.0, "hp2": 0.0,
		"retreat_hit_count": 0, "stun_timer": 0.0, "escaped": false,
		"mission_carrier": false,
		"drain_timer": 0.0, "drain_per_sec": 0.0,
		"atk_multiplier": 1.0, "spd_multiplier": 1.0, "lifesteal_ratio": 0.0,
		"_skill_params_duration": 5.0, "_skill_params_atk_mult": 1.0, "_skill_params_spd_mult": 1.0,
		"_skill_params_drain_per_sec": 0.0, "_skill_params_lifesteal": 0.0,
	}


func _create_collision_ring_mesh(color: Color, radius: float, alpha: float) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.03
	ring.mesh = cyl
	ring.position = Vector3(0, -1.02, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	return ring


func _set_collision_ring_radius(ring: MeshInstance3D, radius: float) -> void:
	if ring == null or not is_instance_valid(ring):
		return
	var cyl: CylinderMesh = ring.mesh as CylinderMesh
	if cyl == null:
		return
	cyl.top_radius = radius
	cyl.bottom_radius = radius


func _spawn_skill_ground_circle(center: Vector3, radius: float, color: Color, duration: float = 0.6) -> void:
	if map_pivot == null or not is_instance_valid(map_pivot):
		return
	if radius <= EPSILON:
		return
	var ring := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.04
	ring.mesh = cyl
	var y: float = _surface_y(center.x, center.z) + 0.03
	ring.position = Vector3(center.x, y, center.z)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	map_pivot.add_child(ring)
	var tw: Tween = create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, max(0.1, duration))
	tw.tween_callback(Callable(ring, "queue_free"))


func _create_hp_bar_sprite(team_color: Color) -> Dictionary:
	var vp := SubViewport.new()
	vp.size = Vector2i(128, 18)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	map_pivot.add_child(vp)

	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.1, 0.1, 0.72)
	bg.size = Vector2(128, 18)
	vp.add_child(bg)

	var bar := ColorRect.new()
	bar.color = team_color
	bar.position = Vector2(2, 2)
	bar.size = Vector2(124, 14)
	vp.add_child(bar)

	var sprite := Sprite3D.new()
	sprite.texture = vp.get_texture()
	sprite.centered = true
	return {
		"sprite": sprite,
		"viewport": vp,
		"fill": bar,
	}


func _make_fighter_texture(color: Color) -> Texture2D:
	var image := Image.create(80, 120, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	for py in range(120):
		for px in range(80):
			var nx: float = abs(float(px - 40)) / 40.0
			if py < 28 and nx < 0.46:
				image.set_pixel(px, py, Color(0.96, 0.92, 0.86, 1.0))
			elif py >= 28 and py < 110 and nx < 0.88 - float(py - 28) * 0.004:
				image.set_pixel(px, py, color)
	return ImageTexture.create_from_image(image)


func _clear_team(units: Array) -> void:
	for unit in units:
		var root: Node3D = unit["root"]
		var vp: SubViewport = unit.get("hp_bar_viewport", null)
		if vp != null and is_instance_valid(vp):
			vp.queue_free()
		root.queue_free()
	units.clear()


func _update_hp_bar_sprites() -> void:
	for unit in left_units:
		_sync_hp_bar(unit)
	for unit in right_units:
		_sync_hp_bar(unit)


func _sync_hp_bar(unit: Dictionary) -> void:
	var bar: ColorRect = unit.get("hp_bar_fill", null)
	if bar == null or not is_instance_valid(bar):
		return
	var ratio: float = 0.0
	var phase: int = int(unit.get("phase", 1))
	if phase == 1:
		var max_hp: float = float(unit.get("max_hp", 1.0))
		if max_hp > 0.0:
			ratio = clamp(float(unit.get("hp", 0.0)) / max_hp, 0.0, 1.0)
		bar.color = Color(unit.get("base_color", Color.WHITE))
	else:
		var max_hp2: float = float(unit.get("max_hp2", 1.0))
		if max_hp2 > 0.0:
			ratio = clamp(float(unit.get("hp2", 0.0)) / max_hp2, 0.0, 1.0)
		bar.color = Color(1.0, 0.55, 0.1)
	bar.size = Vector2(124.0 * ratio, 14.0)


# ─────────────────── Combat Loop ─────────────────────────────

func _update_all_units(delta: float) -> void:
	for unit in left_units:
		if bool(unit["alive"]):
			_tick_taunt(unit, delta)
			_tick_stun(unit, delta)
			if float(unit.get("stun_timer", 0.0)) > 0.0:
				continue
			_update_unit(unit, right_units, delta)
	for unit in right_units:
		if bool(unit["alive"]):
			_tick_taunt(unit, delta)
			_tick_stun(unit, delta)
			if float(unit.get("stun_timer", 0.0)) > 0.0:
				continue
			_update_unit(unit, left_units, delta)
	_resolve_battle_overlaps()


func _update_unit(unit: Dictionary, enemies: Array, delta: float) -> void:
	# Update drain timer and deal damage if active
	var drain_timer: float = float(unit.get("drain_timer", 0.0))
	if drain_timer > 0.0:
		drain_timer -= delta
		unit["drain_timer"] = drain_timer
		var drain_per_sec: float = float(unit.get("drain_per_sec", 0.0))
		if drain_per_sec > 0.0:
			var damage_this_frame: float = drain_per_sec * delta
			unit["hp"] = max(0.0, float(unit["hp"]) - damage_this_frame)
			if float(unit["hp"]) <= EPSILON:
				unit["alive"] = false
	
	if int(unit.get("phase", 1)) == 2:
		_update_retreat(unit, delta)
		return

	if _try_update_focus_enemy_flag_carrier(unit, enemies, delta):
		return

	if _update_side_mission_unit_action(unit, enemies, delta):
		return

	if String(unit.get("role", "fighter")) == "healer":
		var allies: Array = left_units if String(unit["team"]) == "left" else right_units
		_update_healer(unit, allies, delta)
		return

	if String(unit.get("role", "fighter")) == "archer":
		_update_archer(unit, enemies, delta)
		return

	var target: Dictionary = _find_attack_target(unit, enemies)
	if target.is_empty():
		return

	var attack_range: float = _get_unit_attack_range(unit)
	var attack_anchor: Vector3 = _get_attack_approach_point(unit, target, attack_range)
	var dist_to_attack: float = _distance_between_unit_edges(unit, target)

	if dist_to_attack > attack_range:
		unit["state"] = "MOVING"
		_move_toward(unit, target, attack_anchor, enemies, delta)
	else:
		unit["state"] = "ATTACKING"
		unit["attack_timer"] = float(unit["attack_timer"]) - delta
		if float(unit["attack_timer"]) <= EPSILON:
			var enemy_team: Array = right_units if String(unit["team"]) == "left" else left_units
			_do_basic_attack(unit, target, enemy_team)
			unit["attack_timer"] = 1.0 / max(float(unit["spd"]), 0.2)


func _move_toward(unit: Dictionary, target: Dictionary, desired_point: Vector3, enemies: Array, delta: float) -> void:
	var root: Node3D = unit["root"]
	var move_speed: float = MOVE_BASE_SPEED + float(unit["spd"]) * 0.22
	var direction: Vector3 = _build_steering_direction(unit, target, desired_point, enemies)
	if direction.length() <= EPSILON:
		return
	var new_pos: Vector3 = root.position + direction * move_speed * delta
	new_pos.y = _surface_y(new_pos.x, new_pos.z) + 1.1
	root.position = _clamp_to_map_bounds(_resolve_unit_overlap(new_pos, float(unit.get("collision_radius", 0.75)), _get_all_battle_units(), root))

	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z).normalized()
	if flat.length() > 0.01:
		root.look_at(root.position + flat, Vector3.UP)


func _build_steering_direction(unit: Dictionary, target: Dictionary, desired_point: Vector3, enemies: Array) -> Vector3:
	var root: Node3D = unit["root"]
	var to_goal: Vector3 = desired_point - root.position
	var primary: Vector3 = Vector3(to_goal.x, 0.0, to_goal.z)
	if primary.length() <= EPSILON:
		return Vector3.ZERO
	var goal_dist: float = primary.length()
	primary = primary.normalized()
	var avoidance: Vector3 = _compute_avoidance_vector(unit, target, enemies)
	var avoid_weight: float = _get_role_avoidance_weight(unit)
	# For melee units, strongly reduce side-push near engagement to avoid orbiting.
	var role: String = String(unit.get("role", "fighter"))
	if role == "fighter" or role == "tank":
		var melee_range: float = _get_unit_attack_range(unit)
		var near_start: float = melee_range * 1.55
		var near_end: float = melee_range * 0.95
		if goal_dist <= near_start:
			var t: float = 0.0
			if near_start - near_end > EPSILON:
				t = clamp((goal_dist - near_end) / (near_start - near_end), 0.0, 1.0)
			# Keep a small residual avoidance to prevent hard clipping.
			avoid_weight *= max(0.12, t)
	var blended: Vector3 = primary + avoidance * avoid_weight
	if blended.length() <= EPSILON:
		return primary
	return Vector3(blended.x, 0.0, blended.z).normalized()


func _compute_avoidance_vector(unit: Dictionary, target: Dictionary, enemies: Array) -> Vector3:
	var root: Node3D = unit["root"]
	var unit_radius: float = float(unit.get("collision_radius", 0.75))
	var avoid: Vector3 = Vector3.ZERO
	var obstacle_lookahead: float = _get_role_avoidance_lookahead(unit)
	for other in _get_all_battle_units():
		if other == unit or not bool(other.get("alive", false)):
			continue
		if other == target:
			continue
		var other_root: Node3D = other["root"]
		var delta_pos: Vector3 = root.position - other_root.position
		var flat_delta: Vector2 = Vector2(delta_pos.x, delta_pos.z)
		var combined_radius: float = unit_radius + float(other.get("collision_radius", 0.75))
		var lookahead: float = combined_radius + obstacle_lookahead
		var dist: float = flat_delta.length()
		if dist <= EPSILON or dist >= lookahead:
			continue
		var push_strength: float = (lookahead - dist) / lookahead
		var normal2: Vector2 = flat_delta / dist
		avoid += Vector3(normal2.x, 0.0, normal2.y) * push_strength
	for obstacle in _get_map_obstacles():
		var ox: float = float(obstacle.get("x", 0.0))
		var oz: float = float(obstacle.get("z", 0.0))
		var rr: float = unit_radius + float(obstacle.get("radius", 0.0))
		var to_obstacle: Vector2 = Vector2(root.position.x - ox, root.position.z - oz)
		var lookahead: float = rr + obstacle_lookahead
		var dist_ob: float = to_obstacle.length()
		if dist_ob <= EPSILON or dist_ob >= lookahead:
			continue
		var push_ob: float = (lookahead - dist_ob) / lookahead
		var normal_ob: Vector2 = to_obstacle / dist_ob
		avoid += Vector3(normal_ob.x, 0.0, normal_ob.y) * push_ob * 1.25
	return avoid


func _get_attack_approach_point(unit: Dictionary, target: Dictionary, range_value: float = ATTACK_RANGE) -> Vector3:
	var root: Node3D = unit["root"]
	var target_root: Node3D = target["root"]
	var attacker_radius: float = float(unit.get("collision_radius", 0.75))
	var target_radius: float = float(target.get("collision_radius", 0.75))
	var toward_target: Vector3 = target_root.position - root.position
	var flat_forward: Vector3 = Vector3(toward_target.x, 0.0, toward_target.z)
	if flat_forward.length() <= EPSILON:
		flat_forward = Vector3(1.0 if String(unit.get("team", "left")) == "left" else -1.0, 0.0, 0.0)
	else:
		flat_forward = flat_forward.normalized()
	var lateral: Vector3 = Vector3(-flat_forward.z, 0.0, flat_forward.x)
	var slot_count: int = _get_role_slot_count(unit)
	var slot_index: int = _get_engagement_slot_index(unit, target, slot_count)
	var row: int = slot_index / 2
	var side: float = -1.0 if slot_index % 2 == 0 else 1.0
	var front_offset: float = max(range_value * 0.75, attacker_radius + target_radius + _get_role_slot_forward_bias(unit) + float(row) * 0.16)
	var lateral_offset: float = side * float(row + 1) * _get_role_slot_lateral_step(unit) * max(attacker_radius, 0.55)
	var point: Vector3 = target_root.position - flat_forward * front_offset + lateral * lateral_offset
	point.y = _surface_y(point.x, point.z) + 1.1
	return point


func _get_engagement_slot_index(unit: Dictionary, target: Dictionary, slot_count: int) -> int:
	if slot_count <= 1:
		return 0
	var base_index: int = int(unit.get("index", 0))
	var target_index: int = int(target.get("index", 0))
	if String(unit.get("team", "left")) == "right":
		base_index += 1
	base_index += target_index * 3
	return posmod(base_index, slot_count)


func _get_role_avoidance_weight(unit: Dictionary) -> float:
	var role: String = String(unit.get("role", "fighter"))
	return float(ROLE_AVOIDANCE_WEIGHT.get(role, 0.95))


func _get_role_avoidance_lookahead(unit: Dictionary) -> float:
	var role: String = String(unit.get("role", "fighter"))
	return float(ROLE_AVOIDANCE_LOOKAHEAD.get(role, 2.1))


func _get_role_slot_count(unit: Dictionary) -> int:
	var role: String = String(unit.get("role", "fighter"))
	return int(ROLE_SLOT_COUNT.get(role, 10))


func _get_role_slot_lateral_step(unit: Dictionary) -> float:
	var role: String = String(unit.get("role", "fighter"))
	return float(ROLE_SLOT_LATERAL_STEP.get(role, 1.05))


func _get_role_slot_forward_bias(unit: Dictionary) -> float:
	var role: String = String(unit.get("role", "fighter"))
	return float(ROLE_SLOT_FORWARD_BIAS.get(role, 0.12))


func _nearest_alive(unit: Dictionary, enemies: Array) -> Dictionary:
	var best: Dictionary = {}
	var min_dist: float = 99999.0
	var unit_root: Node3D = unit["root"]
	for enemy in enemies:
		if not bool(enemy["alive"]):
			continue
		var e_root: Node3D = enemy["root"]
		var d: float = unit_root.position.distance_to(e_root.position)
		if d < min_dist:
			min_dist = d
			best = enemy
	return best


func _distance_between_unit_edges(unit: Dictionary, target: Dictionary) -> float:
	var root: Node3D = unit.get("root", null)
	var target_root: Node3D = target.get("root", null)
	if root == null or not is_instance_valid(root) or target_root == null or not is_instance_valid(target_root):
		return 99999.0
	var center_dist: float = root.position.distance_to(target_root.position)
	var self_radius: float = float(unit.get("collision_radius", 0.75))
	var target_radius: float = float(target.get("collision_radius", 0.75))
	return max(0.0, center_dist - self_radius - target_radius)


func _alive_enemies_in_range(unit: Dictionary, enemies: Array, max_range: float) -> Array:
	var found: Array = []
	var unit_root: Node3D = unit["root"]
	for enemy in enemies:
		if not bool(enemy["alive"]):
			continue
		var e_root: Node3D = enemy["root"]
		if unit_root.position.distance_to(e_root.position) <= max_range:
			found.append(enemy)
	return found


func _get_all_battle_units() -> Array:
	var all_units: Array = []
	all_units.append_array(left_units)
	all_units.append_array(right_units)
	return all_units


func _get_all_setup_tokens() -> Array:
	var all_tokens: Array = []
	all_tokens.append_array(setup_tokens.get("left", []))
	all_tokens.append_array(setup_tokens.get("right", []))
	return all_tokens


func _get_map_obstacles() -> Array:
	if current_map_scene == null or not is_instance_valid(current_map_scene):
		return []
	if current_map_scene.has_method("get_obstacle_data"):
		return current_map_scene.call("get_obstacle_data")
	return []


func _resolve_unit_overlap(desired_pos: Vector3, collision_radius: float, others: Array, self_root: Node3D) -> Vector3:
	var resolved: Vector3 = desired_pos
	for _i in range(4):
		var adjusted: bool = false
		for other in others:
			var other_root: Node3D = other.get("root", null)
			if other_root == null or not is_instance_valid(other_root) or other_root == self_root:
				continue
			if other.has("alive") and not bool(other.get("alive", true)):
				continue
			var delta2: Vector2 = Vector2(resolved.x - other_root.position.x, resolved.z - other_root.position.z)
			var min_dist: float = collision_radius + float(other.get("collision_radius", 0.75))
			var dist: float = delta2.length()
			if dist >= min_dist:
				continue
			var normal: Vector2 = Vector2.RIGHT
			if dist > EPSILON:
				normal = delta2 / dist
			elif resolved.x < other_root.position.x:
				normal = Vector2(-1.0, 0.0)
			var push: float = min_dist - dist
			resolved.x += normal.x * push
			resolved.z += normal.y * push
			resolved.y = _surface_y(resolved.x, resolved.z) + 1.1
			adjusted = true
		for obstacle in _get_map_obstacles():
			var ox: float = float(obstacle.get("x", 0.0))
			var oz: float = float(obstacle.get("z", 0.0))
			var min_dist_ob: float = collision_radius + float(obstacle.get("radius", 0.0))
			var to_obstacle: Vector2 = Vector2(resolved.x - ox, resolved.z - oz)
			var dist_ob: float = to_obstacle.length()
			if dist_ob >= min_dist_ob:
				continue
			var normal_ob: Vector2 = Vector2.RIGHT
			if dist_ob > EPSILON:
				normal_ob = to_obstacle / dist_ob
			elif resolved.x < ox:
				normal_ob = Vector2(-1.0, 0.0)
			var push_ob: float = min_dist_ob - dist_ob
			resolved.x += normal_ob.x * push_ob
			resolved.z += normal_ob.y * push_ob
			resolved.y = _surface_y(resolved.x, resolved.z) + 1.1
			adjusted = true
		if not adjusted:
			break
	return _clamp_to_map_bounds(resolved)


func _resolve_battle_overlaps() -> void:
	var all_units: Array = _get_all_battle_units()
	for unit in all_units:
		if not bool(unit.get("alive", false)):
			continue
		var root: Node3D = unit["root"]
		root.position = _clamp_to_map_bounds(_resolve_unit_overlap(root.position, float(unit.get("collision_radius", 0.75)), all_units, root))


func _do_basic_attack(attacker: Dictionary, target: Dictionary, all_enemies: Array) -> void:
	var atk_mult: float = float(attacker.get("atk_multiplier", 1.0))
	var base_atk: float = float(attacker["atk"])
	var effective_atk: float = base_atk * atk_mult
	var dmg: float = max(1.0, effective_atk - float(target["def"]))
	_deal_damage(attacker, target, dmg, false)
	
	# Lifesteal: regain part of damage dealt
	var lifesteal_ratio: float = float(attacker.get("lifesteal_ratio", 0.0))
	if lifesteal_ratio > 0.0:
		var heal_amount: float = dmg * lifesteal_ratio
		var max_hp: float = float(attacker["max_hp"])
		attacker["hp"] = min(max_hp, float(attacker["hp"]) + heal_amount)

	var need_hits: int = max(1, int(attacker["skill_hits"]))
	attacker["hits_since_skill"] = int(attacker["hits_since_skill"]) + 1
	attacker["mana"] = min(
		MANA_MAX,
		(float(attacker["hits_since_skill"]) / float(need_hits)) * MANA_MAX
	)
	attacker["normal_count"] = int(attacker["normal_count"]) + 1

	_trigger_attack_anim(attacker)
	_push_feed("%.1fs [%s] 普攻造成 %.0f 傷害" % [battle_elapsed, attacker["team"], dmg])

	if int(attacker["hits_since_skill"]) >= need_hits:
		attacker["hits_since_skill"] = 0
		attacker["mana"] = 0.0
		_cast_skill(attacker, all_enemies)


func _cast_skill(attacker: Dictionary, enemies: Array) -> void:
	if String(attacker.get("skill_id", "")) == "vampiric_drain":
		_cast_skill_vampiric(attacker)
		return
	if String(attacker.get("role", "fighter")) == "tank":
		_cast_skill_tank(attacker, enemies)
		return
	if String(attacker.get("role", "fighter")) == "archer":
		_cast_skill_archer(attacker, enemies)
		return
	if String(attacker.get("role", "fighter")) == "fighter" or String(attacker.get("skill_id", "")) == "combo_slash":
		_cast_skill_fighter(attacker, enemies)
		return

	var target: Dictionary = _nearest_alive(attacker, enemies)
	if target.is_empty():
		return
	var skill_mult: float = float(attacker.get("skill_multiplier", SKILL_MULTIPLIER))
	var dmg: float = max(1.0, float(attacker["atk"]) * skill_mult - float(target["def"]) * SKILL_DEF_RATIO)
	_deal_damage(attacker, target, dmg, true)
	attacker["skill_count"] = int(attacker["skill_count"]) + 1
	_trigger_cast_anim(attacker)
	_push_feed("%.1fs [%s] 技能命中 1 名敵人，造成 %.0f 傷害" % [battle_elapsed, attacker["team"], dmg])


func _cast_skill_fighter(attacker: Dictionary, enemies: Array) -> void:
	var nearby_enemies: Array = _alive_enemies_in_range(attacker, enemies, ATTACK_RANGE)
	if nearby_enemies.is_empty():
		nearby_enemies = enemies.filter(func(enemy: Dictionary) -> bool: return bool(enemy["alive"]))
	if nearby_enemies.is_empty():
		return
	var target: Dictionary = nearby_enemies[randi() % nearby_enemies.size()]
	var skill_mult: float = float(attacker.get("skill_multiplier", 1.5))
	var dmg: float = max(1.0, float(attacker["atk"]) * skill_mult - float(target["def"]) * SKILL_DEF_RATIO)
	_deal_damage(attacker, target, dmg, true)
	attacker["skill_count"] = int(attacker["skill_count"]) + 1
	_trigger_cast_anim(attacker)
	_push_feed("%.1fs [%s] 連斬隨機命中周遭 1 名敵人，造成 %.0f 傷害" % [battle_elapsed, attacker["team"], dmg])


func _cast_skill_vampiric(attacker: Dictionary) -> void:
	var duration: float = float(attacker.get("_skill_params_duration", 5.0))
	var atk_mult: float = float(attacker.get("_skill_params_atk_mult", 1.4))
	var spd_mult: float = float(attacker.get("_skill_params_spd_mult", 1.3))
	var drain_per_sec: float = float(attacker.get("_skill_params_drain_per_sec", 3.0))
	var lifesteal: float = float(attacker.get("_skill_params_lifesteal", 0.35))
	attacker["drain_timer"] = duration
	attacker["atk_multiplier"] = atk_mult
	attacker["spd_multiplier"] = spd_mult
	attacker["drain_per_sec"] = drain_per_sec
	attacker["lifesteal_ratio"] = lifesteal
	attacker["skill_count"] = int(attacker["skill_count"]) + 1
	var attacker_root: Node3D = attacker.get("root", null)
	if attacker_root != null and is_instance_valid(attacker_root):
		_spawn_skill_ground_circle(attacker_root.position, ATTACK_RANGE * 1.05, Color(0.75, 0.35, 0.92, 0.60), 0.75)
	_trigger_cast_anim(attacker)
	_push_feed("%.1fs [%s] 發動吸血技能！攻擊力和攻速提升，但緩慢流失生命值" % [battle_elapsed, attacker["team"]])


func _update_archer(unit: Dictionary, enemies: Array, delta: float) -> void:
	var target: Dictionary = _find_attack_target(unit, enemies)
	if target.is_empty():
		return
	var root: Node3D = unit["root"]
	var target_root: Node3D = target["root"]
	var dist: float = root.position.distance_to(target_root.position)

	if dist < PREFERRED_RANGE_ARCHER_MIN:
		# Too close — back away
		unit["state"] = "MOVING"
		var flee_dir: Vector3 = Vector3(root.position.x - target_root.position.x, 0.0, root.position.z - target_root.position.z).normalized()
		if flee_dir.length() <= EPSILON:
			flee_dir = Vector3(1.0 if String(unit["team"]) == "right" else -1.0, 0.0, 0.0)
		var move_speed: float = MOVE_BASE_SPEED + float(unit["spd"]) * 0.22
		var new_pos: Vector3 = root.position + flee_dir * move_speed * delta
		new_pos.y = _surface_y(new_pos.x, new_pos.z) + 1.1
		root.position = _clamp_to_map_bounds(_resolve_unit_overlap(new_pos, float(unit.get("collision_radius", 0.6)), _get_all_battle_units(), root))
		var flat: Vector3 = Vector3(flee_dir.x, 0.0, flee_dir.z).normalized()
		if flat.length() > 0.01:
			root.look_at(root.position + flat, Vector3.UP)
	elif dist > ATTACK_RANGE_RANGED:
		# Too far — advance toward preferred range
		unit["state"] = "MOVING"
		var dir: Vector3 = Vector3(root.position.x - target_root.position.x, 0.0, root.position.z - target_root.position.z).normalized()
		var approach_point: Vector3 = target_root.position + dir * PREFERRED_RANGE_ARCHER
		_move_toward(unit, target, approach_point, enemies, delta)
	else:
		# In range — attack
		unit["state"] = "ATTACKING"
		unit["attack_timer"] = float(unit["attack_timer"]) - delta
		if float(unit["attack_timer"]) <= EPSILON:
			var enemy_team: Array = right_units if String(unit["team"]) == "left" else left_units
			_do_basic_attack(unit, target, enemy_team)
			unit["attack_timer"] = 1.0 / max(float(unit["spd"]), 0.2)


func _cast_skill_archer(attacker: Dictionary, enemies: Array) -> void:
	var target: Dictionary = _nearest_alive(attacker, enemies)
	if target.is_empty():
		return
	var skill_mult: float = float(attacker.get("skill_multiplier", 1.3))
	var dmg: float = max(1.0, float(attacker["atk"]) * skill_mult - float(target["def"]) * 0.3)
	_deal_damage(attacker, target, dmg, true)
	attacker["skill_count"] = int(attacker["skill_count"]) + 1
	_trigger_cast_anim(attacker)
	_push_feed("%.1fs [%s] 箭矢命中最近敵人，造成 %.0f 傷害" % [battle_elapsed, attacker["team"], dmg])


func _reset_side_missions_runtime() -> void:
	for team_id in ["left", "right"]:
		var mission: Dictionary = side_missions.get(team_id, {})
		var flag_node: Node3D = mission.get("flag_node", null)
		if flag_node != null and is_instance_valid(flag_node):
			flag_node.queue_free()
	side_missions = {
		"left": _new_side_mission_state("left"),
		"right": _new_side_mission_state("right")
	}


func _new_side_mission_state(team_id: String) -> Dictionary:
	var mission_id: String = _sanitize_side_mission_id(String(side_mission_configs.get(team_id, "none")))
	return {
		"team": team_id,
		"type": mission_id,
		"active": mission_id != "none",
		"completed": false,
		"failed": false,
		"result_text": "未啟用",
		"target_team": "right" if team_id == "left" else "left",
		"flag_node": null,
		"flag_hp": FLAG_BASE_HP,
		"flag_max_hp": FLAG_BASE_HP,
		"flag_unlocked": false,
		"flag_dropped": false,
		"flag_drop_pos": Vector3.ZERO,
		"carrier_unit": {},
		"leader_unit": {}
	}


func _initialize_side_missions_for_battle() -> void:
	_reset_side_missions_runtime()
	for team_id in ["left", "right"]:
		var mission: Dictionary = side_missions[team_id]
		if not bool(mission.get("active", false)):
			mission["result_text"] = "未啟用"
			side_missions[team_id] = mission
			continue
		match String(mission.get("type", "none")):
			"capture_flag":
				var flag_pos: Vector3 = _get_flag_spawn_position(String(mission.get("target_team", "right")))
				mission["flag_node"] = _create_flag_node(team_id, flag_pos)
				mission["flag_hp"] = FLAG_BASE_HP
				mission["flag_max_hp"] = FLAG_BASE_HP
				mission["flag_unlocked"] = false
				mission["result_text"] = "進行中：攻擊旗幟"
				_push_feed("%.1fs [%s] 支線啟動：奪取旗幟" % [battle_elapsed, team_id])
			"assassinate_leader":
				mission["leader_unit"] = _select_assassination_target(String(mission.get("target_team", "right")))
				if mission["leader_unit"].is_empty():
					mission["failed"] = true
					mission["result_text"] = "失敗：未找到首領目標"
				else:
					mission["result_text"] = "進行中：刺殺首領"
					_push_feed("%.1fs [%s] 支線啟動：刺殺首領" % [battle_elapsed, team_id])
		side_missions[team_id] = mission


func _update_side_missions(_delta: float) -> void:
	for team_id in ["left", "right"]:
		var mission: Dictionary = side_missions.get(team_id, {})
		if mission.is_empty() or not bool(mission.get("active", false)):
			continue
		if bool(mission.get("completed", false)) or bool(mission.get("failed", false)):
			continue
		match String(mission.get("type", "none")):
			"capture_flag":
				if bool(mission.get("flag_unlocked", false)):
					if not bool(mission.get("flag_dropped", false)):
						_assign_flag_carrier_if_possible(team_id)
						var carrier: Dictionary = mission.get("carrier_unit", {})
						if not carrier.is_empty() and _is_capture_carrier_reached_border(carrier):
							_complete_capture_flag_at_border(team_id, carrier)
							mission = side_missions.get(team_id, mission)
				_sync_flag_visual(team_id)
			"assassinate_leader":
				var leader: Dictionary = mission.get("leader_unit", {})
				if leader.is_empty() or not bool(leader.get("alive", false)):
					mission["completed"] = true
					mission["result_text"] = "完成：首領已擊殺"
					_push_feed("%.1fs [%s] 支線完成：刺殺首領" % [battle_elapsed, team_id])
		side_missions[team_id] = mission


func _is_capture_carrier_reached_border(carrier: Dictionary) -> bool:
	if carrier.is_empty():
		return false
	if not bool(carrier.get("alive", false)) and not bool(carrier.get("escaped", false)):
		return false
	var root: Node3D = carrier.get("root", null)
	if root == null or not is_instance_valid(root):
		return false
	var team_id: String = String(carrier.get("team", "left"))
	var border_x: float = _get_retreat_border_x_for_team(team_id)
	if team_id == "left":
		return root.position.x <= border_x + FLAG_CARRIER_ESCAPE_REACH_EPS
	return root.position.x >= border_x - FLAG_CARRIER_ESCAPE_REACH_EPS


func _complete_capture_flag_at_border(team_id: String, carrier: Dictionary) -> void:
	var mission: Dictionary = side_missions.get(team_id, {})
	if mission.is_empty() or bool(mission.get("completed", false)):
		return
	var root: Node3D = carrier.get("root", null)
	if root == null or not is_instance_valid(root):
		return
	var border_x: float = _get_retreat_border_x_for_team(team_id)
	var settle_z: float = clamp(root.position.z, float(current_map_bounds.get("min_z", -10.0)), float(current_map_bounds.get("max_z", 10.0)))
	var settle_y: float = _surface_y(border_x, settle_z)
	var settle_pos: Vector3 = Vector3(border_x, settle_y + 0.05, settle_z)
	mission["completed"] = true
	mission["flag_dropped"] = true
	mission["flag_drop_pos"] = settle_pos
	mission["carrier_unit"] = {}
	mission["result_text"] = "完成：持旗者已在邊界落旗"
	carrier["mission_carrier"] = false
	if int(carrier.get("phase", 1)) == 2:
		if bool(carrier.get("alive", false)):
			carrier["alive"] = false
			carrier["escaped"] = true
			carrier["state"] = "ESCAPED"
			root.position = Vector3(border_x, settle_y + 1.1, settle_z)
			var sprite: Sprite3D = carrier.get("sprite", null)
			if sprite != null and is_instance_valid(sprite):
				sprite.modulate = Color(0.5, 1.0, 0.55, 0.3)
		_push_feed("%.1fs [%s] 持旗者觸邊落旗，任務完成並成功撤退" % [battle_elapsed, team_id])
	else:
		_push_feed("%.1fs [%s] 持旗者觸邊落旗，任務完成，回頭作戰" % [battle_elapsed, team_id])
	side_missions[team_id] = mission


func _update_side_mission_unit_action(unit: Dictionary, enemies: Array, delta: float) -> bool:
	var team_id: String = String(unit.get("team", "left"))
	var mission: Dictionary = side_missions.get(team_id, {})
	if mission.is_empty() or not bool(mission.get("active", false)):
		return false
	if bool(mission.get("completed", false)) or bool(mission.get("failed", false)):
		return false
	match String(mission.get("type", "none")):
		"capture_flag":
			if bool(mission.get("flag_unlocked", false)):
				if String(unit.get("role", "fighter")) == "healer":
					return false
				if bool(mission.get("flag_dropped", false)):
					_update_unit_capture_dropped_flag(unit, enemies, delta)
					return true
				_update_unit_capture_flag_group(unit, enemies, delta)
				return true
			_update_unit_attack_flag(unit, mission, enemies, delta)
			return true
		"assassinate_leader":
			var leader: Dictionary = mission.get("leader_unit", {})
			if leader.is_empty() or not bool(leader.get("alive", false)):
				return false
			_update_unit_attack_target(unit, leader, enemies, _get_unit_attack_range(unit), delta)
			return true
	return false


func _get_unit_attack_range(unit: Dictionary) -> float:
	var role: String = String(unit.get("role", "fighter"))
	if role == "archer":
		return ATTACK_RANGE_RANGED
	if role == "fighter":
		return ATTACK_RANGE_FIGHTER
	return ATTACK_RANGE


func _update_unit_attack_target(unit: Dictionary, target: Dictionary, enemies: Array, range_value: float, delta: float) -> void:
	if target.is_empty() or not bool(target.get("alive", false)):
		return
	var root: Node3D = unit["root"]
	var target_root: Node3D = target["root"]
	var dist: float = root.position.distance_to(target_root.position)
	if String(unit.get("role", "fighter")) != "archer":
		dist = _distance_between_unit_edges(unit, target)
	if dist > range_value:
		unit["state"] = "MOVING"
		var toward: Vector3 = (target_root.position - root.position)
		var forward: Vector3 = Vector3(toward.x, 0.0, toward.z)
		if forward.length() <= EPSILON:
			forward = Vector3(1.0 if String(unit.get("team", "left")) == "left" else -1.0, 0.0, 0.0)
		else:
			forward = forward.normalized()
		var desired: Vector3 = target_root.position - forward * max(0.9, range_value * 0.72)
		desired.y = _surface_y(desired.x, desired.z) + 1.1
		_move_toward(unit, target, desired, enemies, delta)
	else:
		unit["state"] = "ATTACKING"
		unit["attack_timer"] = float(unit["attack_timer"]) - delta
		if float(unit["attack_timer"]) <= EPSILON:
			var enemy_team: Array = right_units if String(unit["team"]) == "left" else left_units
			_do_basic_attack(unit, target, enemy_team)
			unit["attack_timer"] = 1.0 / max(float(unit["spd"]), 0.2)


func _update_unit_attack_flag(unit: Dictionary, mission: Dictionary, enemies: Array, delta: float) -> void:
	var flag_node: Node3D = mission.get("flag_node", null)
	if flag_node == null or not is_instance_valid(flag_node):
		return
	var flag_pos: Vector3 = flag_node.position
	var priority_enemy: Dictionary = _find_flag_priority_enemy(unit, enemies, flag_pos)
	if not priority_enemy.is_empty():
		_update_unit_attack_target(unit, priority_enemy, enemies, _get_unit_attack_range(unit), delta)
		return
	var root: Node3D = unit["root"]
	var range_value: float = _get_unit_attack_range(unit)
	var dist: float = root.position.distance_to(flag_pos)
	if dist > range_value:
		unit["state"] = "MOVING"
		var toward: Vector3 = flag_pos - root.position
		var forward: Vector3 = Vector3(toward.x, 0.0, toward.z)
		if forward.length() <= EPSILON:
			forward = Vector3(1.0 if String(unit.get("team", "left")) == "left" else -1.0, 0.0, 0.0)
		else:
			forward = forward.normalized()
		var desired: Vector3 = flag_pos - forward * max(0.9, range_value * 0.72)
		desired.y = _surface_y(desired.x, desired.z) + 1.1
		_move_toward(unit, {}, desired, enemies, delta)
		return
	unit["state"] = "ATTACKING"
	unit["attack_timer"] = float(unit["attack_timer"]) - delta
	if float(unit["attack_timer"]) > EPSILON:
		return
	unit["normal_count"] = int(unit.get("normal_count", 0)) + 1
	var damage: float = max(1.0, float(unit.get("atk", 1.0)) * 0.9)
	_damage_flag(String(unit.get("team", "left")), damage)
	_trigger_attack_anim(unit)
	unit["attack_timer"] = 1.0 / max(float(unit["spd"]), 0.2)


func _get_flag_near_enemy_range(unit: Dictionary) -> float:
	if String(unit.get("role", "fighter")) == "archer":
		return FLAG_NEAR_ENEMY_RANGE_RANGED
	return FLAG_NEAR_ENEMY_RANGE_MELEE


func _find_flag_priority_enemy(unit: Dictionary, enemies: Array, flag_pos: Vector3) -> Dictionary:
	var root: Node3D = unit["root"]
	var threat_range: float = _get_flag_near_enemy_range(unit)
	var attack_range: float = _get_unit_attack_range(unit)
	var to_flag_vec2: Vector2 = Vector2(flag_pos.x - root.position.x, flag_pos.z - root.position.z)
	var has_flag_dir: bool = to_flag_vec2.length() > EPSILON
	var to_flag_dir: Vector2 = to_flag_vec2.normalized() if has_flag_dir else Vector2.ZERO
	var best: Dictionary = {}
	var best_dist: float = 99999.0
	for enemy in enemies:
		if not bool(enemy.get("alive", false)):
			continue
		var e_root: Node3D = enemy["root"]
		var to_enemy_vec2: Vector2 = Vector2(e_root.position.x - root.position.x, e_root.position.z - root.position.z)
		var dist: float = to_enemy_vec2.length()
		if dist > threat_range:
			continue
		if has_flag_dir and to_enemy_vec2.length() > EPSILON:
			var to_enemy_dir: Vector2 = to_enemy_vec2 / dist
			var facing_dot: float = to_flag_dir.dot(to_enemy_dir)
			# Prefer enemies that are in the forward path to the flag.
			if facing_dot < 0.0 and dist > attack_range * 0.9:
				continue
		if dist < best_dist:
			best_dist = dist
			best = enemy
	return best


func _try_update_focus_enemy_flag_carrier(unit: Dictionary, enemies: Array, delta: float) -> bool:
	if bool(unit.get("mission_carrier", false)):
		return false
	var team_id: String = String(unit.get("team", "left"))
	var enemy_team_id: String = "right" if team_id == "left" else "left"
	var enemy_mission: Dictionary = side_missions.get(enemy_team_id, {})
	if enemy_mission.is_empty() or not bool(enemy_mission.get("active", false)):
		return false
	if bool(enemy_mission.get("completed", false)) or bool(enemy_mission.get("failed", false)):
		return false
	if String(enemy_mission.get("type", "none")) != "capture_flag":
		return false
	if String(enemy_mission.get("target_team", "")) != team_id:
		return false
	if not bool(enemy_mission.get("flag_unlocked", false)):
		return false
	var enemy_carrier: Dictionary = enemy_mission.get("carrier_unit", {})
	if enemy_carrier.is_empty() or not bool(enemy_carrier.get("alive", false)):
		return false
	_update_unit_attack_target(unit, enemy_carrier, enemies, _get_unit_attack_range(unit), delta)
	return true


func _get_carrier_protect_range(unit: Dictionary) -> float:
	if String(unit.get("role", "fighter")) == "archer":
		return FLAG_CARRIER_PROTECT_RANGE_RANGED
	return FLAG_CARRIER_PROTECT_RANGE_MELEE


func _find_enemy_near_position(enemies: Array, center: Vector3, max_range: float) -> Dictionary:
	var best: Dictionary = {}
	var best_dist: float = 99999.0
	for enemy in enemies:
		if not bool(enemy.get("alive", false)):
			continue
		var enemy_root: Node3D = enemy["root"]
		var dist: float = center.distance_to(enemy_root.position)
		if dist > max_range:
			continue
		if dist < best_dist:
			best_dist = dist
			best = enemy
	return best


func _get_capture_group_slot_point(unit: Dictionary, anchor_pos: Vector3) -> Vector3:
	var team_id: String = String(unit.get("team", "left"))
	var retreat_dir: float = -1.0 if team_id == "left" else 1.0
	var index: int = int(unit.get("index", 0))
	var slot: int = posmod(index, 9)
	var row: int = int(slot / 3) - 1
	var col: int = posmod(slot, 3) - 1
	var ring: int = int(index / 9)
	var spacing_scale: float = 1.0 + float(min(ring, 2)) * 0.35
	var forward_offset: float = retreat_dir * float(row) * 1.05 * spacing_scale
	var lateral_offset: float = float(col) * 1.0 * spacing_scale
	var escort_pos: Vector3 = anchor_pos + Vector3(forward_offset, 0.0, lateral_offset)
	escort_pos = _clamp_to_map_bounds(escort_pos)
	escort_pos.y = _surface_y(escort_pos.x, escort_pos.z) + 1.1
	return escort_pos


func _get_retreat_border_x_for_team(team_id: String) -> float:
	return current_retreat_left_x if team_id == "left" else current_retreat_right_x


func _get_distance_to_retreat_line(unit: Dictionary) -> float:
	var team_id: String = String(unit.get("team", "left"))
	var border_x: float = _get_retreat_border_x_for_team(team_id)
	var root: Node3D = unit["root"]
	return absf(root.position.x - border_x)


func _get_alive_phase1_units_for_team(team_id: String) -> Array:
	var team_units: Array = left_units if team_id == "left" else right_units
	var alive_units: Array = []
	for unit in team_units:
		if not bool(unit.get("alive", false)):
			continue
		alive_units.append(unit)
	return alive_units


func _get_units_center(units: Array) -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	var count: int = 0
	for unit in units:
		if not bool(unit.get("alive", false)):
			continue
		var unit_root: Node3D = unit["root"]
		sum += unit_root.position
		count += 1
	if count <= 0:
		return Vector3.ZERO
	return sum / float(count)


func _get_capture_group_center(team_id: String) -> Vector3:
	var members: Array = _get_alive_phase1_units_for_team(team_id)
	if members.is_empty():
		return Vector3.ZERO
	return _get_units_center(members)


func _is_capture_group_reached_border(team_id: String) -> bool:
	var members: Array = _get_alive_phase1_units_for_team(team_id)
	if members.is_empty():
		return false
	var center: Vector3 = _get_units_center(members)
	var border_x: float = _get_retreat_border_x_for_team(team_id)
	if team_id == "left":
		return center.x <= border_x + FLAG_CARRIER_ESCAPE_REACH_EPS
	return center.x >= border_x - FLAG_CARRIER_ESCAPE_REACH_EPS


func _update_capture_group_carrier(team_id: String) -> void:
	var mission: Dictionary = side_missions.get(team_id, {})
	if mission.is_empty():
		return
	var members: Array = _get_alive_phase1_units_for_team(team_id)
	var phase1_members: Array = []
	for unit in members:
		unit["mission_carrier"] = false
		if int(unit.get("phase", 1)) == 1:
			phase1_members.append(unit)
	if members.is_empty():
		mission["carrier_unit"] = {}
		side_missions[team_id] = mission
		return
	var current_carrier: Dictionary = mission.get("carrier_unit", {})
	var has_current_carrier: bool = not current_carrier.is_empty() and bool(current_carrier.get("alive", false))
	var best: Dictionary = {}
	if not has_current_carrier:
		# Initial pickup: choose the unit nearest to the flag node.
		var flag_node: Node3D = mission.get("flag_node", null)
		var flag_pos: Vector3 = Vector3.ZERO
		if flag_node != null and is_instance_valid(flag_node):
			flag_pos = flag_node.position
		var best_dist_to_flag: float = 99999.0
		for unit in members:
			var u_root: Node3D = unit["root"]
			var d: float = u_root.position.distance_to(flag_pos)
			if d < best_dist_to_flag:
				best_dist_to_flag = d
				best = unit
	else:
		# Ongoing: transfer only when another phase-1 unit physically meets the carrier
		# and is closer to the retreat border.
		var current_root: Node3D = current_carrier["root"]
		var current_pos: Vector3 = current_root.position
		var current_border_dist: float = _get_distance_to_retreat_line(current_carrier)
		for unit in phase1_members:
			if unit == current_carrier:
				continue
			var candidate_root: Node3D = unit["root"]
			if candidate_root.position.distance_to(current_pos) > FLAG_CARRIER_HANDOFF_RANGE:
				continue
			var d: float = _get_distance_to_retreat_line(unit)
			if d < current_border_dist:
				current_border_dist = d
				best = unit
		if best.is_empty():
			best = current_carrier  # keep current carrier (even if retreating)
	# All-retreat fallback: if still no carrier, pick whoever is closest to border.
	if best.is_empty():
		var fallback_dist: float = 99999.0
		for unit in members:
			var d: float = _get_distance_to_retreat_line(unit)
			if d < fallback_dist:
				fallback_dist = d
				best = unit
	if not best.is_empty():
		best["mission_carrier"] = true
	mission["carrier_unit"] = best
	mission["result_text"] = "進行中：整隊護送旗幟"
	side_missions[team_id] = mission


func _update_unit_capture_flag_group(unit: Dictionary, enemies: Array, delta: float) -> void:
	# Carrier moves independently toward the retreat border, avoiding enemies.
	if bool(unit.get("mission_carrier", false)):
		_update_carrier_retreat_move(unit, enemies, delta)
		return
	# Non-carriers: form an escort formation around the carrier's position.
	var team_id: String = String(unit.get("team", "left"))
	var group_center: Vector3 = _get_capture_group_center(team_id)
	var threat: Dictionary = _find_enemy_near_position(enemies, group_center, _get_carrier_protect_range(unit))
	if not threat.is_empty():
		_update_unit_attack_target(unit, threat, enemies, _get_unit_attack_range(unit), delta)
		return
	var root: Node3D = unit["root"]
	var retreat_dir: float = -1.0 if team_id == "left" else 1.0
	var border_x: float = _get_retreat_border_x_for_team(team_id)
	var desired_anchor_x: float = group_center.x + retreat_dir * FLAG_CARRIER_RETREAT_PUSH_DISTANCE
	if team_id == "left":
		desired_anchor_x = max(desired_anchor_x, border_x)
	else:
		desired_anchor_x = min(desired_anchor_x, border_x)
	var anchor_pos: Vector3 = Vector3(desired_anchor_x, 0.0, group_center.z)
	var escort_pos: Vector3 = _get_capture_group_slot_point(unit, anchor_pos)
	if root.position.distance_to(escort_pos) > FLAG_CARRIER_ESCORT_FOLLOW_DISTANCE:
		unit["state"] = "ESCORTING"
		_move_toward(unit, {}, escort_pos, enemies, delta)
		return
	unit["state"] = "GUARDING"
	var watch_target: Dictionary = _nearest_alive(unit, enemies)
	if not watch_target.is_empty():
		var watch_root: Node3D = watch_target["root"]
		var flat: Vector3 = Vector3(watch_root.position.x - root.position.x, 0.0, watch_root.position.z - root.position.z)
		if flat.length() > EPSILON:
			root.look_at(root.position + flat.normalized(), Vector3.UP)


func _update_carrier_retreat_move(unit: Dictionary, enemies: Array, delta: float) -> void:
	var team_id: String = String(unit.get("team", "left"))
	var border_x: float = _get_retreat_border_x_for_team(team_id)
	var root: Node3D = unit["root"]
	var desired: Vector3 = Vector3(border_x, _surface_y(border_x, root.position.z) + 1.1, root.position.z)
	unit["state"] = "RETREATING"
	var move_speed: float = (MOVE_BASE_SPEED + float(unit["spd"]) * 0.22) * RETREAT_SPEED_MULTIPLIER
	var direction: Vector3 = _build_steering_direction(unit, {}, desired, enemies)
	if direction.length() <= EPSILON:
		return
	var new_pos: Vector3 = root.position + direction * move_speed * delta
	new_pos.y = _surface_y(new_pos.x, new_pos.z) + 1.1
	root.position = _clamp_to_map_bounds(_resolve_unit_overlap(new_pos, float(unit.get("collision_radius", 0.75)), _get_all_battle_units(), root))
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z).normalized()
	if flat.length() > 0.01:
		root.look_at(root.position + flat, Vector3.UP)


func _update_unit_capture_dropped_flag(unit: Dictionary, enemies: Array, delta: float) -> void:
	var team_id: String = String(unit.get("team", "left"))
	var mission: Dictionary = side_missions.get(team_id, {})
	if mission.is_empty():
		return
	var drop_pos: Vector3 = mission.get("flag_drop_pos", Vector3.ZERO)
	var root: Node3D = unit["root"]
	var dist: float = root.position.distance_to(drop_pos)
	if dist <= 1.6:
		unit["mission_carrier"] = true
		mission["carrier_unit"] = unit
		mission["flag_dropped"] = false
		mission["flag_drop_pos"] = Vector3.ZERO
		mission["result_text"] = "進行中：整隊護送旗幟"
		side_missions[team_id] = mission
		_push_feed("%.1fs [%s] 旗幟被拾起，繼續護送！" % [battle_elapsed, team_id])
		return
	var threat: Dictionary = _find_enemy_near_position(enemies, drop_pos, _get_carrier_protect_range(unit))
	if not threat.is_empty():
		_update_unit_attack_target(unit, threat, enemies, _get_unit_attack_range(unit), delta)
		return
	unit["state"] = "MOVING"
	var toward: Vector3 = drop_pos - root.position
	var forward: Vector3 = Vector3(toward.x, 0.0, toward.z)
	if forward.length() > EPSILON:
		forward = forward.normalized()
	else:
		forward = Vector3(1.0 if team_id == "left" else -1.0, 0.0, 0.0)
	var desired: Vector3 = drop_pos - forward * 0.3
	desired.y = _surface_y(desired.x, desired.z) + 1.1
	_move_toward(unit, {}, desired, enemies, delta)


func _damage_flag(team_id: String, damage: float) -> void:
	var mission: Dictionary = side_missions.get(team_id, {})
	if mission.is_empty() or bool(mission.get("flag_unlocked", false)):
		return
	mission["flag_hp"] = max(0.0, float(mission.get("flag_hp", FLAG_BASE_HP)) - damage)
	if float(mission["flag_hp"]) <= EPSILON:
		mission["flag_unlocked"] = true
		mission["result_text"] = "進行中：旗幟可攜帶"
		_push_feed("%.1fs [%s] 旗幟破壞完成，開始撤退！" % [battle_elapsed, team_id])
	side_missions[team_id] = mission


func _assign_flag_carrier_if_possible(team_id: String) -> void:
	var mission: Dictionary = side_missions.get(team_id, {})
	if mission.is_empty() or not bool(mission.get("flag_unlocked", false)):
		return
	if bool(mission.get("flag_dropped", false)):
		return  # Pickup handled per-unit in _update_unit_capture_dropped_flag.
	var before: Dictionary = mission.get("carrier_unit", {})
	var had_carrier: bool = not before.is_empty() and bool(before.get("alive", false))
	_update_capture_group_carrier(team_id)
	if not had_carrier:
		_push_feed("%.1fs [%s] 旗幟已進入整隊護送模式" % [battle_elapsed, team_id])


func _sync_flag_visual(team_id: String) -> void:
	var mission: Dictionary = side_missions.get(team_id, {})
	var flag_node: Node3D = mission.get("flag_node", null)
	if flag_node == null or not is_instance_valid(flag_node):
		return
	if bool(mission.get("completed", false)):
		if String(mission.get("type", "none")) == "capture_flag":
			var settle_pos: Vector3 = mission.get("flag_drop_pos", Vector3.ZERO)
			flag_node.visible = true
			flag_node.position = settle_pos
			return
		flag_node.visible = false
		return
	if bool(mission.get("flag_dropped", false)):
		var drop_pos: Vector3 = mission.get("flag_drop_pos", Vector3.ZERO)
		flag_node.visible = true
		flag_node.position = drop_pos
		return
	if bool(mission.get("flag_unlocked", false)):
		var carrier: Dictionary = mission.get("carrier_unit", {})
		if not carrier.is_empty() and bool(carrier.get("alive", false)):
			var carrier_root: Node3D = carrier["root"]
			flag_node.visible = true
			flag_node.position = carrier_root.position + Vector3(0.0, 1.15, 0.0)
			return
		# Fallback: if carrier is temporarily invalid this frame, keep the flag at group center.
		var members: Array = _get_alive_phase1_units_for_team(team_id)
		if not members.is_empty():
			var center: Vector3 = _get_units_center(members)
			flag_node.visible = true
			flag_node.position = center + Vector3(0.0, 1.15, 0.0)
			return
	flag_node.visible = true


func _get_flag_spawn_position(target_team: String) -> Vector3:
	var x_pos: float = current_retreat_left_x - 1.8 if target_team == "left" else current_retreat_right_x + 1.8
	var z_pos: float = 0.0
	x_pos = clamp(x_pos, float(current_map_bounds.get("min_x", -13.0)) + 0.8, float(current_map_bounds.get("max_x", 13.0)) - 0.8)
	z_pos = clamp(z_pos, float(current_map_bounds.get("min_z", -10.0)) + 0.8, float(current_map_bounds.get("max_z", 10.0)) - 0.8)
	return Vector3(x_pos, _surface_y(x_pos, z_pos) + 1.1, z_pos)


func _create_flag_node(owner_team: String, pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "MissionFlag_%s" % owner_team
	root.position = pos
	map_pivot.add_child(root)

	var pole := MeshInstance3D.new()
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.08
	pole_mesh.bottom_radius = 0.08
	pole_mesh.height = 1.9
	pole.mesh = pole_mesh
	pole.position = Vector3(0.0, 0.95, 0.0)
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.85, 0.85, 0.9)
	pole.material_override = pole_mat
	root.add_child(pole)

	var cloth := MeshInstance3D.new()
	var cloth_mesh := BoxMesh.new()
	cloth_mesh.size = Vector3(0.08, 0.7, 1.0)
	cloth.mesh = cloth_mesh
	cloth.position = Vector3(0.0, 1.35, 0.5)
	var cloth_mat := StandardMaterial3D.new()
	cloth_mat.albedo_color = Color(0.35, 0.85, 1.0) if owner_team == "left" else Color(1.0, 0.55, 0.4)
	cloth.material_override = cloth_mat
	root.add_child(cloth)
	return root


func _select_assassination_target(target_team: String) -> Dictionary:
	var units: Array = left_units if target_team == "left" else right_units
	for unit in units:
		if not bool(unit.get("alive", false)):
			continue
		if String(unit.get("role", "fighter")) != "fighter":
			return unit
	var best: Dictionary = {}
	var best_hp: float = -1.0
	for unit in units:
		if not bool(unit.get("alive", false)):
			continue
		var hp_value: float = float(unit.get("max_hp", 0.0))
		if hp_value > best_hp:
			best_hp = hp_value
			best = unit
	return best


func _on_unit_escaped_for_side_mission(unit: Dictionary) -> void:
	if not bool(unit.get("mission_carrier", false)):
		return
	var team_id: String = String(unit.get("team", "left"))
	var mission: Dictionary = side_missions.get(team_id, {})
	if mission.is_empty() or String(mission.get("type", "none")) != "capture_flag":
		unit["mission_carrier"] = false
		return
	mission["completed"] = true
	mission["result_text"] = "完成：旗幟成功撤離"
	_push_feed("%.1fs [%s] 支線完成：奪取旗幟" % [battle_elapsed, team_id])
	unit["mission_carrier"] = false
	side_missions[team_id] = mission


func _on_unit_down_for_side_mission(unit: Dictionary) -> void:
	var team_id: String = String(unit.get("team", "left"))
	var mission: Dictionary = side_missions.get(team_id, {})
	if mission.is_empty():
		return
	if String(mission.get("type", "none")) != "capture_flag":
		return
	if not bool(mission.get("flag_unlocked", false)):
		return
	# Entering retreat phase should keep carrying; only true death should release the flag.
	if bool(unit.get("alive", false)):
		return
	if bool(unit.get("mission_carrier", false)):
		unit["mission_carrier"] = false
		var dead_root: Node3D = unit["root"]
		var dead_pos: Vector3 = dead_root.position
		# Try immediate transfer to a nearby phase-1 unit.
		var alive_members: Array = _get_alive_phase1_units_for_team(team_id)
		var best_transfer: Dictionary = {}
		var best_transfer_dist: float = FLAG_CARRIER_TRANSFER_MAX_DISTANCE
		for candidate in alive_members:
			if int(candidate.get("phase", 1)) != 1:
				continue
			var c_root: Node3D = candidate["root"]
			var c_dist: float = c_root.position.distance_to(dead_pos)
			if c_dist <= best_transfer_dist:
				best_transfer_dist = c_dist
				best_transfer = candidate
		if not best_transfer.is_empty():
			best_transfer["mission_carrier"] = true
			mission["carrier_unit"] = best_transfer
			mission["result_text"] = "進行中：旗幟轉交隊友"
		else:
			mission["carrier_unit"] = {}
			mission["flag_dropped"] = true
			mission["flag_drop_pos"] = Vector3(dead_pos.x, _surface_y(dead_pos.x, dead_pos.z) + 0.05, dead_pos.z)
			mission["result_text"] = "進行中：旗幟落地，等待拾取"
			_push_feed("%.1fs [%s] 旗幟落地，等待隊友拾取！" % [battle_elapsed, team_id])
		side_missions[team_id] = mission


func _finalize_side_missions_on_battle_end(winner_side: String) -> void:
	for team_id in ["left", "right"]:
		var mission: Dictionary = side_missions.get(team_id, {})
		if mission.is_empty() or not bool(mission.get("active", false)):
			continue
		if bool(mission.get("completed", false)):
			continue
		if String(mission.get("type", "none")) == "capture_flag":
			if team_id == winner_side:
				mission["completed"] = true
				mission["failed"] = false
				mission["result_text"] = "完成：戰鬥獲勝，視同奪旗成功"
				_push_feed("%.1fs [%s] 支線完成：奪旗方獲勝，判定成功" % [battle_elapsed, team_id])
			else:
				mission["failed"] = true
				mission["result_text"] = "失敗：未能成功撤離旗幟"
		elif String(mission.get("type", "none")) == "assassinate_leader":
			mission["failed"] = true
			mission["result_text"] = "失敗：未擊殺首領"
		else:
			mission["failed"] = true
		side_missions[team_id] = mission


func _build_side_mission_report_lines() -> Array[String]:
	var lines: Array[String] = []
	for team_id in ["left", "right"]:
		var mission: Dictionary = side_missions.get(team_id, {})
		var team_name: String = "左方" if team_id == "left" else "右方"
		var mission_label: String = _get_side_mission_label(String(side_mission_configs.get(team_id, "none")))
		var status: String = "未啟用"
		if not mission.is_empty() and bool(mission.get("active", false)):
			if bool(mission.get("completed", false)):
				status = "完成"
			elif bool(mission.get("failed", false)):
				status = "失敗"
			else:
				status = "進行中"
		var detail: String = String(mission.get("result_text", status)) if not mission.is_empty() else status
		lines.append("%s支線【%s】%s - %s" % [team_name, mission_label, status, detail])
	return lines


# ─────────────────── Special Role Helpers ────────────────────

func _unit_color(team_id: String, stats: Dictionary) -> Color:
	# Check for special visual variants via tags
	var tags: Array = stats.get("tags", [])
	for tag in tags:
		if String(tag) == "vampiric":
			return Color(0.70, 0.40, 0.90)  # Purple
	
	match String(stats.get("role", "fighter")):
		"healer": return Color(0.45, 0.92, 0.35)
		"tank":   return Color(0.58, 0.65, 0.95)
		"archer": return Color(0.55, 0.36, 0.22) if team_id == "right" else Color(0.95, 0.82, 0.30)
	return Color(0.40, 0.82, 0.66) if team_id == "left" else Color(0.92, 0.52, 0.47)


func _find_attack_target(unit: Dictionary, enemies: Array) -> Dictionary:
	var unit_root: Node3D = unit["root"]
	for enemy in enemies:
		if not bool(enemy["alive"]):
			continue
		if not bool(enemy.get("taunting", false)):
			continue
		if int(enemy.get("phase", 1)) == 2:
			continue
		var e_root: Node3D = enemy["root"]
		if unit_root.position.distance_to(e_root.position) <= TAUNT_RANGE:
			return enemy
	return _nearest_alive(unit, enemies)


func _tick_taunt(unit: Dictionary, delta: float) -> void:
	if not bool(unit.get("taunting", false)):
		return
	unit["taunt_timer"] = float(unit["taunt_timer"]) - delta
	if float(unit["taunt_timer"]) <= 0.0:
		unit["taunting"] = false
		unit["taunt_timer"] = 0.0
		unit["def"] = max(float(unit.get("def_base", 0.0)), float(unit["def"]) - DEF_BOOST)


func _update_healer(unit: Dictionary, allies: Array, delta: float) -> void:
	var target: Dictionary = _lowest_hp_ally(unit, allies)
	if target.is_empty():
		return
	var root: Node3D = unit["root"]
	var t_root: Node3D = target["root"]
	var dist: float = root.position.distance_to(t_root.position)
	if dist > HEAL_RANGE:
		unit["state"] = "MOVING"
		_move_toward(unit, target, t_root.position, [], delta)
	else:
		unit["state"] = "HEALING"
		unit["attack_timer"] = float(unit["attack_timer"]) - delta
		if float(unit["attack_timer"]) <= EPSILON:
			_do_basic_heal(unit, target, allies)
			unit["attack_timer"] = 1.0 / max(float(unit["spd"]), 0.2)


func _lowest_hp_ally(unit: Dictionary, allies: Array) -> Dictionary:
	var best: Dictionary = {}
	var min_ratio: float = 1.0
	var self_root: Node3D = unit["root"]
	for ally in allies:
		if not bool(ally["alive"]):
			continue
		if int(ally.get("phase", 1)) != 1:
			continue
		var a_root: Node3D = ally["root"]
		if a_root == self_root:
			continue
		var ratio: float = float(ally["hp"]) / max(1.0, float(ally["max_hp"]))
		if ratio < min_ratio and ratio < 0.999:
			min_ratio = ratio
			best = ally
	return best


func _do_basic_heal(healer: Dictionary, target: Dictionary, all_allies: Array) -> void:
	if int(target.get("phase", 1)) != 1:
		return
	var heal_amount: float = max(1.0, float(healer["atk"]))
	target["hp"] = min(float(target["max_hp"]), float(target["hp"]) + heal_amount)
	var need_hits: int = max(1, int(healer["skill_hits"]))
	healer["hits_since_skill"] = int(healer["hits_since_skill"]) + 1
	healer["mana"] = min(MANA_MAX, (float(healer["hits_since_skill"]) / float(need_hits)) * MANA_MAX)
	healer["normal_count"] = int(healer["normal_count"]) + 1
	_trigger_attack_anim(healer)
	_trigger_hit_anim(target)
	_push_feed("%.1fs [%s] 治療者補血 %.0f" % [battle_elapsed, healer["team"], heal_amount])
	if int(healer["hits_since_skill"]) >= need_hits:
		healer["hits_since_skill"] = 0
		healer["mana"] = 0.0
		_cast_skill_healer(healer, all_allies)


func _cast_skill_healer(healer: Dictionary, all_allies: Array) -> void:
	var skill_mult: float = float(healer.get("skill_multiplier", 2.0))
	var heal_amount: float = max(1.0, float(healer["atk"]) * skill_mult)
	var count: int = 0
	var healer_root: Node3D = healer["root"]
	_spawn_skill_ground_circle(healer_root.position, SKILL_HEAL_RANGE, Color(0.30, 0.95, 0.48, 0.52), 0.8)
	for ally in all_allies:
		if not bool(ally["alive"]):
			continue
		var a_root: Node3D = ally["root"]
		if healer_root.position.distance_to(a_root.position) > SKILL_HEAL_RANGE:
			continue
		ally["hp"] = min(float(ally["max_hp"]), float(ally["hp"]) + heal_amount)
		_trigger_cast_anim(ally)
		count += 1
	healer["skill_count"] = int(healer["skill_count"]) + 1
	_trigger_cast_anim(healer)
	_push_feed("%.1fs [%s] 迴光術！為 %d 名友軍回血 %.0f" % [battle_elapsed, healer["team"], count, heal_amount])


func _cast_skill_tank(tank: Dictionary, enemies: Array) -> void:
	if int(tank.get("phase", 1)) == 2:
		return
	
	# Knock nearby enemy minions outward from the tank.
	var tank_pos: Vector3 = tank["root"].position
	var knockback_radius: float = TANK_KNOCKBACK_RADIUS
	var knockback_distance: float = TANK_KNOCKBACK_DISTANCE
	var hit_count: int = 0
	_spawn_skill_ground_circle(tank_pos, knockback_radius, Color(0.52, 0.74, 1.0, 0.55), 0.7)
	
	for enemy in enemies:
		if not bool(enemy.get("alive", true)):
			continue
		if not _is_minion_character_id(String(enemy.get("character_id", ""))):
			continue
		var enemy_pos: Vector3 = enemy["root"].position
		var distance: float = tank_pos.distance_to(enemy_pos)
		if distance > knockback_radius:
			continue
		var away: Vector3 = Vector3(enemy_pos.x - tank_pos.x, 0.0, enemy_pos.z - tank_pos.z)
		if away.length() <= EPSILON:
			away = Vector3(1.0 if String(tank.get("team", "left")) == "left" else -1.0, 0.0, 0.0)
		else:
			away = away.normalized()
		var landing: Vector3 = tank_pos + away * knockback_distance
		landing.y = _surface_y(landing.x, landing.z) + 1.1
		_launch_knockback_arc(enemy, landing, TANK_KNOCKBACK_AIR_TIME, TANK_KNOCKBACK_ARC_HEIGHT)
		_trigger_hit_anim(enemy)
		hit_count += 1
	
	# Keep taunt for other systems to recognize
	if not bool(tank.get("taunting", false)):
		tank["def"] = float(tank["def"]) + DEF_BOOST
	tank["taunting"] = true
	tank["taunt_timer"] = TAUNT_DURATION
	tank["skill_count"] = int(tank["skill_count"]) + 1
	_trigger_cast_anim(tank)
	if hit_count > 0:
		_push_feed("%.1fs [%s] 震退！將 %d 名敵方小兵擊飛至外圍，DEF +%.0f" % [battle_elapsed, tank["team"], hit_count, DEF_BOOST])
	else:
		_push_feed("%.1fs [%s] 震退！DEF +%.0f（周圍沒有可擊飛的小兵）" % [battle_elapsed, tank["team"], DEF_BOOST])


func _launch_knockback_arc(unit: Dictionary, landing_world: Vector3, air_time: float, arc_height: float) -> void:
	var root: Node3D = unit.get("root", null)
	if root == null or not is_instance_valid(root):
		return
	var start_pos: Vector3 = root.position
	var target_pos: Vector3 = _clamp_to_map_bounds(landing_world)
	target_pos.y = _surface_y(target_pos.x, target_pos.z) + 1.1
	var dur: float = max(0.12, air_time)
	unit["stun_timer"] = max(float(unit.get("stun_timer", 0.0)), dur)
	var tw: Tween = create_tween()
	tw.tween_method(func(t: float) -> void:
		if root == null or not is_instance_valid(root):
			return
		var p: Vector3 = start_pos.lerp(target_pos, t)
		p.y += sin(t * PI) * arc_height
		root.position = p
	, 0.0, 1.0, dur)
	tw.tween_callback(func() -> void:
		if root == null or not is_instance_valid(root):
			return
		var resolved: Vector3 = _resolve_unit_overlap(_clamp_to_map_bounds(target_pos), float(unit.get("collision_radius", 0.75)), _get_all_battle_units(), root)
		root.position = _clamp_to_map_bounds(resolved)
	)


# ─────────────────── Retreat & Stun System ───────────────────

func _deal_damage(attacker: Dictionary, target: Dictionary, dmg: float, _is_skill: bool) -> void:
	if int(target.get("phase", 1)) == 2:
		var reduced: float = max(1.0, dmg * 0.6)
		target["hp2"] = max(0.0, float(target["hp2"]) - reduced)
		target["retreat_hit_count"] = int(target.get("retreat_hit_count", 0)) + 1
		_trigger_hit_anim(target)
		if int(target["retreat_hit_count"]) % RETREAT_HITS_TO_STUN == 0:
			attacker["stun_timer"] = STUN_DURATION
			_trigger_cast_anim(target)
			_push_feed("%.1fs [%s] 撤退還手！對手暈眩 %.0fs" % [battle_elapsed, target["team"], STUN_DURATION])
		if float(target["hp2"]) <= EPSILON:
			target["alive"] = false
			target["escaped"] = false
			target["state"] = "DEAD"
			_on_unit_down_for_side_mission(target)
			_push_feed("%.1fs [%s] 撤退途中戰死！" % [battle_elapsed, target["team"]])
	else:
		target["hp"] = max(0.0, float(target["hp"]) - dmg)
		_trigger_hit_anim(target)
		if float(target["hp"]) <= EPSILON:
			target["phase"] = 2
			target["hp2"] = float(target.get("max_hp2", 0.0))
			target["retreat_hit_count"] = 0
			_on_unit_down_for_side_mission(target)
			_push_feed("%.1fs [%s] 血條耗盡，開始撤退！" % [battle_elapsed, target["team"]])


func _tick_stun(unit: Dictionary, delta: float) -> void:
	if float(unit.get("stun_timer", 0.0)) <= 0.0:
		return
	unit["stun_timer"] = max(0.0, float(unit["stun_timer"]) - delta)


func _update_retreat(unit: Dictionary, delta: float) -> void:
	var root: Node3D = unit["root"]
	var is_left: bool = String(unit["team"]) == "left"
	var border_x: float = current_retreat_left_x if is_left else current_retreat_right_x
	var reached: bool = (is_left and root.position.x <= border_x) or (not is_left and root.position.x >= border_x)
	if reached:
		unit["alive"] = false
		unit["escaped"] = true
		unit["state"] = "ESCAPED"
		root.position.x = border_x
		root.position.z = clamp(root.position.z, float(current_map_bounds.get("min_z", -10.0)), float(current_map_bounds.get("max_z", 10.0)))
		root.position.y = _surface_y(root.position.x, root.position.z) + 1.1
		var sprite: Sprite3D = unit["sprite"]
		sprite.modulate = Color(0.5, 1.0, 0.55, 0.3)
		_on_unit_escaped_for_side_mission(unit)
		_push_feed("%.1fs [%s] 成功撤退至邊界！" % [battle_elapsed, unit["team"]])
		return
	unit["state"] = "RETREATING"
	var dir_x: float = -1.0 if is_left else 1.0
	var move_speed: float = (MOVE_BASE_SPEED + float(unit["spd"]) * 0.22) * RETREAT_SPEED_MULTIPLIER
	var new_pos: Vector3 = root.position + Vector3(dir_x, 0.0, 0.0) * move_speed * delta
	new_pos.y = _surface_y(new_pos.x, new_pos.z) + 1.1
	root.position = _clamp_to_map_bounds(_resolve_unit_overlap(new_pos, float(unit.get("collision_radius", 0.75)), _get_all_battle_units(), root))


# ─────────────────── Battle Lifecycle ────────────────────────

func _start_live_battle() -> void:
	_clear_setup_units()
	_clear_team(left_units)
	_clear_team(right_units)
	left_units  = _spawn_team("left")
	right_units = _spawn_team("right")
	_initialize_side_missions_for_battle()

	battle_elapsed = 0.0
	battle_running = true
	combat_feed.clear()
	dragging_unit = false
	run_button.disabled = true
	if level_selector != null:
		level_selector.disabled = true
	if left_mission_selector != null:
		left_mission_selector.disabled = true
	if right_mission_selector != null:
		right_mission_selector.disabled = true
	_set_menu_visible(false)
	combat_status_label.text = "戰鬥進行中... 各單位走向對手"
	_show_message("[i]模擬中，左方 %d 名 / 右方 %d 名單位正在交戰...[/i]" % [_get_team_size("left"), _get_team_size("right")])
	_update_live_bars()


func _check_battle_finished() -> void:
	var left_active: bool = false
	var right_active: bool = false
	for u in left_units:
		if bool(u["alive"]):
			left_active = true
			break
	for u in right_units:
		if bool(u["alive"]):
			right_active = true
			break

	if left_active and right_active and battle_elapsed < current_round_time_limit:
		return

	battle_running = false
	run_button.disabled = false
	if level_selector != null:
		level_selector.disabled = false
	if left_mission_selector != null:
		left_mission_selector.disabled = false
	if right_mission_selector != null:
		right_mission_selector.disabled = false
	var left_fighting: int  = 0
	var left_retreated: int = 0
	var left_dead: int      = 0
	var right_fighting: int  = 0
	var right_retreated: int = 0
	var right_dead: int      = 0

	for u in left_units:
		if bool(u["alive"]) and int(u.get("phase", 1)) == 1:
			left_fighting += 1
		elif bool(u.get("escaped", false)):
			left_retreated += 1
		else:
			left_dead += 1
	for u in right_units:
		if bool(u["alive"]) and int(u.get("phase", 1)) == 1:
			right_fighting += 1
		elif bool(u.get("escaped", false)):
			right_retreated += 1
		else:
			right_dead += 1

	var left_survivors: int  = left_fighting  + left_retreated
	var right_survivors: int = right_fighting + right_retreated
	var left_total_units: int = _get_team_size("left")
	var right_total_units: int = _get_team_size("right")
	var winner_side: String = "left"
	var winner_fighting: int
	var winner_survivors: int
	var winner_total: int
	if left_survivors > right_survivors:
		winner_side = "left"
		winner_fighting  = left_fighting
		winner_survivors = left_survivors
		winner_total = left_total_units
	elif right_survivors > left_survivors:
		winner_side = "right"
		winner_fighting  = right_fighting
		winner_survivors = right_survivors
		winner_total = right_total_units
	else:
		# 平手：先比仍在戰鬥中的人數，再決定對應分母
		if left_fighting >= right_fighting:
			winner_side = "left"
			winner_fighting = left_fighting
			winner_survivors = left_survivors
			winner_total = left_total_units
		else:
			winner_side = "right"
			winner_fighting = right_fighting
			winner_survivors = right_survivors
			winner_total = right_total_units

	_finalize_side_missions_on_battle_end(winner_side)

	var balanced: bool = winner_total > 0 and float(winner_fighting) / float(winner_total) < BALANCED_FIGHTING_RATIO_THRESHOLD

	var ln: int = 0; var ls: int = 0; var rn: int = 0; var rs: int = 0
	for u in left_units:
		ln += int(u["normal_count"]); ls += int(u["skill_count"])
	for u in right_units:
		rn += int(u["normal_count"]); rs += int(u["skill_count"])

	var report := {
		"balanced":       balanced,
		"left_fighting":  left_fighting,
		"left_retreated": left_retreated,
		"left_dead":      left_dead,
		"right_fighting":  right_fighting,
		"right_retreated": right_retreated,
		"right_dead":      right_dead,
		"winner_fighting":  winner_fighting,
		"winner_survivors": winner_survivors,
		"winner_total":     winner_total,
		"winner_side":      winner_side,
		"left_hp":     _team_total_hp(left_units),
		"right_hp":    _team_total_hp(right_units),
		"elapsed":     battle_elapsed,
		"left_normal": ln, "left_skill":  ls,
		"right_normal": rn, "right_skill": rs,
		"side_missions": _build_side_mission_report_lines(),
		"log": combat_feed.duplicate()
	}

	if balanced:
		score += 1; fail_streak = 0; round_index += 1
		pending_advance_level = _has_next_level()
		if not pending_advance_level:
			_apply_round_scaling()
		combat_status_label.text = "戰鬥結束：本關平衡成功"
		_show_settlement(_format_success(report), true)
	else:
		fail_streak += 1
		pending_advance_level = false
		combat_status_label.text = "戰鬥結束：本關失衡"
		_show_settlement(_format_failure(report), false)

	_update_header()


func _team_total_hp(units: Array) -> float:
	var t: float = 0.0
	for u in units:
		t += max(0.0, float(u["hp"]))
	return t


func _team_total_max_hp(units: Array) -> float:
	var t: float = 0.0
	for u in units:
		t += max(1.0, float(u["max_hp"]))
	return t


func _team_avg_mana(units: Array) -> float:
	var total: float = 0.0
	var count: int = 0
	for u in units:
		if bool(u["alive"]):
			total += float(u["mana"])
			count += 1
	if count == 0:
		return 0.0
	return total / float(count)


# ─────────────────── Animations ──────────────────────────────

func _trigger_attack_anim(unit: Dictionary) -> void:
	unit["attack_anim"] = ATTACK_ANIM_DUR

func _trigger_hit_anim(unit: Dictionary) -> void:
	unit["hit_anim"] = HIT_FLASH_DUR

func _trigger_cast_anim(unit: Dictionary) -> void:
	unit["cast_anim"] = CAST_ANIM_DUR


func _update_all_animations(delta: float) -> void:
	for unit in left_units:
		_tick_unit_anim(unit, delta)
	for unit in right_units:
		_tick_unit_anim(unit, delta)


func _tick_unit_anim(unit: Dictionary, delta: float) -> void:
	var at: float = max(0.0, float(unit["attack_anim"]) - delta)
	var ht: float = max(0.0, float(unit["hit_anim"])    - delta)
	var ct: float = max(0.0, float(unit["cast_anim"])   - delta)
	unit["attack_anim"] = at
	unit["hit_anim"]    = ht
	unit["cast_anim"]   = ct

	var sprite: Sprite3D = unit["sprite"]
	var is_stunned: bool = float(unit.get("stun_timer", 0.0)) > 0.0
	var phase: int = int(unit.get("phase", 1))

	if not bool(unit["alive"]):
		if bool(unit.get("escaped", false)):
			sprite.modulate = Color(0.5, 1.0, 0.55, 0.3)
		else:
			sprite.modulate = Color(0.38, 0.38, 0.38, 0.5)
	elif is_stunned:
		sprite.modulate = Color(1.0, 1.0, 0.25, 1.0)
	elif phase == 2:
		sprite.modulate = Color(1.0, 0.78, 0.3, 0.85) if ht <= 0.0 else Color(1.0, 0.5, 0.1, 0.9)
	elif ht > 0.0:
		sprite.modulate = Color(1.0, 0.52, 0.52, 1.0)
	else:
		sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)

	var aura: MeshInstance3D = unit["aura"]
	var amat: StandardMaterial3D = aura.material_override
	var c: Color = amat.albedo_color
	amat.albedo_color = Color(c.r, c.g, c.b, 0.62 if ct > 0.0 else 0.0)


# ─────────────────── UI ──────────────────────────────────────

func _spawn_setup_units() -> void:
	_clear_setup_units()
	for team_id in ["left", "right"]:
		var team_tokens: Array = []
		for i in range(_get_team_size(team_id)):
			var pd: Dictionary = unit_positions[team_id][i]
			var sd: Dictionary = _get_team_slot_stats(team_id, i)
			var wx: float = float(pd["x"])
			var wz: float = float(pd["z"])
			var wy: float = _surface_y(wx, wz) + 1.1
			var color: Color = _unit_color(team_id, sd)
			var token: Dictionary = _create_setup_unit(color, team_id, i, Vector3(wx, wy, wz))
			var is_hero: bool = _is_hero_stats(sd)
			var setup_radius: float = float(sd.get("collision_radius", 0.75))
			if is_hero:
				setup_radius *= HERO_COLLISION_RADIUS_SCALE
				token["sprite"].scale = Vector3.ONE * HERO_VISUAL_SCALE
			token["collision_radius"] = setup_radius
			_set_collision_ring_radius(token.get("collision_ring", null), float(token["collision_radius"]))
			token["root"].position = _resolve_unit_overlap(token["root"].position, token["collision_radius"], team_tokens, token["root"])
			team_tokens.append(token)
		setup_tokens[team_id] = team_tokens
	_set_selected_unit("", -1)


func _is_minion_character_id(character_id: String) -> bool:
	return character_id == "fighter_basic" or character_id == "archer_basic"


func _is_hero_stats(stats: Dictionary) -> bool:
	var cid: String = String(stats.get("character_id", ""))
	if cid == "":
		return false
	return not _is_minion_character_id(cid)


func _clear_setup_units() -> void:
	for team_id in ["left", "right"]:
		var team_tokens: Array = setup_tokens[team_id]
		for token in team_tokens:
			var root: Node3D = token["root"]
			if is_instance_valid(root):
				root.queue_free()
		team_tokens.clear()
		setup_tokens[team_id] = []
	dragging_unit = false
	drag_candidate = false
	drag_pick_offset = Vector2.ZERO
	drag_group_offsets.clear()
	drag_plane_y = 0.0
	box_select_candidate = false
	box_selecting = false
	_set_selection_box_visible(false)
	selected_units.clear()
	_set_selected_unit("", -1)


func _create_setup_unit(color: Color, team_id: String, unit_index: int, start_pos: Vector3) -> Dictionary:
	var root := Node3D.new()
	root.position = start_pos
	map_pivot.add_child(root)

	var sprite := Sprite3D.new()
	sprite.texture = _make_fighter_texture(color)
	sprite.pixel_size = 0.018
	sprite.centered = true
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(sprite)

	var aura := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.52
	cyl.bottom_radius = 0.64
	cyl.height = 0.07
	aura.mesh = cyl
	aura.position = Vector3(0, -0.95, 0)
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(color.r, color.g, color.b, 0.16)
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura.material_override = amat
	root.add_child(aura)
	var collision_ring := _create_collision_ring_mesh(color, 0.75, COLLISION_RING_ALPHA + 0.08)
	root.add_child(collision_ring)

	# Hover / select outer ring
	var ring := MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = 0.80
	rcyl.bottom_radius = 0.80
	rcyl.height = 0.06
	ring.mesh = rcyl
	ring.position = Vector3(0, -0.93, 0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 1.0, 1.0, 0.0)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rmat
	root.add_child(ring)

	return {
		"root": root,
		"sprite": sprite,
		"aura": aura,
		"collision_ring": collision_ring,
		"ring": ring,
		"team": team_id,
		"index": unit_index,
		"collision_radius": 0.75,
	}


func _try_select_or_begin_drag(mouse_pos: Vector2, ctrl_pressed: bool = false) -> void:
	var pick: Dictionary = _pick_setup_unit_by_screen(mouse_pos)
	var best_team: String = String(pick["team"])
	var best_idx: int = int(pick["index"])

	if best_idx >= 0:
		if ctrl_pressed:
			var same_role_units: Array = _get_same_role_units_in_team(best_team, best_idx)
			_set_selected_units(same_role_units, best_team, best_idx)
		elif not _is_unit_selected(best_team, best_idx):
			_set_selected_units([{"team": best_team, "index": best_idx}], best_team, best_idx)
		else:
			_set_selected_unit(best_team, best_idx)
		if selected_units.is_empty():
			selected_units = [{"team": best_team, "index": best_idx}]
		dragging_unit = false
		drag_candidate = true
		box_select_candidate = false
		box_selecting = false
		_set_selection_box_visible(false)
		drag_start_mouse = mouse_pos
		drag_pick_offset = Vector2.ZERO
		drag_group_offsets.clear()
		var team_tokens: Array = setup_tokens[best_team]
		for token in team_tokens:
			if int(token["index"]) == best_idx:
				var root: Node3D = token["root"]
				drag_plane_y = root.global_position.y
				break
		var hit: Dictionary = _mouse_to_world(mouse_pos, drag_plane_y)
		if bool(hit["ok"]):
			var local_hit: Vector3 = map_pivot.to_local(hit["pos"])
			_prepare_group_drag_offsets(local_hit)
	else:
		dragging_unit = false
		drag_candidate = false
		drag_group_offsets.clear()
		drag_pick_offset = Vector2.ZERO
		drag_plane_y = 0.0
		box_select_candidate = true
		box_selecting = false
		box_select_start_mouse = mouse_pos
		box_select_current_mouse = mouse_pos
		_set_selection_box_visible(false)


func _get_same_role_units_in_team(team_id: String, source_index: int) -> Array:
	var picked: Array = []
	if team_id == "" or source_index < 0:
		return picked
	var source_stats: Dictionary = _get_team_slot_stats(team_id, source_index)
	var source_role: String = String(source_stats.get("role", "fighter"))
	for i in range(_get_team_size(team_id)):
		var stats: Dictionary = _get_team_slot_stats(team_id, i)
		if String(stats.get("role", "fighter")) != source_role:
			continue
		picked.append({"team": team_id, "index": i})
	return picked


func _pick_setup_unit_by_screen(mouse_pos: Vector2) -> Dictionary:
	var best_team: String = ""
	var best_idx: int = -1
	var best_px: float = UNIT_PICK_TOLERANCE_PX

	for team_id in ["left", "right"]:
		var team_tokens: Array = setup_tokens[team_id]
		for token in team_tokens:
			var root: Node3D = token["root"]
			if root == null or not is_instance_valid(root):
				continue
			if battle_camera.is_position_behind(root.global_position):
				continue
			var screen_pos: Vector2 = battle_camera.unproject_position(root.global_position)
			var dpx: float = screen_pos.distance_to(mouse_pos)
			if dpx < best_px:
				best_px = dpx
				best_team = team_id
				best_idx = int(token["index"])

	return {"team": best_team, "index": best_idx}


func _drag_selected_unit(mouse_pos: Vector2) -> void:
	if selected_index < 0 or selected_team == "":
		return
	var hit: Dictionary = _mouse_to_world(mouse_pos, drag_plane_y)
	if not bool(hit["ok"]):
		return

	var world: Vector3 = hit["pos"]
	var local_hit: Vector3 = map_pivot.to_local(world)
	if drag_group_offsets.is_empty():
		_prepare_group_drag_offsets(local_hit)
	for item in selected_units:
		var team_id: String = String(item.get("team", ""))
		var unit_index: int = int(item.get("index", -1))
		if team_id == "" or unit_index < 0:
			continue
		var key: String = _selection_key(team_id, unit_index)
		var offset: Vector2 = drag_group_offsets.get(key, Vector2.ZERO)
		var new_x: float = local_hit.x + offset.x
		var new_z: float = local_hit.z + offset.y
		var x_range: Vector2 = _get_setup_x_range(team_id)
		var z_range: Vector2 = _get_setup_z_range()
		new_x = clamp(new_x, x_range.x, x_range.y)
		new_z = clamp(new_z, z_range.x, z_range.y)
		_set_unit_position(team_id, unit_index, new_x, new_z)


func _mouse_to_world(mouse_pos: Vector2, plane_y: float = 0.0) -> Dictionary:
	var origin: Vector3 = battle_camera.project_ray_origin(mouse_pos)
	var dir: Vector3 = battle_camera.project_ray_normal(mouse_pos)
	if absf(dir.y) <= EPSILON:
		return {"ok": false, "pos": Vector3.ZERO}
	var t: float = (plane_y - origin.y) / dir.y
	if t < 0.0:
		return {"ok": false, "pos": Vector3.ZERO}
	var p: Vector3 = origin + dir * t
	return {"ok": true, "pos": p}


func _set_selected_unit(team_id: String, unit_index: int) -> void:
	selected_team = team_id
	selected_index = unit_index
	if team_id == "" or unit_index < 0:
		selected_units.clear()
	_update_setup_highlight()
	_update_unit_menu()


func _selection_key(team_id: String, unit_index: int) -> String:
	return "%s:%d" % [team_id, unit_index]


func _is_unit_selected(team_id: String, unit_index: int) -> bool:
	for item in selected_units:
		if String(item.get("team", "")) == team_id and int(item.get("index", -1)) == unit_index:
			return true
	return false


func _set_selected_units(units: Array, focus_team: String = "", focus_index: int = -1) -> void:
	selected_units = []
	for item in units:
		var team_id: String = String(item.get("team", ""))
		var unit_index: int = int(item.get("index", -1))
		if team_id == "" or unit_index < 0:
			continue
		if _is_unit_selected(team_id, unit_index):
			continue
		selected_units.append({"team": team_id, "index": unit_index})
	if selected_units.is_empty():
		_set_selected_unit("", -1)
		return
	if focus_team != "" and focus_index >= 0 and _is_unit_selected(focus_team, focus_index):
		_set_selected_unit(focus_team, focus_index)
		return
	var first: Dictionary = selected_units[0]
	_set_selected_unit(String(first.get("team", "")), int(first.get("index", -1)))


func _prepare_group_drag_offsets(local_hit: Vector3) -> void:
	drag_group_offsets.clear()
	for item in selected_units:
		var team_id: String = String(item.get("team", ""))
		var unit_index: int = int(item.get("index", -1))
		if team_id == "" or unit_index < 0:
			continue
		var pd: Dictionary = unit_positions[team_id][unit_index]
		var offset := Vector2(float(pd["x"]) - local_hit.x, float(pd["z"]) - local_hit.z)
		drag_group_offsets[_selection_key(team_id, unit_index)] = offset
	if not selected_units.is_empty():
		var first: Dictionary = selected_units[0]
		var fp: Dictionary = unit_positions[String(first.get("team", ""))][int(first.get("index", -1))]
		drag_pick_offset = Vector2(float(fp["x"]) - local_hit.x, float(fp["z"]) - local_hit.z)


func _get_box_select_rect() -> Rect2:
	var p1: Vector2 = box_select_start_mouse
	var p2: Vector2 = box_select_current_mouse
	var min_x: float = min(p1.x, p2.x)
	var min_y: float = min(p1.y, p2.y)
	var max_x: float = max(p1.x, p2.x)
	var max_y: float = max(p1.y, p2.y)
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))


func _set_selection_box_visible(v: bool) -> void:
	if selection_box_rect != null:
		selection_box_rect.visible = v


func _update_selection_box_visual() -> void:
	if selection_box_rect == null:
		return
	var rect: Rect2 = _get_box_select_rect()
	selection_box_rect.offset_left = rect.position.x
	selection_box_rect.offset_top = rect.position.y
	selection_box_rect.offset_right = rect.position.x + rect.size.x
	selection_box_rect.offset_bottom = rect.position.y + rect.size.y
	selection_box_rect.visible = true


func _finish_box_select() -> void:
	if not box_selecting:
		_set_selected_unit("", -1)
		return
	var rect: Rect2 = _get_box_select_rect()
	if rect.size.x < DRAG_START_THRESHOLD_PX and rect.size.y < DRAG_START_THRESHOLD_PX:
		_set_selected_unit("", -1)
		return
	var picked: Array = []
	for team_id in ["left", "right"]:
		for token in setup_tokens[team_id]:
			var root: Node3D = token["root"]
			if root == null or not is_instance_valid(root):
				continue
			if battle_camera.is_position_behind(root.global_position):
				continue
			var sp: Vector2 = battle_camera.unproject_position(root.global_position)
			if rect.has_point(sp):
				picked.append({"team": team_id, "index": int(token.get("index", -1))})
	_set_selected_units(picked)


func _set_unit_position(team_id: String, unit_index: int, new_x: float, new_z: float) -> void:
	var x_range: Vector2 = _get_setup_x_range(team_id)
	var z_range: Vector2 = _get_setup_z_range()
	var clamped_x: float = clamp(new_x, x_range.x, x_range.y)
	var clamped_z: float = clamp(new_z, z_range.x, z_range.y)
	var snapped_x: float = clamp(_snap_to_setup_grid(clamped_x), x_range.x, x_range.y)
	var snapped_z: float = clamp(_snap_to_setup_grid(clamped_z), z_range.x, z_range.y)
	if _is_setup_cell_occupied(team_id, unit_index, snapped_x, snapped_z):
		return
	var desired_pos: Vector3 = Vector3(snapped_x, _surface_y(snapped_x, snapped_z) + 1.1, snapped_z)
	# Keep setup positions locked to grid cells (one unit per cell), no free sliding.
	var resolved_pos: Vector3 = desired_pos

	unit_positions[team_id][unit_index]["x"] = resolved_pos.x
	unit_positions[team_id][unit_index]["z"] = resolved_pos.z

	var team_tokens: Array = setup_tokens[team_id]
	for token in team_tokens:
		if int(token["index"]) != unit_index:
			continue
		var root: Node3D = token["root"]
		root.position = resolved_pos
		break

	if selected_team == team_id and selected_index == unit_index:
		menu_syncing = true
		unit_menu_x_spin.value = resolved_pos.x
		unit_menu_z_spin.value = resolved_pos.z
		menu_syncing = false


func _get_setup_grid_step() -> float:
	if current_level != null and current_level.tile_size > EPSILON:
		return max(0.5, current_level.tile_size)
	if current_map_scene != null and is_instance_valid(current_map_scene):
		var scene_step: float = float(current_map_scene.get("tile_size"))
		if scene_step > EPSILON:
			return max(0.5, scene_step)
	return 2.0


func _snap_to_setup_grid(value: float) -> float:
	var step: float = _get_setup_grid_step()
	if step <= EPSILON:
		return value
	return round(value / step) * step


func _setup_grid_key(x: float, z: float) -> String:
	var step: float = _get_setup_grid_step()
	var gx: int = int(round(x / step))
	var gz: int = int(round(z / step))
	return "%d:%d" % [gx, gz]


func _is_setup_cell_occupied(ignore_team: String, ignore_index: int, x: float, z: float) -> bool:
	var key: String = _setup_grid_key(x, z)
	for team_id in ["left", "right"]:
		for i in range(_get_team_size(team_id)):
			if team_id == ignore_team and i == ignore_index:
				continue
			var pd: Dictionary = unit_positions[team_id][i]
			if _setup_grid_key(float(pd.get("x", 0.0)), float(pd.get("z", 0.0))) == key:
				return true
	return false


func _update_hover_state(mouse_pos: Vector2) -> void:
	var pick: Dictionary = _pick_setup_unit_by_screen(mouse_pos)
	hover_team = String(pick["team"])
	hover_index = int(pick["index"])


func _update_hover_ring() -> void:
	for team_id in ["left", "right"]:
		var team_tokens: Array = setup_tokens[team_id]
		for token in team_tokens:
			var idx: int = int(token["index"])
			if not token.has("ring"):
				continue
			var ring: MeshInstance3D = token["ring"]
			var rmat: StandardMaterial3D = ring.material_override
			var is_hover: bool = team_id == hover_team and idx == hover_index
			var is_sel: bool = _is_unit_selected(team_id, idx)
			if is_sel:
				rmat.albedo_color = Color(1.0, 1.0, 1.0, 0.90)
			elif is_hover:
				rmat.albedo_color = Color(1.0, 1.0, 0.5, 0.65)
			else:
				rmat.albedo_color = Color(1.0, 1.0, 1.0, 0.0)


func _update_setup_highlight() -> void:
	for team_id in ["left", "right"]:
		var team_tokens: Array = setup_tokens[team_id]
		for token in team_tokens:
			var idx: int = int(token["index"])
			var aura: MeshInstance3D = token["aura"]
			var mat: StandardMaterial3D = aura.material_override
			var c: Color = mat.albedo_color
			var is_sel: bool = _is_unit_selected(team_id, idx)
			mat.albedo_color = Color(c.r, c.g, c.b, 0.70 if is_sel else 0.16)


func _update_unit_menu() -> void:
	if unit_menu_panel == null:
		return
	if selected_team == "" or selected_index < 0:
		unit_menu_panel.visible = false
		return

	unit_menu_panel.visible = true
	var team_name: String = "左方" if selected_team == "left" else "右方"
	var sd: Dictionary = _get_team_slot_stats(selected_team, selected_index)
	unit_menu_title.text = "%s角色 #%d - %s" % [team_name, selected_index + 1, String(sd.get("display_name", "Unit"))]
	menu_syncing = true
	var x_range: Vector2 = _get_setup_x_range(selected_team)
	var z_range: Vector2 = _get_setup_z_range()
	unit_menu_x_spin.min_value = x_range.x
	unit_menu_x_spin.max_value = x_range.y
	unit_menu_x_spin.step = _get_setup_grid_step()
	unit_menu_z_spin.min_value = z_range.x
	unit_menu_z_spin.max_value = z_range.y
	unit_menu_z_spin.step = _get_setup_grid_step()
	var pd: Dictionary = unit_positions[selected_team][selected_index]
	unit_menu_x_spin.value = float(pd["x"])
	unit_menu_z_spin.value = float(pd["z"])
	_update_unit_menu_skill_preview(sd)
	menu_syncing = false
	_update_points_ui()
	_update_unit_menu_follow()


func _update_unit_menu_skill_preview(stats: Dictionary) -> void:
	if unit_menu_skill_damage_value == null or unit_menu_skill_cd_value == null:
		return
	var atk: float = float(stats["atk"])
	var spd: float = max(float(stats["spd"]), 0.2)
	var skill_mult: float = float(stats.get("skill_multiplier", SKILL_MULTIPLIER))
	var hits_for_skill: float = float(max(1, int(stats.get("skill_hits", 5))))
	var skill_damage: float = max(1.0, atk * skill_mult)
	var cooldown_sec: float = hits_for_skill / spd
	unit_menu_skill_damage_value.text = "%.1f (x%.2f)" % [skill_damage, skill_mult]
	unit_menu_skill_cd_value.text = "%.1f 秒 / %d 下普攻" % [cooldown_sec, int(hits_for_skill)]


func _update_unit_menu_follow() -> void:
	if unit_menu_panel == null or not unit_menu_panel.visible:
		return
	if selected_team == "" or selected_index < 0:
		return

	var root: Node3D = _get_selected_setup_root()
	if root == null or not is_instance_valid(root):
		return
	if battle_camera.is_position_behind(root.global_position):
		return

	var anchor_world: Vector3 = root.global_position + Vector3(0.9, 1.7, 0.0)
	var screen_pos: Vector2 = battle_camera.unproject_position(anchor_world)
	var panel_size: Vector2 = unit_menu_panel.size
	if panel_size.x <= 1.0 or panel_size.y <= 1.0:
		panel_size = Vector2(300.0, 300.0)

	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var px: float = clamp(screen_pos.x + 16.0, 8.0, vp_size.x - panel_size.x - 8.0)
	var py: float = clamp(screen_pos.y - panel_size.y - 10.0, 8.0, vp_size.y - panel_size.y - 8.0)

	unit_menu_panel.anchor_left = 0.0
	unit_menu_panel.anchor_top = 0.0
	unit_menu_panel.anchor_right = 0.0
	unit_menu_panel.anchor_bottom = 0.0
	unit_menu_panel.offset_left = px
	unit_menu_panel.offset_top = py
	unit_menu_panel.offset_right = px + panel_size.x
	unit_menu_panel.offset_bottom = py + panel_size.y


func _get_selected_setup_root() -> Node3D:
	if selected_team == "" or selected_index < 0:
		return null
	var team_tokens: Array = setup_tokens[selected_team]
	for token in team_tokens:
		if int(token["index"]) == selected_index:
			return token["root"]
	return null


func _on_unit_menu_x_changed(v: float) -> void:
	if menu_syncing or selected_team == "" or selected_index < 0:
		return
	_set_unit_position(selected_team, selected_index, v, float(unit_positions[selected_team][selected_index]["z"]))


func _on_unit_menu_z_changed(v: float) -> void:
	if menu_syncing or selected_team == "" or selected_index < 0:
		return
	_set_unit_position(selected_team, selected_index, float(unit_positions[selected_team][selected_index]["x"]), v)


func _get_allocated_pts(team: String, role: String, stat: String) -> int:
	if not point_allocations.has(team):
		return 0
	if not point_allocations[team].has(role):
		return 0
	return point_allocations[team][role].get(stat, 0)


func _set_allocated_pts(team: String, role: String, stat: String, pts: int) -> void:
	if not point_allocations.has(team):
		point_allocations[team] = {}
	if not point_allocations[team].has(role):
		point_allocations[team][role] = {}
	point_allocations[team][role][stat] = pts


func _get_total_spent_points() -> int:
	var spent: int = 0
	for team_key in point_allocations.keys():
		var role_allocs: Dictionary = point_allocations[team_key]
		for role_key in role_allocs.keys():
			var stat_allocs: Dictionary = role_allocs[role_key]
			for stat_key in stat_allocs.keys():
				spent += abs(int(stat_allocs[stat_key]))
	return spent


func _can_step_point_delta(current_delta: int, step_dir: int) -> bool:
	var next_delta: int = current_delta + step_dir
	if abs(next_delta) > abs(current_delta):
		return points_remaining > 0
	return true


func _get_adjusted_stat_value(base_stats: Dictionary, stat: String, point_delta: int) -> Variant:
	if stat == "skill_hits":
		return max(1, int(base_stats.get(stat, 5)) + point_delta)
	var base_value: float = float(base_stats.get(stat, 0.0))
	var step: float = float(POINT_STEP[stat])
	var adjusted: float = base_value + float(point_delta) * step
	if stat == "spd":
		return max(0.2, adjusted)
	if stat == "skill_multiplier":
		return max(0.2, adjusted)
	if stat in ["hp", "atk", "def"]:
		return max(1.0, adjusted)
	return adjusted


func _apply_point_delta(team_id: String, unit_index: int, stat: String, step_dir: int) -> void:
	if team_id == "" or unit_index < 0:
		return
	var current_stats: Dictionary = _get_team_slot_stats(team_id, unit_index)
	var stat_group: String = _get_stat_sync_group_key(current_stats)
	var current_delta: int = _get_allocated_pts(team_id, stat_group, stat)
	if not _can_step_point_delta(current_delta, step_dir):
		return
	var next_delta: int = current_delta + step_dir
	var base_stats: Dictionary = _get_base_team_slot_stats(team_id, unit_index)
	var new_value: Variant = _get_adjusted_stat_value(base_stats, stat, next_delta)
	_set_allocated_pts(team_id, stat_group, stat, next_delta)
	points_remaining = TOTAL_BALANCE_POINTS - _get_total_spent_points()
	_set_team_same_role_override(team_id, unit_index, stat, new_value)
	_update_unit_menu_skill_preview(_get_team_slot_stats(team_id, unit_index))
	_update_points_ui()


func _on_point_plus_pressed(stat: String) -> void:
	if selected_team == "" or selected_index < 0:
		return
	_apply_point_delta(selected_team, selected_index, stat, 1)


func _on_point_minus_pressed(stat: String) -> void:
	if selected_team == "" or selected_index < 0:
		return
	_apply_point_delta(selected_team, selected_index, stat, -1)


func _reset_all_points() -> void:
	point_allocations = {}
	points_remaining = TOTAL_BALANCE_POINTS
	_apply_level_team_setup(current_level)
	_spawn_setup_units()
	_update_unit_menu()


func _update_points_ui() -> void:
	if points_remaining_label != null:
		points_remaining_label.text = "剩餘點數: %d / %d" % [points_remaining, TOTAL_BALANCE_POINTS]
	if point_row_labels.is_empty():
		return
	if selected_team == "" or selected_index < 0:
		for stat in POINT_STEP.keys():
			if point_row_labels.has(stat):
				point_row_labels[stat].text = "0 pt"
			if point_row_val_labels.has(stat):
				point_row_val_labels[stat].text = "-"
			if point_row_plus_btns.has(stat):
				point_row_plus_btns[stat].disabled = true
			if point_row_minus_btns.has(stat):
				point_row_minus_btns[stat].disabled = true
		return
	var sd: Dictionary = _get_team_slot_stats(selected_team, selected_index)
	var stat_group: String = _get_stat_sync_group_key(sd)
	for stat in POINT_STEP.keys():
		var pts: int = _get_allocated_pts(selected_team, stat_group, stat)
		if point_row_labels.has(stat):
			point_row_labels[stat].text = "%+d pt" % pts
		if point_row_val_labels.has(stat):
			var val = sd.get(stat, 0.0)
			if stat == "skill_hits":
				point_row_val_labels[stat].text = "%d" % int(val)
			elif stat in ["hp", "atk", "def"]:
				point_row_val_labels[stat].text = "%d" % int(float(val))
			elif stat == "spd":
				point_row_val_labels[stat].text = "%.1f" % float(val)
			else:
				point_row_val_labels[stat].text = "%.2f" % float(val)
		if point_row_plus_btns.has(stat):
			point_row_plus_btns[stat].disabled = not _can_step_point_delta(pts, 1)
		if point_row_minus_btns.has(stat):
			point_row_minus_btns[stat].disabled = not _can_step_point_delta(pts, -1)


func _create_point_row(box: VBoxContainer, label_text: String, stat_key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	box.add_child(row)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(64, 0)
	row.add_child(lbl)
	var minus_btn := Button.new()
	minus_btn.text = "−"
	minus_btn.custom_minimum_size = Vector2(26, 0)
	minus_btn.pressed.connect(_on_point_minus_pressed.bind(stat_key))
	row.add_child(minus_btn)
	point_row_minus_btns[stat_key] = minus_btn
	var pt_lbl := Label.new()
	pt_lbl.text = "0 pt"
	pt_lbl.custom_minimum_size = Vector2(38, 0)
	pt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(pt_lbl)
	point_row_labels[stat_key] = pt_lbl
	var plus_btn := Button.new()
	plus_btn.text = "+"
	plus_btn.custom_minimum_size = Vector2(26, 0)
	plus_btn.pressed.connect(_on_point_plus_pressed.bind(stat_key))
	row.add_child(plus_btn)
	point_row_plus_btns[stat_key] = plus_btn
	var val_lbl := Label.new()
	val_lbl.text = "-"
	val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val_lbl)
	point_row_val_labels[stat_key] = val_lbl


func _create_settlement_overlay(canvas: CanvasLayer) -> void:
	settlement_overlay = Control.new()
	settlement_overlay.anchor_left = 0.0
	settlement_overlay.anchor_top = 0.0
	settlement_overlay.anchor_right = 1.0
	settlement_overlay.anchor_bottom = 1.0
	settlement_overlay.visible = false
	canvas.add_child(settlement_overlay)

	var bg := ColorRect.new()
	bg.anchor_left = 0.0
	bg.anchor_top = 0.0
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	bg.color = Color(0.0, 0.0, 0.0, 0.72)
	settlement_overlay.add_child(bg)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -290.0
	panel.offset_top = -240.0
	panel.offset_right = 290.0
	panel.offset_bottom = 240.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	settlement_overlay.add_child(panel)

	var margin := MarginContainer.new()
	for s in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(s, 20)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	margin.add_child(vbox)

	settlement_text = RichTextLabel.new()
	settlement_text.bbcode_enabled = true
	settlement_text.custom_minimum_size = Vector2(520.0, 360.0)
	settlement_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settlement_text.add_theme_font_size_override("normal_font_size", 15)
	vbox.add_child(settlement_text)

	settlement_continue_btn = Button.new()
	settlement_continue_btn.text = "確認，進入下一回合調整"
	settlement_continue_btn.custom_minimum_size = Vector2(0.0, 50.0)
	settlement_continue_btn.pressed.connect(_on_settlement_continue_pressed)
	vbox.add_child(settlement_continue_btn)


func _show_settlement(text: String, success: bool) -> void:
	if settlement_overlay == null:
		return
	settlement_text.clear()
	settlement_text.append_text(text)
	var btn_text: String
	if success and pending_advance_level and _has_next_level():
		var next_level: LevelDef = levels_db.levels[current_level_index + 1]
		btn_text = "確認，進入下一關：%s" % next_level.display_name
	elif success:
		btn_text = "確認，進入下一回合調整"
	else:
		btn_text = "確認，重新調整本關"
	settlement_continue_btn.text = btn_text
	settlement_overlay.visible = true


func _on_settlement_continue_pressed() -> void:
	settlement_overlay.visible = false
	if pending_advance_level and _has_next_level():
		_load_level_by_index(current_level_index + 1)
		return
	_clear_team(left_units)
	_clear_team(right_units)
	left_units.clear()
	right_units.clear()
	_reset_side_missions_runtime()
	_set_menu_visible(true)
	_spawn_setup_units()
	_show_current_level_message()


func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var panel_height: float = clamp(viewport_size.y * 0.36, 170.0, 300.0)

	var root_margin := MarginContainer.new()
	root_margin.anchor_left = 0.0
	root_margin.anchor_top = 1.0
	root_margin.anchor_right = 1.0
	root_margin.anchor_bottom = 1.0
	root_margin.offset_left = 16
	root_margin.offset_top = -panel_height - 16.0
	root_margin.offset_right = -16
	root_margin.offset_bottom = -16
	root_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(root_margin)
	ui_root_margin = root_margin

	var setup_scroll := ScrollContainer.new()
	setup_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	setup_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	setup_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_margin.add_child(setup_scroll)

	var main_box := VBoxContainer.new()
	main_box.add_theme_constant_override("separation", 12)
	main_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	setup_scroll.add_child(main_box)

	var level_row := HBoxContainer.new()
	level_row.add_theme_constant_override("separation", 8)
	level_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_box.add_child(level_row)
	level_badge_label = Label.new()
	level_badge_label.text = "關卡"
	level_badge_label.custom_minimum_size = Vector2(40, 0)
	level_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	level_row.add_child(level_badge_label)
	level_selector = OptionButton.new()
	level_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_selector.item_selected.connect(_on_level_selected)
	level_row.add_child(level_selector)

	var mission_row := HBoxContainer.new()
	mission_row.add_theme_constant_override("separation", 8)
	mission_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_box.add_child(mission_row)
	var mission_label := Label.new()
	mission_label.text = "支線"
	mission_label.custom_minimum_size = Vector2(40, 0)
	mission_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mission_row.add_child(mission_label)
	var left_tag := Label.new()
	left_tag.text = "左"
	left_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mission_row.add_child(left_tag)
	left_mission_selector = OptionButton.new()
	left_mission_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_mission_selector.item_selected.connect(_on_left_side_mission_selected)
	mission_row.add_child(left_mission_selector)
	var right_tag := Label.new()
	right_tag.text = "右"
	right_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mission_row.add_child(right_tag)
	right_mission_selector = OptionButton.new()
	right_mission_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_mission_selector.item_selected.connect(_on_right_side_mission_selected)
	mission_row.add_child(right_mission_selector)

	combat_status_label = Label.new()
	combat_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combat_status_label.text = "待機中"
	combat_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_box.add_child(combat_status_label)

	run_button = Button.new()
	run_button.text = "開始本回合模擬"
	run_button.custom_minimum_size = Vector2(0, 52)
	run_button.pressed.connect(_on_run_pressed)
	main_box.add_child(run_button)

	unit_menu_panel = _create_unit_menu_panel()
	canvas.add_child(unit_menu_panel)

	_create_settlement_overlay(canvas)

	result_label = RichTextLabel.new()
	result_label.bbcode_enabled = true
	result_label.fit_content = true
	result_label.anchor_left = 0.0
	result_label.anchor_top = 0.0
	result_label.anchor_right = 0.0
	result_label.anchor_bottom = 0.0
	result_label.offset_left = 20
	result_label.offset_top = 20
	result_label.offset_right = 520
	result_label.offset_bottom = 260
	result_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(result_label)

	selection_box_rect = ColorRect.new()
	selection_box_rect.anchor_left = 0.0
	selection_box_rect.anchor_top = 0.0
	selection_box_rect.anchor_right = 0.0
	selection_box_rect.anchor_bottom = 0.0
	selection_box_rect.offset_left = 0.0
	selection_box_rect.offset_top = 0.0
	selection_box_rect.offset_right = 0.0
	selection_box_rect.offset_bottom = 0.0
	selection_box_rect.color = Color(0.55, 0.82, 1.0, 0.22)
	selection_box_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	selection_box_rect.visible = false
	canvas.add_child(selection_box_rect)


func _create_unit_menu_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.anchor_left = 0.0
	panel.anchor_top = 0.0
	panel.anchor_right = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = 24
	panel.offset_top = 24
	panel.offset_right = 324
	panel.offset_bottom = 500
	panel.visible = false

	var margin := MarginContainer.new()
	for s in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(s, 10)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	unit_menu_title = Label.new()
	unit_menu_title.add_theme_font_size_override("font_size", 16)
	box.add_child(unit_menu_title)

	var hint := Label.new()
	hint.text = "拖曳地圖角色，或在此調整座標與屬性"
	hint.modulate = Color(0.85, 0.85, 0.85)
	box.add_child(hint)

	var row_x := HBoxContainer.new()
	row_x.add_theme_constant_override("separation", 8)
	box.add_child(row_x)
	var lbl_x := Label.new()
	lbl_x.text = "X"
	lbl_x.custom_minimum_size = Vector2(26, 0)
	row_x.add_child(lbl_x)
	unit_menu_x_spin = SpinBox.new()
	unit_menu_x_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	unit_menu_x_spin.step = 0.5
	unit_menu_x_spin.min_value = -12.0
	unit_menu_x_spin.max_value = 12.0
	unit_menu_x_spin.value_changed.connect(_on_unit_menu_x_changed)
	row_x.add_child(unit_menu_x_spin)

	var row_z := HBoxContainer.new()
	row_z.add_theme_constant_override("separation", 8)
	box.add_child(row_z)
	var lbl_z := Label.new()
	lbl_z.text = "Z"
	lbl_z.custom_minimum_size = Vector2(26, 0)
	row_z.add_child(lbl_z)
	unit_menu_z_spin = SpinBox.new()
	unit_menu_z_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	unit_menu_z_spin.step = 0.5
	unit_menu_z_spin.min_value = -9.0
	unit_menu_z_spin.max_value = 9.0
	unit_menu_z_spin.value_changed.connect(_on_unit_menu_z_changed)
	row_z.add_child(unit_menu_z_spin)

	var sep_pts := HSeparator.new()
	box.add_child(sep_pts)

	var row_pts_header := HBoxContainer.new()
	row_pts_header.add_theme_constant_override("separation", 8)
	box.add_child(row_pts_header)
	points_remaining_label = Label.new()
	points_remaining_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	points_remaining_label.text = "剩餘點數: %d / %d" % [TOTAL_BALANCE_POINTS, TOTAL_BALANCE_POINTS]
	row_pts_header.add_child(points_remaining_label)
	var reset_btn := Button.new()
	reset_btn.text = "重置"
	reset_btn.pressed.connect(_reset_all_points)
	row_pts_header.add_child(reset_btn)

	_create_point_row(box, "HP", "hp")
	_create_point_row(box, "ATK", "atk")
	_create_point_row(box, "DEF", "def")
	_create_point_row(box, "SPD", "spd")
	_create_point_row(box, "技能倍率", "skill_multiplier")
	_create_point_row(box, "幾下觸發", "skill_hits")

	var sep_skill := HSeparator.new()
	box.add_child(sep_skill)

	var row_skill_damage := HBoxContainer.new()
	row_skill_damage.add_theme_constant_override("separation", 8)
	box.add_child(row_skill_damage)
	var lbl_skill_damage := Label.new()
	lbl_skill_damage.text = "技能傷害"
	lbl_skill_damage.custom_minimum_size = Vector2(72, 0)
	row_skill_damage.add_child(lbl_skill_damage)
	unit_menu_skill_damage_value = Label.new()
	unit_menu_skill_damage_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	unit_menu_skill_damage_value.text = "-"
	row_skill_damage.add_child(unit_menu_skill_damage_value)

	var row_skill_cd := HBoxContainer.new()
	row_skill_cd.add_theme_constant_override("separation", 8)
	box.add_child(row_skill_cd)
	var lbl_skill_cd := Label.new()
	lbl_skill_cd.text = "技能冷卻"
	lbl_skill_cd.custom_minimum_size = Vector2(72, 0)
	row_skill_cd.add_child(lbl_skill_cd)
	unit_menu_skill_cd_value = Label.new()
	unit_menu_skill_cd_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	unit_menu_skill_cd_value.text = "-"
	row_skill_cd.add_child(unit_menu_skill_cd_value)

	return panel


# ─────────────────── UI Helpers ──────────────────────────────

func _on_stat_changed(_v: float) -> void:
	if result_label != null:
		result_label.text = ""


func _on_run_pressed() -> void:
	if battle_running:
		return
	_start_live_battle()


func _update_live_bars() -> void:
	if left_hp_bar == null or right_hp_bar == null or left_skill_bar == null or right_skill_bar == null:
		return
	if left_units.is_empty() or right_units.is_empty():
		left_hp_bar.value = 100; right_hp_bar.value = 100
		left_skill_bar.value = 0; right_skill_bar.value = 0
		return

	left_hp_bar.max_value  = _team_total_max_hp(left_units)
	right_hp_bar.max_value = _team_total_max_hp(right_units)
	left_hp_bar.value  = _team_total_hp(left_units)
	right_hp_bar.value = _team_total_hp(right_units)
	left_skill_bar.value  = _team_avg_mana(left_units)
	right_skill_bar.value = _team_avg_mana(right_units)


func _set_menu_visible(v: bool) -> void:
	if ui_root_margin != null:
		ui_root_margin.visible = v


func _push_feed(line: String) -> void:
	combat_feed.append(line)
	if combat_feed.size() > 14:
		combat_feed.remove_at(0)
	combat_status_label.text = line


func _update_header() -> void:
	if header_label != null:
		if current_level != null and levels_db != null:
			header_label.text = "2.5D 平衡戰棋模擬器 - 關卡 %d/%d: %s" % [current_level_index + 1, levels_db.levels.size(), current_level.display_name]
		else:
			header_label.text = "2.5D 平衡戰棋模擬器"
	if score_label != null:
		score_label.text  = "平衡成功: %d | 連續失衡: %d | 已完成回合: %d" % [score, fail_streak, round_index - 1]


func _show_message(text: String) -> void:
	if result_label != null:
		result_label.clear()
		result_label.append_text(text)


func _stat_label(key: String) -> String:
	match key:
		"hp":  return "生命值 (HP)"
		"atk": return "攻擊力 (ATK)"
		"def": return "防禦力 (DEF)"
		"spd": return "攻速 (SPD)"
		_:     return key


# ─────────────────── Round Results ───────────────────────────

func _format_success(report: Dictionary) -> String:
	var logs: Array = report.get("log", [])
	var side_missions: Array = report.get("side_missions", [])
	var lines: Array[String] = []
	lines.append("[center][color=#63d471][b]平衡成功！勝方僅剩 %d/%d 名仍在戰鬥（<10%%）[/b][/color][/center]" % [report["winner_fighting"], report["winner_survivors"]])
	lines.append("戰鬥時長 %.1f 秒。" % [report["elapsed"]])
	lines.append("左方 戰鬥%d / 撤退%d / 陣亡%d　|　右方 戰鬥%d / 撤退%d / 陣亡%d" % [
		report["left_fighting"], report["left_retreated"], report["left_dead"],
		report["right_fighting"], report["right_retreated"], report["right_dead"]])
	lines.append("左方 普攻 %d / 技能 %d | 右方 普攻 %d / 技能 %d" % [
		report["left_normal"], report["left_skill"],
		report["right_normal"], report["right_skill"]])
	if not side_missions.is_empty():
		lines.append("")
		lines.append("[b]支線任務[/b]")
		for line in side_missions:
			lines.append("- %s" % String(line))
	lines.append("下一回合單位數值會微幅提升，難度上升。")
	lines.append("")
	lines.append("[b]最後 8 筆戰報[/b]")
	for line in _tail(logs, 8):
		lines.append("- %s" % line)
	return "\n".join(lines)


func _format_failure(report: Dictionary) -> String:
	var logs: Array = report.get("log", [])
	var side_missions: Array = report.get("side_missions", [])
	var wf: int = int(report["winner_fighting"])
	var ws: int = int(report["winner_survivors"])
	var title: String = "勝方（存活較多方）仍有 %d/%d 名在戰（≥10%%）" % [wf, ws]

	var lines: Array[String] = []
	lines.append("[center][color=#ff8f70][b]%s[/b][/color][/center]" % title)
	lines.append("戰鬥時長 %.1f 秒。" % [report["elapsed"]])
	lines.append("左方 戰鬥%d / 撤退%d / 陣亡%d　|　右方 戰鬥%d / 撤退%d / 陣亡%d" % [
		report["left_fighting"], report["left_retreated"], report["left_dead"],
		report["right_fighting"], report["right_retreated"], report["right_dead"]])
	lines.append("左方 普攻 %d / 技能 %d | 右方 普攻 %d / 技能 %d" % [
		report["left_normal"], report["left_skill"],
		report["right_normal"], report["right_skill"]])
	if not side_missions.is_empty():
		lines.append("")
		lines.append("[b]支線任務[/b]")
		for line in side_missions:
			lines.append("- %s" % String(line))
	if fail_streak >= 2:
		lines.append("提示：讓勝方的第一血條戰士在戰鬥中耗盡，使其撤退，可降低存活比例。")
	lines.append("")
	lines.append("[b]最後 8 筆戰報[/b]")
	for line in _tail(logs, 8):
		lines.append("- %s" % line)
	return "\n".join(lines)


func _tail(arr: Array, count: int) -> Array:
	if arr.size() <= count:
		return arr
	return arr.slice(arr.size() - count, arr.size())


func _apply_round_scaling() -> void:
	for team_id in ["left", "right"]:
		for i in range(_get_team_size(team_id)):
			var scaled_stats: Dictionary = _get_team_slot_stats(team_id, i)
			scaled_stats["hp"] = float(scaled_stats["hp"]) + 10.0
			scaled_stats["atk"] = float(scaled_stats["atk"]) + 1.8
			scaled_stats["def"] = float(scaled_stats["def"]) + 0.6
			scaled_stats["spd"] = min(5.0, float(scaled_stats["spd"]) + 0.05)
			_apply_slot_stats(team_id, i, scaled_stats)
