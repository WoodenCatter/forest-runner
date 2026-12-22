extends Node3D

const Brush = preload("res://game/paper_brush.gd")
const Landscape = preload("res://game/paper_world.gd")
const Runner = preload("res://game/paper_runner.gd")
const Effects = preload("res://game/paper_effects.gd")
const PaperPet = preload("res://game/paper_pet.gd")
const Model = preload("res://game/run_model.gd")
const Route = preload("res://game/paper_route.gd")
const ThornLayout = preload("res://game/thorn_layout.gd")
const CAMERA_BACK := Vector3(0, 9.65, 10.65)
const CAMERA_TARGET := Vector3(0, 0.33, -13.30)
const CAMERA_COVER := Vector3(3.40, 9.1, 10.65)
const CAMERA_COVER_TARGET := Vector3(0.25, 0.5, -13.30)
const WARN_INK := Color("#aa5c43")

var land := Landscape.new()
var player := Runner.new()
var effects := Effects.new()
var pet := PaperPet.new()
var camera := Camera3D.new()
var obstacle_nodes: Dictionary = {}
var coin_nodes: Dictionary = {}
var pickup_nodes: Dictionary = {}
var fire_nodes: Dictionary = {}
var wing_nodes: Dictionary = {}
var pickup_medallion: Mesh
var fire_pool: Mesh
var wing_token: Mesh
var ember_wing_token: Mesh
var shield := MeshInstance3D.new()
var block_flash_left := 0.0
var hit_left := 0.0
var death_elapsed := 0.0
var phase := 0.0
var opening := 0.0
var running_pose := false
var lean := 0.0
var atmosphere: Environment
var sunlight: DirectionalLight3D
var light_blend := Vector2(-1, -1)
var alpine_blend := Vector3(-1, -1, -1)
var sky_blend := Vector2(-1, -1)
var heat_blend := Vector3(-1,-1,-1)


func _ready() -> void:
	_build_light()
	add_child(land)
	add_child(player)
	player.assemble(land)
	add_child(effects)
	effects.attach_copter(land, player)
	effects.attach_glider(land, player)
	add_child(pet)
	pet.assemble(land.props.material)
	add_child(camera)
	camera.near = 0.16
	camera.far = 135.0
	camera.current = true
	reset_camera()
	_build_shield()
	var mark := Brush.new()
	var border := Brush.oval(Vector2.ZERO, Vector2(0.52, 0.52), 10)
	mark.card(border, 0.045, 0.10, Color("#f1da9c"), Color("#8f692e"))
	pickup_medallion = mark.mesh(land.props.material)
	var pool := Brush.new()
	pool.flat(Brush.oval(Vector2.ZERO, Vector2(1.36, 1.24), 12), 0.014, Color("#baa383"))
	pool.flat(Brush.oval(Vector2.ZERO, Vector2(0.98, 0.89), 10), 0.016, Color("#d5aa73"))
	fire_pool = pool.mesh(land.props.material)
	wing_token = _wing_pickup_mesh(false)
	ember_wing_token = _wing_pickup_mesh(true)


func _wing_pickup_mesh(volcanic: bool) -> Mesh:
	var wings := Brush.new()
	for side: float in [-1, 1]:
		wings.transform = Transform3D(Basis.IDENTITY,Vector3(side*0.18,0.25,0))
		Effects.wing_card(wings,side,volcanic)
	wings.transform = Transform3D.IDENTITY
	var seal := Color("#ffd180") if volcanic else Color("#e1ad65")
	wings.card(Brush.oval(Vector2(0,0.42),Vector2(0.22,0.30),10),0.16,0.14,seal,Color("#8c623c"))
	return wings.mesh(land.props.material)


