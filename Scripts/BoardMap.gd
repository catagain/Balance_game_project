extends Node3D

@export var board_width: int = 13
@export var board_depth: int = 11
@export var tile_size: float = 2.0
@export var tile_box_size: Vector3 = Vector3(1.85, 0.35, 1.85)
@export var height_amp_x: float = 0.35
@export var height_amp_z: float = 0.25
@export var freq_x: float = 0.45
@export var freq_z: float = 0.6
@export var offset_x: float = 0.0
@export var offset_z: float = 0.0
@export var base_color: Color = Color(0.18, 0.24, 0.30)
@export var height_tint: Color = Color(0.16, 0.10, 0.08)
@export var middle_obstacles_enabled: bool = true
@export var obstacle_count: int = 5
@export var obstacle_radius: float = 1.55
@export var obstacle_height: float = 2.2
@export var obstacle_spacing: float = 6.0
@export var obstacle_z_step: float = 2.6
@export var obstacle_color: Color = Color(0.38, 0.34, 0.3)

var _obstacle_data: Array = []


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	_obstacle_data.clear()
	for child in get_children():
		if child is MeshInstance3D:
			child.queue_free()

	var start_x: int = -int(floor(float(board_width) * 0.5))
	var start_z: int = -int(floor(float(board_depth) * 0.5))
	for xi in range(board_width):
		for zi in range(board_depth):
			var gx: float = float(start_x + xi)
			var gz: float = float(start_z + zi)
			var tile := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = tile_box_size
			tile.mesh = box
			var h: float = _sample_height_grid(gx, gz)
			tile.position = Vector3(gx * tile_size, h - tile_box_size.y * 0.5, gz * tile_size)
			var mat := StandardMaterial3D.new()
			mat.roughness = 0.9
			mat.albedo_color = Color(
				base_color.r + h * height_tint.r,
				base_color.g + h * height_tint.g,
				base_color.b + h * height_tint.b,
				1.0
			)
			tile.material_override = mat
			add_child(tile)

	_build_middle_obstacles()


func sample_surface_y(world_x: float, world_z: float) -> float:
	return _sample_height_grid(world_x / tile_size, world_z / tile_size)


func get_world_bounds() -> Dictionary:
	var start_x: float = -floor(float(board_width) * 0.5)
	var start_z: float = -floor(float(board_depth) * 0.5)
	var end_x: float = start_x + float(board_width) - 1.0
	var end_z: float = start_z + float(board_depth) - 1.0
	var half: float = tile_size * 0.5
	return {
		"min_x": start_x * tile_size - half,
		"max_x": end_x * tile_size + half,
		"min_z": start_z * tile_size - half,
		"max_z": end_z * tile_size + half
	}


func get_retreat_edges() -> Dictionary:
	var b: Dictionary = get_world_bounds()
	return {
		"left_x": float(b.get("min_x", -15.0)),
		"right_x": float(b.get("max_x", 15.0))
	}


func _sample_height_grid(gx: float, gz: float) -> float:
	return height_amp_x * sin((gx + offset_x) * freq_x) + height_amp_z * cos((gz + offset_z) * freq_z)


func get_obstacle_data() -> Array:
	return _obstacle_data


func is_blocked_point(world_x: float, world_z: float, extra_radius: float = 0.0) -> bool:
	for obstacle in _obstacle_data:
		var ox: float = float(obstacle.get("x", 0.0))
		var oz: float = float(obstacle.get("z", 0.0))
		var rr: float = float(obstacle.get("radius", 0.0)) + extra_radius
		if Vector2(world_x - ox, world_z - oz).length() <= rr:
			return true
	return false


func _build_middle_obstacles() -> void:
	if not middle_obstacles_enabled or obstacle_count <= 0:
		return
	var center_x: float = 0.0
	var start_z: float = -float(obstacle_count - 1) * obstacle_z_step * 0.5
	for i in range(obstacle_count):
		var sign: float = -1.0 if i % 2 == 0 else 1.0
		var ox: float = center_x + sign * obstacle_spacing * 0.5
		var oz: float = start_z + float(i) * obstacle_z_step
		var oy: float = sample_surface_y(ox, oz)
		var rock := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = obstacle_radius * 0.82
		cyl.bottom_radius = obstacle_radius
		cyl.height = obstacle_height
		rock.mesh = cyl
		rock.position = Vector3(ox, oy + obstacle_height * 0.5, oz)
		var mat := StandardMaterial3D.new()
		mat.roughness = 0.95
		mat.albedo_color = obstacle_color
		rock.material_override = mat
		add_child(rock)
		_obstacle_data.append({"x": ox, "z": oz, "radius": obstacle_radius})