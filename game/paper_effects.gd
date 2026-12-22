extends Node3D

const Brush = preload("res://game/paper_brush.gd")
const World = preload("res://game/paper_world.gd")
const Model = preload("res://game/run_model.gd")
const Route = preload("res://game/paper_route.gd")
const FEATHER := Color("#eac785")
const GLIDER_ANCHOR := Vector3(0,1.79,1.17)
const COPTER_ANCHOR := Vector3(0,2.63,0.025)
const CUT := Color("#795039")

var copter := Node3D.new()
var rotor := Node3D.new()
var glider := Node3D.new()
var glider_wings: Array[Node3D] = []
var ember_wing_meshes: Array[Mesh] = []
var snow_wing_meshes: Array[Mesh] = []


func attach_copter(world: World, player: Node3D) -> void:
	player.add_child(copter)
	var shaft := Brush.new()
	shaft.box(Vector3(0,0.22,0),Vector3(0.084,0.44,0.084),Color("#b58e4e"))
	shaft.box(Vector3(0,0.41,0),Vector3(0.15,0.075,0.15),CUT)
	world.paper_instance(copter, shaft.mesh(world.props.material), Vector3.ZERO)
	copter.add_child(rotor)
	rotor.position.y = 0.43
	var blade := Brush.new()
	for side in [-1, 1]:
		var direction_value := float(side)
		var outline := Brush.outline([0,-0.13, direction_value*0.84,-0.24, direction_value*1.08,-0.12, direction_value*1.04,0.12, direction_value*0.24,0.07,0,0.10])
		blade.flat(outline, 0.00, Color("#b98844"))
		blade.flat(Brush.outline([direction_value*0.12,-0.07,direction_value*1.06,-0.15,direction_value*1.04,0.08,direction_value*0.12,0.030]), 0.028, FEATHER)
	world.paper_instance(rotor, blade.mesh(world.props.material), Vector3.ZERO)
	copter.hide()

func attach_glider(world: World, player: Node3D) -> void:
	player.add_child(glider)
	glider.position = GLIDER_ANCHOR
	for side: float in [-1,1]:
		var hinge := Node3D.new()
		hinge.position.x = side*0.50
		glider.add_child(hinge)
		glider_wings.append(hinge)
		var art := Brush.new()
		wing_card(art, side)
		var snow_mesh := art.mesh(world.props.material)
		snow_wing_meshes.append(snow_mesh)
		world.paper_instance(hinge, snow_mesh, Vector3.ZERO)
		var ember := Brush.new()
		wing_card(ember, side, true)
		ember_wing_meshes.append(ember.mesh(world.props.material))
	glider.hide()

static func wing_card(art: Brush, side: float, volcanic: bool = false) -> void:
	var rim := Color("#a84d3b") if volcanic else Color("#b58a64")
	var feather := Color("#eea259") if volcanic else Color("#f3dfaa")
	var highlight := Color("#ffe0a2") if volcanic else Color("#fff2cf")
	art.card(Brush.outline([0.04*side,0.03,0.35*side,0.37,0.92*side,0.59,1.52*side,0.66,
		1.34*side,0.36,1.02*side,0.19,1.20*side,0.17,0.94*side,0.01,0.73*side,-0.05,
		0.86*side,-0.09,0.53*side,-0.22,0.26*side,-0.17,0.07*side,-0.10]),0.080,0.14,feather,rim)
	for index in 3:
		var x := 0.18+index*0.27
		var y := 0.09+index*0.105
		art.laminate(Brush.outline([x*side,y,(x+0.61)*side,y+0.23,(x+0.35)*side,y-0.03,
			(x+0.11)*side,y-0.10]),0.109,0.041,highlight.lerp(feather,index*0.14))

func sync_glider(model: Model) -> void:
	var launching := model.wing_flight >= 0
	glider.visible = not model.dead and (model.wing_owned >= 0 or launching)
	if not glider.visible:
		return
	var extend := 0.0
	if launching:
		var t := (model.distance-Route.launch_at(model.wing_flight))/Route.TILE_LENGTH
		extend = smoothstep(0.0,0.18,t) * (1.0 - 0.48*smoothstep(0.82,1.0,t))
	glider.position.y = GLIDER_ANCHOR.y + sin(model.simulation_time*3.5)*0.07
	var skins := ember_wing_meshes if model.is_volcano else snow_wing_meshes
	for index in 2:
		var side := -1.0 if index == 0 else 1.0
		var hinge := glider_wings[index]
		var wing := hinge.get_child(0) as MeshInstance3D
		if wing.mesh != skins[index]:
			wing.mesh = skins[index]
		hinge.rotation.y = -side * lerpf(0.78,0.13,extend)
		hinge.rotation.z = side * (lerpf(0.34,0.12,extend) + sin(model.simulation_time*7.7)*extend*0.12)


func sync_copter(model: Model) -> void:
	var release := model.kite_fall_elapsed
	var flying_away := model.kite_phase in ["fall", "none"] and release > 0.0 and release < 1.2
	copter.visible = (model.kite_phase != "none" or flying_away) and not model.dead
	if copter.visible:
		copter.position = COPTER_ANCHOR
		copter.rotation.z = sin(model.simulation_time * 7.0) * 0.09
		if flying_away:
			copter.position += Vector3(release * 1.35, release * 4.1, -release * 2.0)
			copter.rotation.z -= release * 0.5
		rotor.rotation.y = fposmod(model.simulation_time * 24.0, TAU)
