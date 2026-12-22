extends Node3D

const Brush = preload("res://game/paper_brush.gd")
const Landscape = preload("res://game/paper_world.gd")
const Runner = preload("res://game/paper_runner.gd")
const PaperPet = preload("res://game/paper_pet.gd")
const VIEW_HEIGHT := 17.8
# Runner speed on the main-menu demo loop.
const RUN_SPEED := 5.5
const STRIDE_LENGTH := 2.22
const OFFSCREEN_MARGIN := 3.5
const ROAD_Z := 8.9
const ROAD_HALF := 2.55
const LAND := Color("#89996d")
const ROAD := Color("#d8b87e")
const GOLD_EDGE := Color("#ecd1a0")
const ROOT := Color("#947750")
const WATER := Color("#608d82")

var camera := Camera3D.new()
var runner := Runner.new()
var pet := PaperPet.new()
var distance := 0.0
var pet_clock := 0.0
var half_frame := 0.0
var swaying_trees: Array[MeshInstance3D] = []


func assemble(land: Landscape) -> void:
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = VIEW_HEIGHT
	camera.near = 0.2
	camera.far = 125.0
	camera.position = Vector3(0, 17.25, 27.0)
	camera.look_at(Vector3(0, 0.12, -5.8))
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color("#a8baa0")
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color("#dbe5cd")
	air.ambient_light_energy = 0.67
	air.fog_enabled = true
	air.fog_mode = Environment.FOG_MODE_DEPTH
	air.fog_light_color = Color("#a3b5a1")
	air.fog_density = 0.72
	air.fog_depth_begin = 37.0
	air.fog_depth_end = 84.0
	air.fog_depth_curve = 1.24
	camera.environment = air
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -36, 0)
	sun.light_color = Color("#ffe1b6")
	sun.light_energy = 1.31
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 59.0
	sun.light_angular_distance = 2.3
	add_child(sun)
	_build_printed_ground(land)
	_place_grove(land)
	add_child(runner)
	runner.assemble(land)
	add_child(pet)
	pet.assemble(land.props.material)
	get_viewport().size_changed.connect(_fit_frame)
	_fit_frame()
	# Start with the character just entering from the left.
	distance = OFFSCREEN_MARGIN - 1.4
	advance(0.0)


func set_active(active: bool) -> void:
	visible = active
	if active:
		camera.make_current()


func advance(delta: float) -> void:
	var span := (half_frame + OFFSCREEN_MARGIN) * 2.0
	distance = fposmod(distance + delta * RUN_SPEED, span)
	var x := distance - span * 0.5
	var road_slope := (_road_center(x + 0.1) - _road_center(x - 0.1)) / 0.2
	runner.position = Vector3(x, 0.042, _road_center(x))
	runner.rotation.y = -PI * 0.5 - atan(road_slope)
	runner.pose(gait_fraction() * TAU, true, 0.0, 0.0)
	pet_clock += delta
	if pet.visible:
		var pet_x := fposmod(distance+2.1,span)-span*0.5
		pet.fly(pet_clock,Vector3(pet_x,1.65,_road_center(pet_x)-0.37),-PI*0.5-0.16)
	var cycle := distance / span * TAU
	for index in swaying_trees.size():
		swaying_trees[index].rotation.z = sin(cycle + index * 1.7) * 0.011


func gait_fraction() -> float:
	return fposmod(distance / STRIDE_LENGTH, 1.0)


func _fit_frame() -> void:
	var frame := get_viewport().get_visible_rect().size
	var new_half := VIEW_HEIGHT * frame.x / maxf(frame.y, 1.0) * 0.5
	if half_frame > 0:
		distance *= (new_half + OFFSCREEN_MARGIN) / (half_frame + OFFSCREEN_MARGIN)
	half_frame = new_half
	advance(0.0)


func _road_center(x: float) -> float:
	return ROAD_Z + 0.29 * sin(x * 0.18) + 0.10 * sin(x * 0.41)


func _ribbon(brush: Brush, left: float, right: float, from: float, to: float, y: float, ink: Color) -> void:
	var points := PackedVector2Array()
	var steps := maxi(1, ceili((right - left) / 1.6))
	for index in range(steps + 1):
		var x := lerpf(left, right, float(index) / steps)
		points.append(Vector2(x, _road_center(x) + from))
	for index in range(steps, -1, -1):
		var x := lerpf(left, right, float(index) / steps)
		points.append(Vector2(x, _road_center(x) + to))
	brush.flat(points, y, ink)


