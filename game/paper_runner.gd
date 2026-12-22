extends Node3D

const Brush = preload("res://game/paper_brush.gd")
const PaperWorld = preload("res://game/paper_world.gd")
const FIGURE_SCALE := 0.58

var figure: Node3D
var scarf: Node3D
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var paper_material: ShaderMaterial


func assemble(world: PaperWorld) -> void:
	scale = Vector3.ONE * FIGURE_SCALE
	figure = Node3D.new()
	add_child(figure)
	var jacket := Color("#365b59")
	var sleeve := Color("#5b8981")
	var scarf_ink := Color("#c45740")
	var bag := Color("#c38448")
	var leather := Color("#784732")
	var boot := Color("#423b39")
	var pants := Color("#37504e")
	var cream := Color("#f2d2a0")
	var skin := Color("#dcaa78")
	var paper := Brush.new()
	paper.card(Brush.outline([-0.44,0.76,-0.54,1.28,-0.44,1.67,-0.21,1.78,0.20,1.78,0.47,1.64,0.56,1.30,0.44,0.79]), 0.23, 0.45, jacket, boot)
	paper.card(Brush.outline([-0.49,0.83,-0.44,1.00,0.47,1.02,0.48,0.82,0.34,0.73,-0.34,0.73]), 0.245, 0.48, sleeve, jacket)
	paper.card(Brush.outline([-0.36,1.60,-0.28,1.85,0.27,1.84,0.37,1.64,0.24,1.55,-0.27,1.57]), 0.28, 0.53, scarf_ink, leather)
	paper.card(Brush.outline([-0.36,1.82,-0.49,2.06,-0.45,2.34,-0.27,2.57,0.11,2.64,0.37,2.47,0.48,2.20,0.40,1.92,0.18,1.78,-0.19,1.75]), 0.245, 0.50, Color("#2f4f4a"), boot)
	paper.card(Brush.outline([-0.31,1.87,-0.38,2.19,-0.30,2.45,-0.11,2.53,0.20,2.51,0.37,2.32,0.41,2.11,0.29,1.92,0.14,1.86]), -0.145, 0.14, skin, leather)
	paper.laminate(Brush.outline([-0.49,2.24,-0.43,2.43,-0.30,2.55,-0.12,2.61,0.18,2.62,0.39,2.47,0.49,2.23,0.35,2.28,0.21,2.38,-0.08,2.37,-0.35,2.30]), 0.27, 0.055, sleeve)
	paper.laminate(Brush.oval(Vector2(0.01,2.49), Vector2(0.31,0.13), 10), 0.28, 0.055, sleeve.lightened(0.22))
	paper.box(Vector3(0,1.37,0.30),Vector3(0.62,0.09,0.18),leather)
	paper.card(Brush.outline([-0.39,0.94,-0.43,1.36,-0.28,1.55,0.26,1.55,0.41,1.39,0.38,0.96,0.22,0.85,-0.23,0.85]), 0.445, 0.228, bag, leather)
	paper.laminate(Brush.outline([-0.36,1.29,-0.36,1.46,-0.24,1.52,0.22,1.52,0.35,1.45,0.35,1.28,0.12,1.20,-0.13,1.21]), 0.465, 0.055, bag.lightened(0.17))
	paper.laminate(Brush.outline([-0.26,0.93,-0.25,1.12,0.26,1.12,0.26,0.94,0.19,0.90,-0.18,0.90]), 0.465, 0.055, leather.lightened(0.17))
	paper.laminate(Brush.oval(Vector2(0.0,1.29), Vector2(0.08,0.08), 9), 0.476, 0.035, cream)
	for x in [-0.25,0.25]:
		paper.line(Vector2(x,0.96),Vector2(x,1.45),0.034,0.471,leather)
	world.paper_instance(figure, paper.mesh(world.props.material), Vector3.ZERO)
	for side in [-1,1]:
		var arm := Node3D.new()
		arm.position = Vector3(float(side) * 0.51,1.58,0)
		figure.add_child(arm)
		arms.append(arm)
		var a := Brush.new()
		a.laminate(Brush.outline([-0.10,0.03,0.13,0.03,0.15,-0.12,0.12,-0.51,-0.10,-0.51,-0.13,-0.15]), 0.16, 0.33, sleeve)
		a.box(Vector3(0,-0.54,-0.03),Vector3(0.22,0.22,0.26),skin)
		world.paper_instance(arm, a.mesh(world.props.material), Vector3.ZERO)
		var leg := Node3D.new()
		leg.position = Vector3(float(side) * 0.255,0.83,0.0)
		figure.add_child(leg)
		legs.append(leg)
		var l := Brush.new()
		l.card(Brush.outline([-0.16,0.05,0.17,0.05,0.15,-0.51,0.11,-0.67,-0.11,-0.65,-0.15,-0.38]), 0.14, 0.29, pants, boot)
		l.box(Vector3(0,-0.69,-0.095),Vector3(0.33,0.22,0.47),boot)
		l.box(Vector3(0,-0.78,-0.095),Vector3(0.35,0.065,0.49),leather)
		world.paper_instance(leg, l.mesh(world.props.material), Vector3.ZERO)
	# A fixed knot joins the collar to a flap hinged behind the shoulder.
	var knot := Brush.new()
	knot.card(Brush.outline([0.20,1.69,0.24,1.81,0.35,1.83,0.43,1.76,0.37,1.64,0.26,1.62]),
		0.433, 0.166, scarf_ink.darkened(0.08), leather)
	knot.line(Vector2(0.26,1.78), Vector2(0.36,1.68), 0.022, 0.437, scarf_ink.lightened(0.28))
	world.paper_instance(figure, knot.mesh(world.props.material), Vector3.ZERO)

	scarf = Node3D.new()
	scarf.position = Vector3(0.30,1.73,0.40)
	figure.add_child(scarf)
	var red := Brush.new()
	red.laminate(Brush.outline([-0.02,0.055,0.28,0.08,0.53,0.00,0.88,0.05,0.81,-0.07,0.90,-0.16,0.56,-0.21,0.29,-0.14,-0.02,-0.055]),0.065,0.055,scarf_ink)
	red.line(Vector2(0.09,0.025),Vector2(0.79,-0.023),0.028,0.069,cream.lerp(scarf_ink,0.43))
	world.paper_instance(scarf, red.mesh(world.props.material), Vector3.ZERO)
	paper_material = world.props.material.duplicate() as ShaderMaterial
	for piece in figure.find_children("*", "MeshInstance3D", true, false):
		piece.material_override = paper_material


func tint(color: Color) -> void:
	paper_material.set_shader_parameter("dye", color)


func pose(phase: float, in_motion: bool, lean: float, hit: float) -> void:
	var stride := sin(phase) * (0.83 if in_motion else 0.10)
	for index in 2:
		var side := -1.0 if index == 0 else 1.0
		legs[index].rotation.x = side * stride
		arms[index].rotation.x = -side * stride * 0.70 - (0.23 if in_motion else 0.0)
		arms[index].rotation.z = side * 0.13
	figure.position.y = absf(sin(phase)) * (0.12 if in_motion else 0.028)
	figure.rotation.z = -lean * 0.21 + sin(hit * 22.0) * hit * 0.29
	figure.rotation.x = -0.10 if in_motion else 0.0
	figure.rotation.y = -lean * 0.10
	# Forward is -Z. Keep the tail sweeping into +Z, behind the arms and pack.
	scarf.rotation.y = -0.52 + sin(phase - 0.4) * (0.14 if in_motion else 0.06)
	scarf.rotation.z = -0.09 + sin(phase + 0.85) * (0.11 if in_motion else 0.05)
