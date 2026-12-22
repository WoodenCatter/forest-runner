extends Node3D

const Brush = preload("res://game/paper_brush.gd")
const Catalog = preload("res://game/pet_catalog.gd")
const CUT := Color("#6c4e48")
const FEATHER := Color("#eac785")
const WARM := Color("#d48343")
const CREAM := Color("#f5e0ac")

var kind := ""
var paper: Material
var body := MeshInstance3D.new()
var wings: Array[MeshInstance3D] = []
var skins: Dictionary = {}


func assemble(material: Material) -> void:
	paper = material
	add_child(body)
	for side: float in [-1,1]:
		var hinge := Node3D.new()
		hinge.position = Vector3(side*0.32,0.12,-0.02)
		add_child(hinge)
		var wing := MeshInstance3D.new()
		wing.scale.x = side
		hinge.add_child(wing)
		wings.append(wing)
	hide()


func wear(id: String) -> void:
	if id == kind: return
	kind = id if Catalog.PETS.has(id) else ""
	visible = not kind.is_empty()
	if not visible: return
	if not skins.has(kind): skins[kind] = _make_skin(kind)
	var parts: Array = skins[kind]
	body.mesh = parts[0]
	for wing in wings:
		wing.mesh = parts[1]
	scale = Vector3.ONE * float(Catalog.PETS[kind].size)


func fly(clock: float, position_on_course: Vector3, yaw: float) -> void:
	if not visible: return
	var style: Dictionary = Catalog.PETS[kind]
	position = position_on_course + Vector3(0, sin(clock * 5.1) * 0.11, 0)
	rotation = Vector3(sin(clock*4.2)*0.07, yaw+sin(clock*0.92)*0.15, sin(clock*2.6)*0.06)
	var flap := sin(clock * float(style.flap)) * float(style.arc)
	for index in wings.size():
		var side := -1.0 if index == 0 else 1.0
		(wings[index].get_parent() as Node3D).rotation.z = side * (flap + 0.10)


func _make_skin(id: String) -> Array[Mesh]:
	var art := Brush.new()
	match id:
		"chicken": _chicken(art)
		"moth": _moth(art)
		"owl": _owl(art)
		"dragon": _dragon(art)
		"ray": _ray(art)
	var card := Brush.new()
	match id:
		"chicken": _chicken_wing(card)
		"moth": _moth_wing(card)
		"owl": _owl_wing(card)
		"dragon": _dragon_wing(card)
		"ray": _ray_wing(card)
	return [art.mesh(paper),card.mesh(paper)]


func _chicken(art: Brush) -> void:
	art.card(Brush.outline([-0.50,-0.13,-0.50,0.13,-0.27,0.35,0.26,0.39,0.52,0.23,0.68,-0.07,0.48,-0.32,0.05,-0.40,-0.32,-0.34]),
		0.30,0.76,FEATHER,CUT)
	art.card(Brush.outline([-0.31,-0.04,-0.31,0.49,-0.17,0.68,0.14,0.73,0.35,0.57,0.40,0.33,0.21,0.08]),
		-0.25,0.44,CREAM,CUT)
	art.card(Brush.outline([-0.21,0.70,-0.24,0.85,-0.14,1.00,0.02,0.90,0.13,1.00,0.25,0.83,0.18,0.72]),
		-0.24,0.22,Color("#b75237"),CUT)
	art.card(Brush.outline([0.25,0.31,0.61,0.39,0.32,0.51]),-0.42,0.17,WARM,CUT)
	art.face(Brush.oval(Vector2(0.07,0.51),Vector2(0.047,0.046),9),-0.692,Color("#5b4034"),true)
	for side: float in [-1,1]:
		art.box(Vector3(side*0.23,-0.41,0.13),Vector3(0.08,0.25,0.11),WARM)
		art.box(Vector3(side*0.23,-0.53,0.03),Vector3(0.17,0.072,0.30),WARM)
	for i in 3:
		var x := (i-1)*0.20
		art.laminate(Brush.outline([x-0.16,0.03,x-0.22,0.28,x-0.11,0.62,x+0.05,0.73,x+0.23,0.52,x+0.20,0.25,x+0.10,0.02]),
			0.41+i*0.025,0.065,FEATHER.lerp(WARM,0.32+i*0.18))


func _chicken_wing(art: Brush) -> void:
	for index in 3:
		var span := 0.88+index*0.15
		var y := 0.12-index*0.12
		art.laminate(Brush.outline([0,0.18,span*0.40,y+0.21,span,y+0.13,span*1.02,y-0.02,
			span*0.82,y-0.12,span*0.40,y-0.13,0,-0.18]),0.15-index*0.16,0.095,CREAM.lerp(WARM,0.15+index*0.30))


