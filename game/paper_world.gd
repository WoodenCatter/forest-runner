extends Node3D

const Brush = preload("res://game/paper_brush.gd")
const Props = preload("res://game/paper_props.gd")
const Route = preload("res://game/paper_route.gd")
const Journey = preload("res://game/paper_journey_scenery.gd")
const Alpine = preload("res://game/paper_alpine.gd")
const SkyScenery = preload("res://game/paper_sky.gd")
const VolcanoScenery = preload("res://game/paper_volcano.gd")
const STEP := Route.TILE_LENGTH
const ROAD_HALF := Route.ROAD_HALF
const LAND := Color("#819c72")
const ROAD := Color("#d9b780")
const FOIL := Color("#edcf9e")
const WET := Color("#4d9493")
const ROOT := Color("#99704b")
const INK := Color("#5b513c")

var props := Props.new()
var journey := Journey.new(props.material)
var alpine := Alpine.new(props.material)
var sky := SkyScenery.new(props.material)
var volcano := VolcanoScenery.new(props.material)
var tiles: Dictionary = {}
var folds: Array[MeshInstance3D] = []
var tile_cursor := -999
var route_seed := 20261123
var course_branch := Route.Branch.SNOW


func set_route_seed(seed_value: int) -> void:
	if route_seed == seed_value:
		return
	route_seed = seed_value
	_clear_tiles()

func set_course_branch(value: int) -> bool:
	var selected := Route.Branch.VOLCANO if value == Route.Branch.VOLCANO else Route.Branch.SNOW
	if selected == course_branch:
		return false
	course_branch = selected
	_clear_tiles()
	return true

func _clear_tiles() -> void:
	for tile in tiles.values():
		remove_child(tile)
		tile.queue_free()
	tiles.clear()
	folds.clear()
	tile_cursor = -999


func update_course(distance: float, wind_time: float, opening: float) -> void:
	var current := floori(distance / STEP)
	if current != tile_cursor:
		tile_cursor = current
		for key in tiles.keys():
			if key < current - 1 or key > current + 4:
				var old: Node3D = tiles[key]
				remove_child(old)
				old.queue_free()
				tiles.erase(key)
		for key in range(current - 1, current + 5):
			if not tiles.has(key):
				tiles[key] = _build_tile(key)
		folds = folds.filter(func(node: MeshInstance3D) -> bool: return is_instance_valid(node) and node.is_inside_tree())
	var runner_xy := Route.course_xy(distance,course_branch)
	for key: int in tiles:
		var start := Route.tile_xy(key,course_branch)
		var origin := start - runner_xy
		tiles[key].transform = Transform3D(Route.tile_basis(key,course_branch),
			Vector3(origin.x, origin.y, distance - key*STEP))
	for node in folds:
		var ahead: float = -node.global_position.z
		var local_open := clampf((opening - float(node.get_meta("delay"))) * 1.17, 0.0, 1.0)
		var advance_open := clampf((89.0 - ahead) / 14.0, 0.0, 1.0)
		var t := minf(local_open, advance_open)
		var ease := 1.0 + 2.30 * pow(t - 1.0, 3.0) + 1.30 * pow(t - 1.0, 2.0)
		node.rotation.x = -1.56 * (1.0 - ease)
		if t >= 1.0 and ahead < 38.0:
			node.rotation.x += sin(wind_time * 1.55 + node.position.z * 0.51 + node.position.x) * float(node.get_meta("wind"))