func sync(model: Model, simulation_delta: float) -> void:
	land.set_route_seed(model.rng.seed)
	if land.set_course_branch(model.branch):
		_clear_item_nodes()
	opening += simulation_delta
	land.update_course(model.distance, model.simulation_time, opening)
	_update_route_light(model.distance,model.is_volcano)
	if not model.dead or death_elapsed <= 0.0:
		player.position = Vector3(model.player_x, model.player_height + 0.04, 0)
		player.rotation.y = Route.course_yaw(model.distance,model.branch)
	if simulation_delta > 0.0:
		var on_ground := model.kite_phase == "none" and model.vault_phase != "jump" and model.wing_flight < 0 and model.island_retry_left <= 0.0
		running_pose = on_ground
		phase = fposmod(phase + simulation_delta * (1.8*model.speed if on_ground else 3.2), TAU)
		var desired := clampf((Model.lane_x(model.lane) - model.player_x) / Model.LANE_WIDTH, -1, 1)
		lean = lerpf(lean, desired, 1.0 - exp(-13.0 * simulation_delta))
		block_flash_left = maxf(0, block_flash_left - simulation_delta)
	if not model.dead:
		player.pose(phase, running_pose, lean, 0)
	hit_left = model.hurt_left
	var pulse := 0.5 + 0.5 * sin(model.simulation_time * 8.0)
	var dye := Color(1, 1, 1, 0)
	if hit_left > 0.0 and not model.dead:
		dye = Color("#c94e37")
		dye.a = minf(0.63, hit_left * 2.15)
	elif model.magnet_left > 0.0 and not model.dead:
		dye = Color("#f6ca51")
		dye.a = (0.24 + 0.23 * pulse) * (1.0 if model.magnet_left > 3.0 else 0.28 + 0.72 * pulse)
	player.tint(dye)
	shield.visible = not model.dead and (model.shield_left > 0.0 or block_flash_left > 0.0)
	if shield.visible:
		var power := 0.42 + 0.58 * pulse if model.shield_left < 3.0 else 1.0
		shield.get_active_material(0).set_shader_parameter("strength", maxf(power, block_flash_left * 3.0))
	sync_pet(model)
	effects.sync_copter(model)
	effects.sync_glider(model)
	_sync_items(model)