func _moth(art: Brush) -> void:
	var moss := Color("#76917c")
	art.card(Brush.oval(Vector2(0,-0.08),Vector2(0.31,0.39),11),0.42,0.9,moss,CUT)
	art.card(Brush.oval(Vector2(0,0.35),Vector2(0.25,0.24),11),0.05,0.57,CREAM,CUT)
	for side: float in [-1,1]:
		art.laminate(Brush.outline([side*0.10,0.49,side*0.20,0.55,side*0.44,0.90,side*0.53,0.86,side*0.26,0.47]),
			-0.19,0.06,WARM)
		art.laminate(Brush.oval(Vector2(side*0.48,0.89),Vector2(0.092,0.057),7),-0.16,0.09,CREAM)
		art.face(Brush.oval(Vector2(side*0.11,0.36),Vector2(0.055,0.066),8),-0.522,CUT,true)
	for band in 3:
		var y := -0.27+band*0.17
		art.laminate(Brush.outline([-0.21,y,-0.12,y+0.10,0.14,y+0.10,0.24,y+0.03,0.13,y-0.035,-0.12,y-0.035]),
			0.44+band*0.012,0.056,moss.lerp(FEATHER,0.31+band*0.19))


func _moth_wing(art: Brush) -> void:
	var gold := Color("#e8aa62")
	var jade := Color("#689b94")
	art.card(Brush.outline([0,-0.17,0.22,0.40,0.58,0.70,1.16,0.84,1.47,0.66,1.50,0.42,1.28,0.17,
		1.12,0.03,1.23,-0.22,1.12,-0.48,0.88,-0.61,0.57,-0.52,0.28,-0.33]),0.13,0.13,gold,CUT)
	art.laminate(Brush.outline([0.19,0.13,0.53,0.48,1.10,0.73,1.39,0.59,1.40,0.43,1.13,0.15,
		0.78,0.05,0.59,-0.18,0.87,-0.52,0.66,-0.45,0.30,-0.26]),0.171,0.075,jade)
	for point in [Vector2(1.02,0.42),Vector2(0.86,-0.24)]:
		art.laminate(Brush.oval(point,Vector2(0.19,0.14),10),0.197,0.045,CREAM)
		art.laminate(Brush.oval(point,Vector2(0.09,0.076),8),0.219,0.045,CUT)
		art.face(Brush.oval(point,Vector2(0.23,0.19),10),-0.004,jade,true)
		art.face(Brush.oval(point,Vector2(0.15,0.13),10),-0.007,CREAM,true)
		art.face(Brush.oval(point,Vector2(0.075,0.062),8),-0.010,CUT,true)
	art.line(Vector2(0.28,0.08),Vector2(0.82,0.42),0.044,0.184,Color("#dce1b6"))


func _owl(art: Brush) -> void:
	var plum := Color("#716880")
	art.card(Brush.oval(Vector2(0,-0.19),Vector2(0.47,0.49),12),0.45,0.87,plum,CUT)
	art.card(Brush.outline([-0.41,0.02,-0.40,0.49,-0.46,0.88,-0.16,0.70,0.12,0.72,
		0.44,0.88,0.39,0.47,0.43,0.13,0.26,-0.06,-0.28,-0.06]),0.10,0.69,plum.lightened(0.16),CUT)
	for side: float in [-1,1]:
		var x := side*0.187
		art.card(Brush.oval(Vector2(x,0.31),Vector2(0.217,0.233),11),-0.568,0.079,CREAM,CUT)
		art.face(Brush.oval(Vector2(x,0.30),Vector2(0.078,0.082),9),-0.649,CUT,true)
		art.face(Brush.oval(Vector2(x-0.017,0.327),Vector2(0.024,0.022),7),-0.651,CREAM,true)
	art.card(Brush.outline([-0.11,0.21,0.12,0.21,0.02,0.035]),-0.61,0.109,WARM,CUT)
	for i in 3:
		var x := (i-1)*0.22
		art.laminate(Brush.outline([x-0.12,-0.09,x+0.12,-0.09,x+0.093,-0.52,x,-0.62,x-0.09,-0.51]),
			0.49+i*0.030,0.075,plum.lerp(CREAM,0.33+i*0.09))


func _owl_wing(art: Brush) -> void:
	var plum := Color("#827389")
	art.card(Brush.outline([0,-0.17,0.11,0.32,0.52,0.50,1.78,0.58,1.55,0.24,1.24,0.01,
		0.94,-0.12,0.64,-0.32,0.33,-0.38]),0.08,0.13,plum,CUT)
	for i in 5:
		var x := 0.20+i*0.238
		var y := 0.07+i*0.064
		var feather := Brush.outline([x,y,x+0.52,y+0.18,x+0.42,y-0.065,x+0.06,y-0.21,x-0.03,y-0.12])
		art.laminate(feather,0.127+i*0.008,0.064,plum.lerp(CREAM,0.28+i%3*0.14))
		art.face(feather,-0.055-i*0.003,plum.lerp(CREAM,0.29+i%3*0.12),true)