func paper_instance(parent: Node3D, mesh: Mesh, at: Vector3, scale_by: Vector3 = Vector3.ONE, yaw: float = 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.scale = scale_by
	node.rotation.y = yaw
	parent.add_child(node)
	return node


func _build_tile(key: int) -> Node3D:
	var tile := Node3D.new()
	tile.position.z = -key * STEP
	add_child(tile)
	var rng := RandomNumberGenerator.new()
	rng.seed = (2449 + (key + 3) * 1739) ^ (route_seed ^ 20261123)
	var ground := Brush.new()
	var section := Route.section_for_tile(key,course_branch)
	match section:
		Route.Section.VILLAGE:
			_village(tile, ground, key, rng)
		Route.Section.MARSH_APPROACH:
			journey.marsh_approach(self, tile, ground, rng, LAND, ROAD)
			journey.marsh_section(self, tile, ground, key, -Route.SURFACE_JOIN, -STEP, rng)
			journey.shore_fringe(self, tile, ground, -Route.SURFACE_JOIN, -1.0)
		Route.Section.MARSH:
			journey.marsh_section(self, tile, ground, key, 0.0, -STEP, rng)
		Route.Section.TOWN_GATE:
			journey.marsh_section(self, tile, ground, key, 0.0, -4.0, rng, false)
			journey.river_crossing(self, tile, ground, key, rng, true)
		Route.Section.TOWN:
			journey.town_section(self, tile, ground, key, 0.0, -STEP, rng, false)
		Route.Section.FOREST_RIVER:
			journey.river_crossing(self, tile, ground, key, rng, false)
		Route.Section.FOREST, Route.Section.SNOW_PASS, Route.Section.SNOWFIELD:
			if key in [Route.SNOW_LIP_TILE-2,Route.SNOW_LIP_TILE-1]:
				sky.cloud_approach(ground, rng)
			alpine.section(self,tile,ground,key,rng,Route.habitat_at(key*STEP,course_branch),course_branch)
			if key in [Route.FORK_TILE,Route.FORK_TILE+1]:
				_forest_fork(tile,ground,key)
		Route.Section.RUINS, Route.Section.STARS:
			sky.section(self, tile, ground, key, rng, key >= Route.STARS_TILE)
		Route.Section.ASH_PASS, Route.Section.LAVA_PLATEAU, Route.Section.MAGMA_LAKE, Route.Section.REBIRTH:
			volcano.section(self,tile,ground,key,rng,section)
	paper_instance(tile, ground.mesh(props.material), Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return tile

func _forest_fork(tile: Node3D, ground: Brush, key: int) -> void:
	var other := Route.Branch.VOLCANO if course_branch == Route.Branch.SNOW else Route.Branch.SNOW
	var local_start := Route.tile_xy(key,other).x-Route.tile_xy(key,course_branch).x
	var local_end := Route.tile_xy(key+1,other).x-Route.tile_xy(key+1,course_branch).x
	var ink := Color("#a98e6d") if other == Route.Branch.VOLCANO else Color("#a7a195")
	var edge := Brush.outline([local_start-4.9,0,local_start+4.9,0,local_end+4.9,-STEP,local_end-4.9,-STEP])
	ground.flat(edge,-0.007,ink.darkened(0.25))
	ground.flat(Brush.outline([local_start-4.64,0,local_start+4.64,0,local_end+4.64,-STEP,local_end-4.64,-STEP]),0.002,ink)
	for step in 16:
		var at := -1.10-step*2.0
		var x := lerpf(local_start,local_end,-at/STEP)
		for rail: float in [-1.6,1.6]:
			ground.rect(x+rail-0.048,at-0.59,x+rail+0.048,at,0.006,ink.lightened(0.48))
	if key == Route.FORK_TILE + 1:
		var x := lerpf(local_start,local_end,9.0/STEP)*0.5
		paper_instance(tile,volcano.mesh_for("fork_sign"),Vector3(x,0,-9.0),Vector3.ONE*1.42)

func _village(tile: Node3D, ground: Brush, key: int, rng: RandomNumberGenerator) -> void:
	var has_bridge := key == Route.FIRST_BRIDGE_TILE
	if has_bridge:
		_ground_patch(ground, 0.0, -Route.NEAR_BANK, rng)
		_ground_patch(ground, -Route.FAR_BANK, -STEP, rng)
		_river(ground, rng)
		_bridge(tile)
	else:
		_ground_patch(ground, 0.0, -STEP, rng)
	var cottages: Array[Vector2] = []
	match key:
		0: cottages.assign([Vector2(10.15,-14.6),Vector2(-13.7,-24.2)])
		2: cottages.assign([Vector2(-11.4,-12.4),Vector2(18.3,-23.3)])
		4: cottages.assign([Vector2(10.7,-21.2),Vector2(-15.2,-12.1)])
		5: cottages.assign([Vector2(-11.1,-21.0)])
	for sign_x in [-1, 1]:
		for index in 19:
			var z := -float(index % 7) * 4.6 - rng.randf_range(0.7, 3.9)
			if has_bridge and z < -8.7 and z > -32.4:
				continue
			var x: float = (rng.randf_range(7.2, 12.8) if index < 7 else rng.randf_range(13.0, 41.0)) * sign_x
			if _near_cottage(cottages, Vector2(x, z), Vector2(7.5, 6.8)):
				continue
			var kind := "maple" if (index % 7 == 2 or (key >= 7 and index % 4 == 0)) else "fir"
			var scale := rng.randf_range(0.94, 1.75)
			if absf(x) > 23:
				scale *= 1.25
			_shadow(ground, x, z, scale * 1.1, scale * 0.74)
			_plant(tile, kind, rng.randi_range(0, 3), x, z, scale, rng.randf_range(-0.53, 0.53), 0.013)
		for index in 29:
			var z := rng.randf_range(-STEP, 0)
			if has_bridge and z < -10.5 and z > -30.8:
				continue
			var x: float = rng.randf_range(5.17, 11.2 if index < 21 else 29) * sign_x
			if _near_cottage(cottages, Vector2(x, z), Vector2(3.8, 4.5)):
				continue
			var kind: String = ["fern", "fern", "stone", "fungi", "bloom", "fern"][index % 6]
			var scale := rng.randf_range(0.42, 1.04)
			_shadow(ground, x, z, scale * 0.63, scale * 0.43)
			_plant(tile, kind, rng.randi_range(0, 3), x, z, scale, rng.randf_range(-0.48, 0.48), 0.025 if kind == "fern" else 0.007)
		for index in 4:
			var z := -3.0 - 8.7 * index
			if has_bridge and z < -10.5 and z > -30.8:
				continue
			var x: float = 5.55 * sign_x
			var kind := "lantern" if index == 1 and key % 3 == 0 else "bloom"
			_plant(tile, kind, index % 3, x, z, 1.0, 0.13 * sign_x, 0.013)
	for parcel in cottages:
		var side := signf(parcel.x)
		_plant(tile, "cabin", 0, parcel.x, parcel.y, 1.34 if absf(parcel.x) < 11.5 else 1.13, -0.32 * side, 0.0)
		_plant(tile, "maple", 1, parcel.x + side * 7.6, parcel.y - 1.8, 1.38, -0.42, 0.014)
	journey.village_dressing(self, tile, ground, cottages, rng)
	if key == 0:
		_plant(tile, "maple", 0, -8.3, 0.0, 1.55, 0.34, 0.008)
		_plant(tile, "fungi", 0, -6.4, -4.0, 1.17, 0.05, 0.016)
		_plant(tile, "lantern", 0, 5.02, -0.5, 1.16, 0.04, 0.0)


func _near_cottage(cottages: Array[Vector2], at: Vector2, clearance: Vector2) -> bool:
	for cottage in cottages:
		var gap := (cottage - at).abs()
		if gap.x < clearance.x and gap.y < clearance.y:
			return true
	return false


func _plant(tile: Node3D, kind: String, variant: int, x: float, z: float, size: float, yaw: float, wind: float) -> void:
	var shadow := kind in ["fir", "maple", "cabin", "lantern"] and absf(x) < 19.5
	place_prop(tile, props.plant_mesh(kind, variant), Vector3(x, 0.005, z), size, yaw, wind, shadow)


func place_prop(tile: Node3D, mesh: Mesh, position: Vector3, size: float, yaw: float, wind: float, shadow: bool) -> void:
	var node := paper_instance(tile, mesh, position, Vector3.ONE * size, yaw)
	node.set_meta("delay", 0.07 + absf(fmod(position.z + 0.38 * position.x, 14.0)) * 0.047)
	node.set_meta("wind", wind)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	folds.append(node)


func _ground_patch(brush: Brush, z_near: float, z_far: float, rng: RandomNumberGenerator, land_ink: Color = LAND) -> void:
	brush.rect(-57.0, z_far, 57.0, z_near, -0.028, land_ink)
	var span := z_near - z_far
	for index in 23:
		var x := rng.randf_range(5.8, 42.0) * (-1 if index % 2 == 0 else 1)
		var depth := minf(span * 0.29, rng.randf_range(1.0, 4.8))
		var z := rng.randf_range(z_far + depth, z_near - depth)
		brush.flat(Brush.oval(Vector2(x, z), Vector2(rng.randf_range(1.5, 5.5), depth), rng.randi_range(7, 12)), -0.023 + index * 0.00037, land_ink.lerp(Props.MOSS if index % 3 else Props.LIME, rng.randf_range(0.22, 0.46)))
	for index in 105:
		var x := rng.randf_range(5.0, 27.0) * (-1 if index % 2 == 0 else 1)
		var z := rng.randf_range(z_far + 0.21, z_near - 0.21)
		var mark := Brush.outline([x-0.14,z-0.10, x+0.07,z-0.15, x+0.22,z-0.015, x-0.05,z+0.10])
		var tint := land_ink.lerp(Props.CREAM if index % 4 == 0 else Props.MOSS, rng.randf_range(0.16, 0.38))
		brush.flat(mark, -0.011, tint)
	brush.rect(-ROAD_HALF - 0.18, z_far, ROAD_HALF + 0.18, z_near, -0.006, ROOT)
	brush.rect(-ROAD_HALF, z_far, ROAD_HALF, z_near, 0.0, ROAD)
	_road_print(brush, z_near, z_far, 0.003, false, rng)


func _road_print(brush: Brush, near_z: float, far_z: float, y: float, on_deck: bool, rng: RandomNumberGenerator) -> void:
	var edge_ink := FOIL if not on_deck else Color("#d6b489")
	for x in [-ROAD_HALF + 0.18, ROAD_HALF - 0.18]:
		brush.rect(x - 0.038, far_z, x + 0.038, near_z, y, edge_ink)
	for lane_line in [-1.60, 1.60]:
		var cursor := near_z - 0.48
		while cursor - 0.56 > far_z:
			brush.rect(lane_line - 0.052, cursor - 0.56, lane_line + 0.052, cursor, y + 0.001, edge_ink.lightened(0.16))
			cursor -= 1.64
	if on_deck:
		return
	for index in 37:
		var x := rng.randf_range(-4.25, 4.25)
		var z := rng.randf_range(far_z + 0.20, near_z - 0.20)
		var len_x := rng.randf_range(0.04, 0.18)
		var mark := Brush.outline([x-len_x,z+0.10,x+len_x,z+0.06,x+len_x*1.35,z-0.02,x-0.07,z-0.09])
		brush.flat(mark, y, ROAD.lerp(ROOT if index % 2 == 0 else FOIL, 0.33))


func _shadow(brush: Brush, x: float, z: float, w: float, d: float) -> void:
	brush.flat(Brush.oval(Vector2(x + 0.18, z - 0.09), Vector2(w, d), 10), -0.005, LAND.lerp(Props.DEEP, 0.37))
	brush.flat(Brush.oval(Vector2(x, z), Vector2(w * 0.67, d * 0.68), 10), -0.003, LAND.lerp(Props.DEEP, 0.49))


func _river(brush: Brush, rng: RandomNumberGenerator) -> void:
	brush.rect(-57, -30.0, 57, -12.0, -0.70, WET)
	for side in [-1, 1]:
		var bank_z: float = -21.0 + 9.0 * side
		for index in range(-14, 14):
			var x := index * 4.08
			var start: float = bank_z - side * 0.23
			var rim := Brush.outline([x,start, x+4.08,start, x+4.08,bank_z-side*0.93, x+3.21,bank_z-side*1.27, x+2.05,bank_z-side*0.99, x+1.16,bank_z-side*1.63,x,bank_z-side*0.93])
			brush.flat(rim, -0.48, Color("#94b2a0"))
			brush.rect(x, minf(bank_z + side * 0.12, bank_z - side * 0.65), x + 4.08, maxf(bank_z + side * 0.12, bank_z - side * 0.65), -0.19, ROOT)
			if index in [-2, -1, 0, 1]:
				continue
			var wave: float = bank_z - side * (0.37 + sin(float(index) * 2.31) * 0.32)
			var upper := Brush.outline([x,bank_z + side * 0.12,x+4.08,bank_z + side * 0.12,x+4.08,wave,x+3.35,wave-side*0.39,x+2.20,wave-side*0.64,x+0.84,wave-side*0.29,x,wave])
			brush.flat(upper, -0.035, LAND.lerp(FOIL, 0.11))
	for index in 125:
		var x := rng.randf_range(-47, 47)
		var z := rng.randf_range(-28.0, -14.0)
		var span := rng.randf_range(0.35, 2.4)
		var shade := WET.lerp(Color("#b6d5be") if index % 3 else Color("#367872"), rng.randf_range(0.21, 0.68))
		var slip := Brush.outline([x-span,z,x-span*0.38,z-0.14,x+span*0.46,z-0.08,x+span,z+0.08,x+0.12*span,z+0.13])
		brush.flat(slip, -0.694 + (index % 8) * 0.0005, shade)


func _bridge(tile: Node3D) -> void:
	var bridge := Brush.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7331
	var deck := Color("#ab7754")
	bridge.box(Vector3(0,-0.32,-21.0), Vector3(9.8,0.32,18.26), ROOT.darkened(0.26))
	for board in 21:
		var z := -12.42 - 0.858 * board
		var tint := deck.lerp(FOIL, rng.randf_range(0.05, 0.45))
		bridge.box(Vector3(0,-0.078,z), Vector3(9.74,0.19,0.83), tint)
	for z in [-12.0, -30.0]:
		bridge.box(Vector3(0,-0.053,z), Vector3(9.72,0.12,0.13), deck)
	for side in [-1, 1]:
		var x: float = side * 4.86
		bridge.box(Vector3(x,0.75,-21.0), Vector3(0.19,0.14,18.0), Props.BARK.lightened(0.22))
		bridge.box(Vector3(x,0.34,-21.0), Vector3(0.106,0.10,18.0), Props.BARK)
		for index in 9:
			var z := -12.1 - index * 2.23
			bridge.box(Vector3(x,0.36,z), Vector3(0.21,0.96,0.25), Props.BARK)
			bridge.box(Vector3(x,0.85,z), Vector3(0.26,0.08,0.29), Props.CREAM.darkened(0.28))
		for z in [-11.55,-30.47]:
			_plant(tile, "lantern", 1, x * 1.09, z, 1.15, 0.0, 0.0)
			_plant(tile, "flag", 0 if side == -1 else 1, x * 1.24, z - 0.30, 1.13, 0.0, 0.018)
	_road_print(bridge, -12.0, -30.0, 0.019, true, rng)
	paper_instance(tile, bridge.mesh(props.material), Vector3.ZERO)