func _sync_items(model: Model) -> void:
	var visible_ids := {}
	for descriptor in model.obstacles:
		var z := model.distance - float(descriptor.distance)
		var half_depth := Model.depth_of(descriptor) * 0.5
		if z > 14.0 + half_depth or z < -119.0 - half_depth:
			continue
		var id: int = descriptor.id
		visible_ids[id] = true
		if not obstacle_nodes.has(id):
			obstacle_nodes[id] = _build_obstacle(descriptor)
		obstacle_nodes[id].position = Route.relative_point(model.distance,descriptor.distance,Model.center_x(descriptor),0.009,model.branch)
	_remove_outside(obstacle_nodes, visible_ids)
	visible_ids.clear()
	for token in model.coins:
		var z := model.distance - float(token.distance)
		if token.collected or z > 8.0 or z < -95.0:
			continue
		var id: int = token.id
		visible_ids[id] = true
		if not coin_nodes.has(id):
			var created := land.paper_instance(self, land.props.plant_mesh("coin", 0), Vector3.ZERO)
			created.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			coin_nodes[id] = created
		var node: Node3D = coin_nodes[id]
		var hover := 0.9 + sin(model.simulation_time * 4.4 + id * 0.62) * 0.12
		node.position = Route.relative_point(model.distance,token.distance,Model.lane_x(token.lane),hover,model.branch)
		if model.magnet_left > 0.0:
			var attraction := 1.0 - smoothstep(5.5, 9.5, absf(z))
			node.position = node.position.lerp(Vector3(model.player_x, model.player_height + 1.3, 0), attraction)
		node.rotation.y = model.simulation_time * 1.8 + id * 0.43
	_remove_outside(coin_nodes, visible_ids)
	visible_ids.clear()
	for token in model.pickups:
		var z := model.distance - float(token.distance)
		if token.collected or z > 9.0 or z < -105.0:
			continue
		var id: int = token.id
		visible_ids[id] = true
		if not pickup_nodes.has(id):
			pickup_nodes[id] = _build_pickup(token.kind)
		pickup_nodes[id].position = Route.relative_point(model.distance,token.distance,Model.lane_x(token.lane),1.25 + sin(model.simulation_time*4.0)*0.14,model.branch)
		pickup_nodes[id].rotation.y = sin(model.simulation_time * 2.0) * 0.36
	_remove_outside(pickup_nodes, visible_ids)
	visible_ids.clear()
	var sources := model.water_between(model.distance-3.0,model.distance+89.0) if model.is_volcano else model.fires_between(model.distance-3.0,model.distance+89.0)
	for fire in sources:
		var id: int = fire.id
		visible_ids[id] = true
		if not fire_nodes.has(id):
			var hearth := Node3D.new()
			add_child(hearth)
			if model.is_volcano:
				land.paper_instance(hearth,land.volcano.mesh_for("water"),Vector3.ZERO)
			else:
				land.paper_instance(hearth, fire_pool, Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				land.paper_instance(hearth, land.alpine.mesh_for("fire"), Vector3.ZERO)
			fire_nodes[id] = hearth
		fire_nodes[id].transform = Route.ground_frame(model.distance,fire.distance,Model.lane_x(fire.lane),0.009,model.branch)
		if not model.is_volcano:
			fire_nodes[id].get_child(1).rotation.z = 0.035 * sin(model.simulation_time * 5.0 + id)
	_remove_outside(fire_nodes, visible_ids)
	visible_ids.clear()
	for token in model.wings_between(model.distance - 2.0,model.distance + 93.0):
		var id: int = token.id
		visible_ids[id] = true
		if not wing_nodes.has(id):
			var mesh := ember_wing_token if model.is_volcano else wing_token
			var item := land.paper_instance(self,mesh,Vector3.ZERO,Vector3.ONE*0.67)
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wing_nodes[id] = item
		var hover := 1.16 + sin(model.simulation_time*3.0+id)*0.13
		wing_nodes[id].position = Route.relative_point(model.distance,token.distance,Model.lane_x(token.lane),hover,model.branch)
		wing_nodes[id].rotation.y = sin(model.simulation_time*1.7+id)*0.28
	_remove_outside(wing_nodes,visible_ids)


func _remove_outside(nodes: Dictionary, visible_ids: Dictionary) -> void:
	for id in nodes.keys():
		if not visible_ids.has(id):
			_remove_visual(nodes[id])
			nodes.erase(id)


func _remove_visual(node: Node) -> void:
	remove_child(node)
	node.queue_free()


func _build_pickup(kind: String) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	land.paper_instance(root, pickup_medallion, Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var icon := Sprite3D.new()
	icon.texture = load("res://assets/ui/pickup_%s.svg" % kind)
	icon.pixel_size = 0.85 / icon.texture.get_width()
	icon.position.z = 0.061
	root.add_child(icon)
	return root


func _build_obstacle(descriptor: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "%s_%s" % [descriptor.kind, descriptor.id]
	add_child(root)
	var width := Model.width_of(descriptor)
	var depth := Model.depth_of(descriptor)
	var variant: int = descriptor.get("variant", 0)
	var kind: String = descriptor.kind
	var at: float = descriptor.distance
	var habitat := Route.habitat_at(at,land.course_branch)
	if kind == "lava_pool":
		var pool := land.volcano.road_pool(at,width,depth,variant)
		land.paper_instance(root,pool,Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return root
	elif kind == "thorns" and habitat >= Route.Habitat.TOWN:
		for row in ThornLayout.row_count(depth):
			var z := -depth * 0.5 + ThornLayout.MODULE_SIZE * 0.5 + ThornLayout.row_offset(row, depth)
			var footing := Route.ground_frame(at, at-z,0,0,land.course_branch)
			var rubble := _uneven_ground_mesh(habitat, (row + variant) % 3)
			for lane in Model.lanes_of(descriptor):
				var x := Model.lane_x(lane) - Model.center_x(descriptor)
				var size_ratio := Vector3(1.51,1.2,1.43) if habitat == Route.Habitat.TOWN else Vector3(2.24, 0.76, 1.85) / rubble.get_aabb().size
				var bottom := rubble.get_aabb().position.y * size_ratio.y
				var piece := land.paper_instance(root, rubble, Vector3(x,-bottom,0), size_ratio, sin(row*2.4+variant)*0.24)
				piece.transform = footing * piece.transform
	elif kind == "thorns":
		var patch := Brush.new()
		var stalks := habitat == Route.Habitat.MARSH
		for row in ThornLayout.row_count(depth):
			var z := -depth * 0.5 + ThornLayout.MODULE_SIZE * 0.5 + ThornLayout.row_offset(row, depth)
			var footing := Route.ground_frame(at, at-z,0,0,land.course_branch)
			for lane in Model.lanes_of(descriptor):
				var x := Model.lane_x(lane) - Model.center_x(descriptor)
				for fork in range(-1, 2):
					var offset: float = x + fork * 0.78
					patch.transform = footing * Transform3D(Basis(Vector3.UP, sin(float(fork + row) * 1.51) * 0.54), Vector3(offset, 0, 0))
					var y := 0.72 + 0.12 * cos(float(row + fork))
					if stalks:
						var cane := Color("#758960").lerp(Color("#a1884b"),float((row+fork+3)%3)*0.28)
						patch.laminate(Brush.outline([-0.40,0.02,-0.24,0.37,-0.60,y*0.88,-0.32,y*0.80,-0.07,0.43,
							0.19,y*1.13,0.28,y*1.16,0.25,0.56,0.53,y*0.90,0.55,y*0.62,0.31,0.24,0.44,0.02]),0.061,0.095,cane)
						patch.laminate(Brush.oval(Vector2(0.23,y*1.08),Vector2(0.090,0.16),8),0.080,0.074,Color("#d5a462"))
						patch.line(Vector2(-0.35,0.15),Vector2(0.44,0.43),0.078,0.085,cane.darkened(0.24))
					else:
						patch.laminate(Brush.outline([-0.41,0.02,-0.35,0.39,-0.53,0.57,-0.23,0.48,-0.12,y,
							0.033,y*0.60,0.37,y*0.95,0.20,y*0.41,0.48,0.50,0.30,0.18,0.42,0.02]),
							0.05, 0.11, Color("#8e5749").lerp(Color("#706b42"), float((row+fork+3)%3)*0.24))
						patch.line(Vector2(-0.21,0.12),Vector2(0.14,y*0.56),0.052,0.055,Color("#dda86f"))
		land.paper_instance(root, patch.mesh(land.props.material), Vector3.ZERO)
	else:
		var mesh := _obstacle_mesh(habitat, kind, variant)
		var box := mesh.get_aabb()
		var target_size := Vector3(width, descriptor.get("height", 1.1), depth)
		var size_ratio := target_size / box.size
		var base_center := Vector3(box.get_center().x, box.position.y, box.get_center().z)
		var piece := land.paper_instance(root, mesh, -base_center * size_ratio, size_ratio)
		piece.transform = Route.ground_frame(at,at,0,0,land.course_branch) * piece.transform
	var marks := Brush.new()
	var edge := depth * 0.5 + 0.60
	var mark_center := edge + 0.21
	marks.transform = Route.ground_frame(at,at-mark_center,0,0,land.course_branch)
	var count := roundi(width / 0.70)
	for stripe in count:
		var x := -width * 0.5 + (stripe + 0.5) * width / count
		marks.flat(Brush.outline([x-0.17,0.21,x+0.09,0.21,x+0.26,-0.21,x,-0.21]), 0.015, WARN_INK)
	land.paper_instance(root, marks.mesh(land.props.material), Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


func _uneven_ground_mesh(habitat: Route.Habitat, variant: int) -> ArrayMesh:
	match habitat:
		Route.Habitat.FOREST: return land.alpine.mesh_for("root")
		Route.Habitat.SNOW_PASS: return land.alpine.mesh_for("frost_stone")
		Route.Habitat.SNOWFIELD: return land.alpine.mesh_for("ice")
		Route.Habitat.RUINS: return land.sky.mesh_for("rubble")
		Route.Habitat.STARS: return land.sky.mesh_for("stardust")
		Route.Habitat.ASH_PASS,Route.Habitat.LAVA_PLATEAU,Route.Habitat.MAGMA_LAKE: return land.volcano.mesh_for("slag")
		Route.Habitat.REBIRTH: return land.volcano.mesh_for("ember_grass")
	return land.journey.extra.get_mesh("street_rubble", variant)


func _obstacle_mesh(habitat: Route.Habitat, kind: String, variant: int) -> ArrayMesh:
	match habitat:
		Route.Habitat.MARSH:
			return land.journey.extra.get_mesh("stump",variant%3) if kind == "rock" else land.journey.extra.get_mesh("fallen_willow")
		Route.Habitat.TOWN:
			if kind == "rock":
				return land.journey.extra.get_mesh("crate_stack",variant%3)
			return land.journey.extra.get_mesh("cart" if kind == "log" else "street_barrier")
		Route.Habitat.FOREST:
			return land.alpine.mesh_for("forest_stone") if kind == "rock" else land.props.plant_mesh("log", 0)
		Route.Habitat.SNOW_PASS:
			return land.alpine.mesh_for("frost_stone" if kind == "rock" else "pass_barrier")
		Route.Habitat.SNOWFIELD:
			return land.alpine.mesh_for("ice" if kind == "rock" else "ice_ridge" if kind == "vault_log" else "drift")
		Route.Habitat.RUINS:
			return land.sky.mesh_for("rubble" if kind == "rock" else "fallen_column")
		Route.Habitat.STARS:
			return land.sky.mesh_for("starstone" if kind == "rock" else "star_beam")
		Route.Habitat.ASH_PASS,Route.Habitat.LAVA_PLATEAU,Route.Habitat.MAGMA_LAKE,Route.Habitat.REBIRTH:
			return land.volcano.mesh_for("columns" if kind == "rock" else "lava_crest")
	return land.props.plant_mesh("hazard" if kind == "rock" else "log", variant if kind == "rock" else 0)


func _build_shield() -> void:
	var shape := CapsuleMesh.new()
	shape.radius = 0.91
	shape.height = 3.04
	shape.radial_segments = 24
	shape.rings = 8
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/ui/forest_shield.gdshader")
	shield.mesh = shape
	shield.material_override = material
	shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shield.position = Vector3(0, 1.39, 0.04)
	player.add_child(shield)
	shield.hide()


func start_run_pose(position_value: float) -> void:
	phase = fposmod(position_value * TAU, TAU)
	running_pose = true
	player.pose(phase, true, 0, 0)


func advance_start_run(delta: float) -> void:
	opening += delta
	phase = fposmod(phase + delta * 12.3, TAU)
	running_pose = true
	player.pose(phase, true, 0, 0)


func sync_pet(model: Model) -> void:
	if not pet.visible: return
	var clock := model.simulation_time
	var ahead := model.distance+12.0
	var hover := 2.38+maxf(model.player_height,0.0)*0.55
	var point := Route.relative_point(model.distance,ahead,0.38*sin(clock*0.82),hover,model.branch)
	pet.fly(clock,point,Route.course_yaw(ahead,model.branch)+0.22)


func pose_state() -> Dictionary:
	return {"clip": "run" if running_pose else "idle", "position": phase / TAU}


func restore_pose(state: Dictionary) -> void:
	hit_left = float(state.hit_left)
	opening = maxf(opening, 2.0)
	var pose: Dictionary = state.animation
	phase = fposmod(float(pose.position) * TAU, TAU)
	running_pose = pose.clip == "run"
	player.pose(phase, running_pose, 0, 0)


func show_hit() -> void:
	hit_left = 0.45


func show_death() -> void:
	death_elapsed = 0.0
	block_flash_left = 0.0
	hit_left = 0.0
	player.pose(phase, false, 0, 0)


func advance_death(delta: float) -> bool:
	death_elapsed += delta
	var fold := smoothstep(0, 0.71, death_elapsed)
	player.rotation.z = -fold * 1.52
	player.position.y = 0.04 + sin(fold * PI) * 0.16 + fold * 0.63
	return death_elapsed >= 0.94


func reset_effects() -> void:
	opening = 0
	hit_left = 0.0
	death_elapsed = 0.0
	block_flash_left = 0.0
	lean = 0.0
	player.rotation = Vector3.ZERO
	shield.hide()
	_clear_item_nodes()

func _clear_item_nodes() -> void:
	for group in [obstacle_nodes, coin_nodes, pickup_nodes, fire_nodes, wing_nodes]:
		for visual in group.values():
			_remove_visual(visual)
		group.clear()


func reset_camera() -> void:
	camera.position = CAMERA_BACK
	camera.look_at(CAMERA_TARGET)
	camera.fov = 46.0


func orbit_start(fraction: float) -> void:
	var blend := smoothstep(0, 1, fraction)
	camera.position = CAMERA_COVER.lerp(CAMERA_BACK, blend)
	camera.look_at(CAMERA_COVER_TARGET.lerp(CAMERA_TARGET, blend))
	camera.fov = 46.0


func vault_camera(model: Model) -> void:
	var weight := 0.0
	match model.vault_phase:
		"prompt":
			weight = smoothstep(0, 0.6, model.vault_elapsed)
		"jump":
			weight = model.jump_camera_start * (1.0 - smoothstep(0, Model.JUMP_DURATION, model.vault_elapsed))
		"impact":
			weight = 1.0 - smoothstep(0, 0.7, model.vault_elapsed)
	var follow := model.player_x * 0.43
	var lift := maxf(model.kite_height,model.player_height if model.wing_flight >= 0 else 0.0) * 0.48
	var course := Route.relative_point(model.distance,model.distance+13.3,0,0,model.branch)
	var finale_view := 0.48 if model.is_volcano else 0.95
	var gate_view := finale_view * smoothstep(Route.GATE_DISTANCE-83.0,Route.GATE_DISTANCE-46.0,model.distance)
	var ascent := smoothstep(Route.STARS_BEGIN-41.0,Route.STARS_BEGIN-26.0,model.distance) if not model.is_volcano else 0.0
	ascent *= 1.0 - smoothstep(Route.STARS_BEGIN-5.0,Route.STARS_BEGIN+16.0,model.distance)
	var base := CAMERA_BACK + Vector3(follow, lift, 0)
	var target := CAMERA_TARGET + Vector3(follow+course.x*0.80,lift+clampf(course.y*0.40,-2.0,3.4)+gate_view,0)
	camera.position = base.lerp(Vector3(6.2, 5.9, 8.8), weight)
	camera.look_at(target.lerp(Vector3(model.player_x * 0.39, 1.10, -6.4), weight))
	camera.fov = lerpf(46.0 + 7.0*ascent, 57.0, weight)


func _build_light() -> void:
	var view := WorldEnvironment.new()
	atmosphere = Environment.new()
	atmosphere.background_mode = Environment.BG_COLOR
	atmosphere.background_color = Color("#bcc8ac")
	atmosphere.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color = Color("#c4e0d5")
	atmosphere.ambient_light_energy = 0.65
	atmosphere.fog_enabled = true
	atmosphere.fog_light_color = Color("#a5b8a0")
	atmosphere.fog_mode = Environment.FOG_MODE_DEPTH
	atmosphere.fog_density = 1.0
	atmosphere.fog_depth_begin = 23.0
	atmosphere.fog_depth_end = 117.0
	atmosphere.fog_depth_curve = 1.35
	view.environment = atmosphere
	add_child(view)
	sunlight = DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-52, -38, 0)
	sunlight.light_color = Color("#ffdeb0")
	sunlight.light_energy = 1.38
	sunlight.shadow_enabled = true
	sunlight.directional_shadow_max_distance = 42.0
	sunlight.light_angular_distance = 1.7
	sunlight.shadow_blur = 1.25
	add_child(sunlight)


func _update_route_light(distance: float, volcanic: bool = false) -> void:
	var marsh := smoothstep(Route.MARSH_BEGIN - 50.0, Route.MARSH_BEGIN + 28.0, distance)
	var town := smoothstep(Route.TOWN_BEGIN - 60.0, Route.TOWN_BEGIN + 42.0, distance)
	var blend := Vector2(marsh, town)
	var forest := smoothstep(Route.FOREST_BEGIN - 24.0, Route.FOREST_BEGIN + 30.0, distance)
	var pass_ice := smoothstep(Route.SNOW_PASS_BEGIN - 17.0, Route.SNOW_PASS_BEGIN + 85.0, distance)
	var snowfield := smoothstep(Route.SNOWFIELD_BEGIN - 9.0, Route.SNOWFIELD_BEGIN + 18.0, distance)
	var ash := smoothstep(Route.SNOW_PASS_BEGIN-36.0,Route.SNOW_PASS_BEGIN+28.0,distance) if volcanic else 0.0
	var lava := smoothstep(Route.SNOWFIELD_BEGIN-24.0,Route.SNOWFIELD_BEGIN+37.0,distance) if volcanic else 0.0
	var rebirth := smoothstep(Route.STARS_BEGIN-7.0,Route.STARS_BEGIN+53.0,distance) if volcanic else 0.0
	if volcanic:
		pass_ice = 0.0
		snowfield = 0.0
	var upland := Vector3(forest, pass_ice, snowfield)
	var clouds := smoothstep(Route.SNOW_LIP - 12.0, Route.RUINS_BEGIN + 32.0, distance)
	var night := smoothstep(Route.STARS_BEGIN - 62.0, Route.STARS_BEGIN + 26.0, distance)
	if volcanic:
		clouds = 0.0
		night = 0.0
	var sky := Vector2(clouds, night)
	var heat := Vector3(ash,lava,rebirth)
	if blend.is_equal_approx(light_blend) and upland.is_equal_approx(alpine_blend) and sky.is_equal_approx(sky_blend) and heat.is_equal_approx(heat_blend):
		return
	light_blend = blend
	alpine_blend = upland
	sky_blend = sky
	heat_blend = heat
	atmosphere.background_color = Color("#bcc8ac").lerp(Color("#a6bcb1"), marsh).lerp(Color("#b6b3a3"), town)
	atmosphere.ambient_light_color = Color("#c4e0d5").lerp(Color("#bbd9d8"), marsh).lerp(Color("#c9d1df"), town)
	atmosphere.ambient_light_energy = lerpf(lerpf(0.65, 0.80, marsh), 0.72, town)
	atmosphere.fog_light_color = Color("#a5b9a4").lerp(Color("#96b3b0"), marsh).lerp(Color("#b6ad9d"), town)
	atmosphere.fog_depth_begin = lerpf(lerpf(23.0, 20.0, marsh), 28.0, town)
	atmosphere.fog_depth_end = lerpf(lerpf(117.0, 103.0, marsh), 119.0, town)
	sunlight.light_color = Color("#ffdeb0").lerp(Color("#e4eee5"), marsh).lerp(Color("#ffd6a5"), town)
	sunlight.light_energy = lerpf(lerpf(1.38, 1.08, marsh), 1.12, town)
	sunlight.rotation_degrees.x = lerpf(-52.0, -45.0, town)
	atmosphere.background_color = atmosphere.background_color.lerp(Color("#9baea0"), forest).lerp(Color("#a9bdcb"), pass_ice).lerp(Color("#c3d5df"), snowfield)
	atmosphere.ambient_light_color = atmosphere.ambient_light_color.lerp(Color("#b4d0c0"), forest).lerp(Color("#aec6e1"), pass_ice).lerp(Color("#c4d9ef"), snowfield)
	atmosphere.ambient_light_energy = lerpf(lerpf(atmosphere.ambient_light_energy, 0.61, forest), 0.79, pass_ice)
	atmosphere.fog_light_color = atmosphere.fog_light_color.lerp(Color("#849e91"), forest).lerp(Color("#a2b7c7"), pass_ice).lerp(Color("#c1d2de"), snowfield)
	atmosphere.fog_depth_begin = lerpf(lerpf(atmosphere.fog_depth_begin, 21.0, forest), 41.0, snowfield)
	atmosphere.fog_depth_end = lerpf(lerpf(atmosphere.fog_depth_end, 91.0, forest), 125.0, snowfield)
	sunlight.light_color = sunlight.light_color.lerp(Color("#f8e2b8"), forest).lerp(Color("#eee5dc"), pass_ice).lerp(Color("#fff2e1"), snowfield)
	sunlight.light_energy = lerpf(lerpf(sunlight.light_energy, 0.93, pass_ice), 1.14, snowfield)
	atmosphere.background_color = atmosphere.background_color.lerp(Color("#b7cadb"), clouds).lerp(Color("#293455"), night)
	atmosphere.ambient_light_color = atmosphere.ambient_light_color.lerp(Color("#d7d6e5"), clouds).lerp(Color("#a6b8e7"), night)
	atmosphere.ambient_light_energy = lerpf(atmosphere.ambient_light_energy, 0.89, night)
	atmosphere.fog_light_color = atmosphere.fog_light_color.lerp(Color("#b2bad0"), clouds).lerp(Color("#343d66"), night)
	atmosphere.fog_depth_begin = lerpf(lerpf(atmosphere.fog_depth_begin, 40.0, clouds), 51.0, night)
	sunlight.light_color = sunlight.light_color.lerp(Color("#ffe1bb"), clouds).lerp(Color("#efe5db"), night)
	sunlight.light_energy = lerpf(lerpf(sunlight.light_energy, 1.22, clouds), 0.94, night)
	atmosphere.background_color = atmosphere.background_color.lerp(Color("#9f7d78"),ash).lerp(Color("#b4776c"),lava).lerp(Color("#be8991"),rebirth)
	atmosphere.ambient_light_color = atmosphere.ambient_light_color.lerp(Color("#cab7bc"),ash).lerp(Color("#e0b09f"),lava).lerp(Color("#e8b4a2"),rebirth)
	atmosphere.ambient_light_energy = lerpf(atmosphere.ambient_light_energy,0.89,lava)
	atmosphere.fog_light_color = atmosphere.fog_light_color.lerp(Color("#977873"),ash).lerp(Color("#ad7769"),lava).lerp(Color("#be8981"),rebirth)
	atmosphere.fog_depth_end = lerpf(atmosphere.fog_depth_end,93.0,ash)
	sunlight.light_color = sunlight.light_color.lerp(Color("#ffd2a3"),ash).lerp(Color("#ffd89e"),lava).lerp(Color("#ffe0a9"),rebirth)
	sunlight.light_energy = lerpf(sunlight.light_energy,1.21,lava)