func _build_printed_ground(land: Landscape) -> void:
	var brush := Brush.new()
	brush.rect(-75, -78, 75, 45, -0.042, LAND)
	var rng := RandomNumberGenerator.new()
	rng.seed = 588126
	for index in 54:
		var x := rng.randf_range(-44.0, 44.0)
		var z := rng.randf_range(-33.0, 16.0)
		var tint := LAND.lerp(Color("#677f62") if index % 3 else Color("#b2aa70"), rng.randf_range(0.11, 0.36))
		brush.flat(Brush.oval(Vector2(x, z), Vector2(rng.randf_range(1.1, 5.1), rng.randf_range(0.65, 3.0)), 10),
			-0.037 + index * 0.00013, tint)
	for index in 225:
		var x := rng.randf_range(-37, 37)
		var z := rng.randf_range(-24, 15)
		var tint := LAND.lerp(Color("#eee0ad") if index % 4 else Color("#546f53"), rng.randf_range(0.16, 0.37))
		var mark := Brush.outline([x-0.13,z-0.07,x+0.12,z-0.18,x+0.22,z+0.015,x-0.01,z+0.09])
		brush.flat(mark, -0.026, tint)
	_ribbon(brush, -72, 72, -ROAD_HALF - 0.19, ROAD_HALF + 0.19, -0.016, ROOT)
	_ribbon(brush, -72, 72, -ROAD_HALF, ROAD_HALF, 0.0, ROAD)
	for verge in [-1.0, 1.0]:
		var edge: float = verge * (ROAD_HALF - 0.14)
		_ribbon(brush, -72, 72, edge - 0.045, edge + 0.045, 0.005, GOLD_EDGE)
	for track in [-0.86, 0.86]:
		for index in range(-25, 26):
			var x := float(index) * 1.87
			_ribbon(brush, x, x + 0.57, track - 0.025, track + 0.025, 0.006, ROAD.lerp(GOLD_EDGE, 0.70))
	for index in 123:
		var x := rng.randf_range(-43, 43)
		var z := _road_center(x) + rng.randf_range(-2.28, 2.28)
		var tint := ROAD.lerp(ROOT if index % 3 else GOLD_EDGE, rng.randf_range(0.11, 0.24))
		brush.flat(Brush.outline([x-0.13,z-0.081,x+0.23,z-0.07,x+0.12,z+0.07,x-0.02,z+0.09]), 0.003, tint)
	_print_pond(brush, rng)
	var ground := land.paper_instance(self, brush.mesh(land.props.material), Vector3.ZERO)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _print_pond(brush: Brush, rng: RandomNumberGenerator) -> void:
	var shape := Brush.outline([
		-1.18,-0.14, -0.85,-0.63, -0.37,-0.90, 0.32,-0.85, 0.76,-0.65, 1.11,-0.25,
		1.04,0.21, 0.75,0.59, 0.23,0.83, -0.30,0.77, -0.79,0.55, -1.12,0.21,
	])
	var center := Vector2(11.8, -4.1)
	for layer in 3:
		var factor := 1.0 - layer * 0.09
		var ink: Color = [Color("#b5b48b"), Color("#9ab095"), WATER][layer]
		var placed := Transform2D(-0.13, Vector2(5.5, 3.95) * factor, 0, center) * shape
		brush.flat(placed, -0.020 + float(layer) * 0.003, ink)
	for index in 19:
		var x := center.x + rng.randf_range(-3.5, 3.5)
		var z := center.y + rng.randf_range(-1.8, 1.75)
		var width := rng.randf_range(0.28, 1.22)
		var shape_ink := WATER.lerp(Color("#bacdb1"), rng.randf_range(0.23, 0.55))
		brush.flat(Brush.outline([x-width,z,x-0.16,z-0.11,x+width,z+0.028,x+0.14,z+0.12]), -0.011, shape_ink)


func _place_grove(land: Landscape) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 71142
	for row in 3:
		for index in range(-12, 13):
			var x := float(index) * (4.1 - row * 0.18) + rng.randf_range(-1.65, 1.65)
			var z := -8.7 - row * 5.1 + rng.randf_range(-1.65, 1.65)
			var kind := "maple" if index % 5 == row else "fir"
			_plant(land, kind, rng.randi_range(0, 3), Vector2(x, z), rng.randf_range(0.88, 1.60), rng.randf_range(-0.52, 0.48))
	# All standing scenery remains on the far side of the road.
	for piece in [
		["cabin", 0, -11.3, 0.25, 1.35, -0.27], ["maple", 1, -15.9, -7.1, 1.64, 0.27],
		["fir", 2, -16.7, -2.8, 1.68, -0.28], ["fir", 0, -8.05, -1.37, 1.43, 0.38],
		["fir", 1, -6.4, -3.95, 1.35, -0.30], ["maple", 3, -3.6, -2.86, 1.21, -0.39],
		["cabin", 0, -22.0, -2.1, 1.15, 0.33], ["fir", 3, -21.9, 2.26, 1.55, 0.28],
		["fir", 3, 4.85, -0.68, 1.23, -0.19], ["maple", 0, 9.5, 2.28, 1.74, 0.32],
		["fir", 1, 13.1, -0.42, 1.44, -0.32], ["fir", 0, 15.1, 1.05, 1.66, 0.22],
		["maple", 2, 17.1, -1.92, 1.29, -0.23], ["fir", 2, 20.1, 1.44, 1.40, 0.20],
		["lantern", 0, -8.9, 4.24, 0.91, 0.12], ["lantern", 0, 8.0, 4.6, 0.96, -0.2],
	]:
		var asset := _plant(land, piece[0], piece[1], Vector2(piece[2], piece[3]), piece[4], piece[5])
		if piece[0] == "maple":
			swaying_trees.append(asset)
	for index in 83:
		var x := rng.randf_range(-31, 31)
		var z := rng.randf_range(2.8, 5.75) if index < 58 else rng.randf_range(-1.4, 2.6)
		var kind: String = ["fern", "bloom", "fungi", "fern", "stone"][index % 5]
		_plant(land, kind, rng.randi_range(0, 3), Vector2(x, z), rng.randf_range(0.42, 0.95), rng.randf_range(-0.52, 0.50))


func _plant(land: Landscape, kind: String, variant: int, at: Vector2, scale_by: float, yaw: float) -> MeshInstance3D:
	var plant := land.paper_instance(self, land.props.plant_mesh(kind, variant), Vector3(at.x, 0.0, at.y), Vector3.ONE * scale_by, yaw)
	if at.y < -11.0:
		plant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return plant