func _dragon(art: Brush) -> void:
	var red := Color("#bd6253")
	var belly := Color("#eec686")
	art.card(Brush.oval(Vector2(0,-0.12),Vector2(0.43,0.43),10),0.43,0.86,red,CUT)
	art.card(Brush.outline([-0.41,0.15,-0.40,0.52,-0.23,0.71,0.24,0.70,0.45,0.43,
		0.41,0.18,0.23,-0.06,-0.24,-0.06]),0.12,0.75,red.lightened(0.12),CUT)
	art.card(Brush.outline([-0.28,0.10,-0.30,0.34,-0.17,0.43,0.22,0.41,0.34,0.27,0.31,0.09,
		0.17,0.02,-0.20,0.02]),-0.60,0.18,belly,CUT)
	for side: float in [-1,1]:
		art.laminate(Brush.outline([side*0.16,0.60,side*0.23,0.89,side*0.47,1.03,
			side*0.36,0.76,side*0.40,0.59]),0.03,0.28,belly)
		art.face(Brush.oval(Vector2(side*0.21,0.48),Vector2(0.058,0.045),8),-0.634,CUT,true)
		art.face(Brush.oval(Vector2(side*0.15,0.25),Vector2(0.045,0.028),7),-0.782,CUT,true)
		art.box(Vector3(side*0.27,-0.43,0.08),Vector3(0.19,0.22,0.34),red.darkened(0.12))
	art.transform = Transform3D(Basis(Vector3.UP,0.84),Vector3(0.13,-0.19,0.49))
	art.laminate(Brush.outline([-0.25,0,0.24,0.11,0.60,0.23,0.94,0.50,1.22,0.78,1.13,0.35,0.87,0.07,0.53,-0.11,0.13,-0.21,-0.21,-0.13]),
		0.09,0.20,red.darkened(0.12))
	art.laminate(Brush.outline([0.24,0.02,0.65,0.20,0.99,0.57,0.92,0.34,0.63,0.11,0.25,-0.06]),0.13,0.071,belly)
	art.transform = Transform3D.IDENTITY


func _dragon_wing(art: Brush) -> void:
	var red := Color("#a85a64")
	var skin := Color("#d18871")
	art.card(Brush.outline([0,-0.19,0.14,0.36,0.46,0.66,0.97,0.87,1.61,0.88,
		1.44,0.55,1.54,0.05,1.19,0.23,0.88,0.11,0.86,-0.27,0.58,-0.12,0.34,-0.35]),0.071,0.15,red,CUT)
	art.laminate(Brush.outline([0.19,-0.09,0.26,0.33,0.60,0.57,1.28,0.72,1.31,0.32,1.02,0.36,
		0.72,0.18,0.73,-0.095,0.46,0.04,0.29,-0.22]),0.112,0.085,skin)
	for tip in [Vector2(1.57,0.85),Vector2(1.48,0.12),Vector2(0.86,-0.23)]:
		art.line(Vector2(0.25,0.10),tip,0.041,0.142,red.darkened(0.15))
		art.line(Vector2(0.25,0.10),tip,0.039,-0.082,red.lightened(0.44),true)


func _ray(art: Brush) -> void:
	var blue := Color("#526991")
	art.card(Brush.outline([-0.44,-0.18,-0.47,0.12,-0.32,0.43,0.32,0.47,0.52,0.22,0.44,-0.21,0.02,-0.37]),
		0.46,1.17,blue,CUT)
	for side: float in [-1,1]:
		art.card(Brush.outline([side*0.11,0.24,side*0.17,0.56,side*0.32,0.69,side*0.41,0.38,
			side*0.36,0.19]),-0.38,0.20,Color("#b5b3c6"),CUT)
		art.face(Brush.oval(Vector2(side*0.23,0.22),Vector2(0.066,0.040),8),-0.713,CREAM,true)
		art.transform = Transform3D(Basis(Vector3.UP,-side*0.47),Vector3(side*0.06,-0.23,0.43))
		art.laminate(Brush.outline([-0.13,0.03,-0.08,-0.29,0.30,-0.65,0.57,-1.06,0.58,-0.74,0.43,-0.37,0.17,-0.09,0.16,0.02]),
			0.08,0.077,blue.lerp(Color("#b5b3c6"),0.41))
		art.transform = Transform3D.IDENTITY
	art.laminate(Brush.outline([-0.25,0.10,0,0.41,0.25,0.10,0,-0.15]),0.501,0.075,CREAM)


func _ray_wing(art: Brush) -> void:
	var navy := Color("#536887")
	var violet := Color("#879abd")
	art.card(Brush.outline([0,-0.27,0.12,0.23,0.57,0.42,1.19,0.44,2.07,0.82,
		1.80,0.31,1.43,-0.04,0.94,-0.36,0.61,-0.60,0.30,-0.49]),0.09,0.22,navy,CUT)
	art.laminate(Brush.outline([0.17,-0.19,0.46,0.24,0.94,0.26,1.79,0.63,
		1.53,0.31,1.16,0.05,0.65,-0.38,0.36,-0.39]),0.137,0.093,violet)
	for i in 4:
		var x := 0.46+i*0.29
		var y := sin(i*1.05)*0.15-0.09+i*0.086
		var radius := 0.055+i%2*0.035
		var spark := Brush.outline([x-radius,y,x,y+radius*1.7,x+radius,y,x,y-radius*1.5])
		art.laminate(spark,0.166,0.045,CREAM)
		art.face(spark,-0.134,CREAM,true)
