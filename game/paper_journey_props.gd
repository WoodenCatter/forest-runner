extends RefCounted

const Brush = preload("res://game/paper_brush.gd")
const CREAM := Color("#f3d59c")
const SAGE := Color("#556f54")
const INK := Color("#344f48")
const CUT := Color("#70533f")
const GOLD := Color("#eeb65e")
const STONE := Color("#919986")
const WARM := Color("#b75944")

var paper: Material
var meshes: Dictionary = {}


func _init(material: Material) -> void:
	paper = material


func get_mesh(kind: String, variant: int = 0) -> ArrayMesh:
	var key := "%s/%d" % [kind, variant]
	if meshes.has(key):
		return meshes[key]
	var art := Brush.new()
	match kind:
		"willow":
			_willow_plane(art, variant)
			art.transform = Transform3D(Basis(Vector3.UP, PI * 0.5).scaled_local(Vector3(0.82, 0.92, 1)), Vector3.ZERO)
			_willow_plane(art, (variant + 1) % 3)
		"reeds":
			_reeds(art, variant)
		"row_house":
			_row_house(art, variant)
		"gate_pier":
			_gate_pier(art)
		"market":
			_market(art, variant)
		"well":
			_well(art)
		"fence":
			_fence(art)
		"straw":
			_straw(art)
		"deadwood":
			_deadwood_plane(art,0)
			art.transform = Transform3D(Basis(Vector3.UP,PI*0.5),Vector3.ZERO)
			_deadwood_plane(art,1)
		"topiary":
			_topiary(art)
		"stump":
			_stump(art,variant)
		"fallen_willow":
			_fallen_willow(art)
		"crate_stack":
			_crate_stack(art,variant)
		"cart":
			_cart(art)
		"street_barrier":
			_street_barrier(art)
		"street_rubble":
			_street_rubble(art,variant)
		"terrace_house":
			_terrace_house(art,variant)
		"inn":
			_inn(art)
		"chapel":
			_chapel(art)
		"back_house":
			_back_house(art,variant)
		"clock_tower":
			_clock_tower(art)
		"fountain":
			_fountain(art)
		"plaza_bench":
			_plaza_bench(art)
		"flower_box":
			_flower_box(art,variant)
		"heron":
			_heron(art)
		"resident":
			_resident(art,variant)
	var mesh := art.mesh(paper)
	meshes[key] = mesh
	return mesh

func _clock_tower(art: Brush) -> void:
	var plaster := Color("#b2a287")
	var stone := Color("#796c69")
	var roof := Color("#6b7a79")
	art.box(Vector3(0,0.17,0),Vector3(3.33,0.34,2.67),stone)
	art.box(Vector3(0,2.85,0),Vector3(2.69,5.21,2.16),plaster)
	for i in 3:
		var y := 1.09+i*1.42
		art.box(Vector3(0,y,0),Vector3(2.78,0.055,2.21),plaster.darkened(0.13))
	art.box(Vector3(0,4.07,0),Vector3(2.91,0.17,2.36),stone)
	for x in [-1.18,1.18]:
		art.box(Vector3(x,2.04,1.092),Vector3(0.20,3.36,0.11),plaster.lightened(0.16))
	_window(art,0.0,1.65,1.098,0.91,stone)
	art.laminate(Brush.oval(Vector2(0,4.63),Vector2(0.68,0.68),24),1.128,0.12,stone)
	art.laminate(Brush.oval(Vector2(0,4.63),Vector2(0.58,0.58),24),1.167,0.084,CREAM)
	for tick in 12:
		var direction := Vector2(0,1).rotated(TAU*tick/12.0)
		art.line(Vector2(0,4.63)+direction*0.41,Vector2(0,4.63)+direction*0.51,0.034,1.176,INK)
	art.line(Vector2(0,4.63),Vector2(-0.18,4.87),0.061,1.185,INK)
	art.line(Vector2(0,4.63),Vector2(0.36,4.57),0.039,1.185,INK)
	art.box(Vector3(0,5.42,0),Vector3(3.16,0.21,2.68),stone)
	_gable(art,1.56,1.28,5.55,1.30,plaster,roof)
	art.box(Vector3(0,7.04,0),Vector3(0.14,0.37,0.14),CUT)
	art.laminate(Brush.oval(Vector2(0,7.19),Vector2(0.16,0.14),10),0.089,0.16,GOLD)

func _fountain(art: Brush) -> void:
	var stone := Color("#a99b89")
	var water := Color("#779c96")
	var outline := Brush.oval(Vector2.ZERO,Vector2(1.56,1.32),10)
	art.flat(outline,0.044,stone.darkened(0.19))
	art.flat(Brush.oval(Vector2.ZERO,Vector2(1.36,1.13),10),0.198,water)
	for side in outline.size():
		var start := outline[side]
		var finish := outline[(side+1)%outline.size()]
		var mid := (start+finish)*0.5
		var chord := finish-start
		art.transform = Transform3D(Basis(Vector3.UP,-chord.angle()),Vector3(mid.x,0,mid.y))
		art.box(Vector3(0,0.126,0),Vector3(chord.length()+0.056,0.26,0.14),stone)
		art.box(Vector3(0,0.27,0),Vector3(chord.length()+0.066,0.081,0.21),stone.lightened(0.23))
	art.transform = Transform3D.IDENTITY
	art.box(Vector3(0,0.38,0),Vector3(0.47,0.29,0.46),stone)
	art.box(Vector3(0,0.67,0),Vector3(0.24,0.51,0.23),stone.darkened(0.11))
	var basin := Brush.oval(Vector2.ZERO,Vector2(0.64,0.59),10)
	art.flat(basin,0.93,stone.lightened(0.26))
	art.flat(Brush.oval(Vector2.ZERO,Vector2(0.55,0.48),10),0.937,water)
	for turn in 3:
		art.transform = Transform3D(Basis(Vector3.UP,TAU*turn/3.0),Vector3.ZERO)
		art.laminate(Brush.outline([-0.049,0.91,-0.055,1.24,-0.16,1.50,-0.44,1.31,-0.73,0.25,-0.62,0.24,-0.31,1.20,-0.11,1.34,0.032,1.10,0.028,0.91]),
			0.050,0.040,Color("#afcfc5"))
	art.transform = Transform3D.IDENTITY

func _plaza_bench(art: Brush) -> void:
	var timber := Color("#a58059")
	for x: float in [-0.65,0.65]:
		art.box(Vector3(x,0.22,0),Vector3(0.18,0.45,0.62),CUT)
		art.box(Vector3(x,0.54,-0.23),Vector3(0.13,0.89,0.13),CUT)
	for i in 3:
		art.box(Vector3(0,0.46,0.19-i*0.18),Vector3(1.77,0.087,0.145),timber)
		art.box(Vector3(0,0.66+i*0.092,-0.23),Vector3(1.77,0.070,0.082),timber.lightened(0.14))

func _flower_box(art: Brush, variant: int) -> void:
	var pot := Color("#a26851") if variant == 0 else Color("#b99466")
	art.box(Vector3(0,0.20,0),Vector3(1.25,0.40,0.65),pot)
	art.box(Vector3(0,0.405,0),Vector3(1.38,0.13,0.74),pot.lightened(0.17))
	art.box(Vector3(0,0.478,0),Vector3(1.17,0.035,0.57),CUT)
	for i in 7:
		var x := -0.48+i*0.16
		var h := 0.75+sin(i*2.43)*0.11
		art.laminate(Brush.outline([x-0.038,0.49,x-0.15,0.67,x-0.03,0.63,x+0.04,h+0.025,x+0.073,h,
			x+0.036,0.61,x+0.19,0.64,x+0.04,0.50]),0.15+0.030*(i%2),0.052,SAGE.lightened(0.14))
		var ink := Color("#c86c57") if (i+variant)%3 else Color("#f0cf78")
		art.laminate(Brush.oval(Vector2(x+0.052,h+0.018),Vector2(0.096,0.088),7),0.20+0.030*(i%2),0.054,ink)
		art.laminate(Brush.oval(Vector2(x+0.052,h+0.018),Vector2(0.035,0.033),6),0.222+0.030*(i%2),0.033,CREAM)

func _heron(art: Brush) -> void:
	var plume := Color("#c1cac0")
	for x: float in [-0.17,-0.05]:
		art.laminate(Brush.outline([x-0.029,0,x+0.042,0,x+0.17,0.69,x+0.12,0.71]),0.052,0.066,CUT)
	art.card(Brush.outline([-0.70,0.64,-0.41,0.92,-0.14,1.01,0.16,0.90,0.28,1.08,0.16,1.40,0.23,1.67,
		0.44,1.71,0.63,1.59,0.51,1.50,0.37,1.51,0.34,1.38,0.46,1.12,0.40,0.87,0.23,0.68,-0.28,0.60]),
		0.108,0.15,plume,CUT)
	art.laminate(Brush.outline([-0.55,0.71,-0.35,0.91,-0.02,0.94,0.19,0.85,0.09,0.74,-0.19,0.75,-0.36,0.66]),
		0.15,0.055,Color("#879fa1"))
	art.laminate(Brush.outline([0.53,1.60,0.98,1.52,0.56,1.51]),0.137,0.061,Color("#d1a569"))
	art.laminate(Brush.oval(Vector2(0.465,1.604),Vector2(0.030,0.026),6),0.160,0.045,INK)


func _willow_plane(art: Brush, variant: int) -> void:
	var leaf: Color = [Color("#6b9b79"), Color("#728e61"), Color("#668e82")][variant]
	art.card(Brush.outline([-0.58,0,-0.36,0.44,-0.29,1.88,-0.72,2.82,-1.08,3.15,-0.94,3.52,-0.62,3.40,0.00,2.56,0.35,3.14,0.58,3.29,0.80,3.07,0.31,2.17,0.28,0.41,0.53,0]),
		0.095, 0.19, CUT, INK)
	art.line(Vector2(-0.29,0.17),Vector2(-0.15,2.12),0.085,0.101,CUT.lightened(0.29))
	art.card(Brush.outline([-2.05,2.64,-2.11,3.10,-1.84,3.72,-1.28,4.14,-0.73,4.12,-0.22,4.50,0.51,4.51,1.13,4.30,1.59,4.34,2.05,3.94,2.23,3.38,2.0,2.64,1.55,2.47,1.05,2.58,0.56,2.4,-0.05,2.58,-0.58,2.39,-1.17,2.62,-1.60,2.35]),
		0.093, 0.184, leaf.darkened(0.14), INK)
	for i in 7:
		var x := -1.68 + i * 0.55
		var crest := 3.69 + sin(float(i) * 0.48) * 0.60
		var hem := 1.79 + cos(float(i)*1.33) * 0.28
		var shift := -0.32 if i < 3 else 0.24
		var strand := Brush.outline([x-0.34,crest-0.26,x-0.16,crest,x+0.24,crest-0.06,x+0.31,crest-0.61,
			x+shift+0.14,hem+0.24,x+shift,hem,x+shift-0.19,hem+0.14,x-0.39,crest-0.94])
		var tint := leaf.lerp(CREAM, 0.10 + float(i % 3) * 0.12)
		art.card(strand, 0.135 + i * 0.012, 0.043, tint, INK)
		art.line(Vector2(x-0.09,crest-0.23),Vector2(x+shift,hem+0.30),0.053,0.139+i*0.012,tint.lightened(0.22))
		for cell in 3:
			var y := crest-0.49-float(cell)*0.39
			art.face(Brush.oval(Vector2(x+0.025+shift*cell*0.24,y),Vector2(0.105,0.074),7),0.141+i*0.012,tint.darkened(0.22))


func _reeds(art: Brush, variant: int) -> void:
	var seed_color: Color = [GOLD, Color("#ba9061"), Color("#a3aa6e")][variant]
	for i in 7:
		var x := (i - 3) * 0.24
		var top := 1.20 + sin((i+variant)*2.20) * 0.48
		var z := i * 0.058 - 0.20
		art.laminate(Brush.outline([x*0.58,0,x+0.13,top*0.48,x+0.25,top*0.79,x+0.03,top*0.56,x-0.071,0]),
			z, 0.045, SAGE.lightened(0.13 + i * 0.033))
		if i % 2 == 0:
			art.line(Vector2(x*0.68,0), Vector2(x-0.11,top), 0.052, z+0.015, SAGE)
			art.card(Brush.oval(Vector2(x-0.11,top),Vector2(0.10,0.225),8),z+0.030,0.085,seed_color,CUT)


func _resident(art: Brush, variant: int) -> void:
	var coat: Color = [Color("#ae6b55"),Color("#528183"),Color("#777b58"),Color("#b68b56"),Color("#687287")][variant]
	var skin: Color = [Color("#d09b72"),Color("#bd835e"),Color("#e2b385"),Color("#98684f"),Color("#d8a47d")][variant]
	var hair: Color = [CUT,Color("#554341"),CUT.darkened(0.24),Color("#69504e"),Color("#c0b0a6")][variant]
	var boot := CUT.darkened(0.23)
	var child := variant == 3
	if child:
		art.transform = Transform3D(Basis.from_scale(Vector3(0.84,0.75,0.83)),Vector3.ZERO)
	var hem := 0.52 if variant in [0,1] else 0.70
	for side: float in [-1,1]:
		art.box(Vector3(side*0.105,hem*0.48,0),Vector3(0.13,hem*0.92,0.18),coat.darkened(0.30))
		art.box(Vector3(side*0.108,0.063,0.04),Vector3(0.165,0.126,0.25),boot)
	art.card(Brush.outline([-0.28,hem-0.12,-0.20,0.91,-0.14,1.10,0.16,1.12,0.25,0.93,0.27,hem-0.10,0.05,hem-0.15]),
		0.128,0.245,coat,CUT)
	for side: float in [-1,1]:
		var hand := Vector2(side*0.33,0.69)
		if variant in [2,3] and side > 0.0: hand = Vector2(0.35,1.08 if child else 0.87)
		art.line(Vector2(side*0.19,0.99),hand,0.136,0.145,coat.lightened(0.14))
		art.laminate(Brush.oval(hand,Vector2(0.068,0.067),8),0.145,0.14,skin)
	art.card(Brush.outline([-0.15,1.16,-0.18,1.30,-0.12,1.43,0.09,1.46,0.17,1.37,0.16,1.19,0.07,1.10,-0.07,1.11]),
		0.118,0.227,skin,CUT)
	if variant in [0,2,3]:
		var hat := coat.darkened(0.21) if variant != 0 else Color("#d8b879")
		art.laminate(Brush.outline([-0.22,1.31,-0.14,1.47,-0.06,1.50,0.13,1.47,0.19,1.37,0.28,1.34,0.09,1.30]),
			0.141,0.24,hat)
	else:
		art.laminate(Brush.outline([-0.18,1.20,-0.20,1.37,-0.10,1.48,0.08,1.49,0.16,1.44,0.19,1.31,
			0.09,1.37,-0.08,1.29,-0.10,1.19]),0.142,0.24,hair)
	for eye: float in [-0.069,0.075]:
		art.face(Brush.oval(Vector2(eye,1.276),Vector2(0.016,0.019),6),0.124,boot)
	if child:
		art.line(Vector2(-0.19,0.98),Vector2(0.12,0.89),0.075,0.147,Color("#a0554c"))
	elif variant == 0:
		art.laminate(Brush.outline([-0.12,0.53,-0.17,0.79,0.17,0.79,0.12,0.53]),0.148,0.042,CREAM.darkened(0.11))
		art.box(Vector3(0.33,0.52,0.16),Vector3(0.23,0.22,0.22),Color("#b88d58"))
	elif variant == 1:
		art.laminate(Brush.outline([-0.23,1.0,-0.13,1.13,0.17,1.11,0.26,0.95,0.02,0.82]),
			0.153,0.055,coat.lightened(0.33))
	elif variant == 2:
		art.line(Vector2(-0.12,1.07),Vector2(0.20,0.58),0.049,0.139,CUT)
		art.box(Vector3(0.20,0.57,0.16),Vector3(0.21,0.19,0.12),Color("#b48a56"))
	else:
		art.box(Vector3(0.33,0.32,0.12),Vector3(0.045,0.62,0.061),CUT)
		art.laminate(Brush.outline([-0.10,1.15,0.14,1.16,0.10,1.07,-0.03,1.05]),
			0.124,0.034,hair)
	art.transform = Transform3D.IDENTITY


func _row_house(art: Brush, variant: int) -> void:
	var plaster: Color = [Color("#ba8e69"), Color("#ad7269"), Color("#8d9a81")][variant]
	var tiles: Color = [Color("#905544"), Color("#75544f"), Color("#536e66")][variant]
	var trim := CREAM.lerp(plaster, 0.38)
	var high := 3.55 + float(variant) * 0.46
	var ridge := high + 1.92
	var front := 2.31
	art.box(Vector3(0,high*0.5,0),Vector3(4.6,high,front*2),plaster)
	art.box(Vector3(0,0.24,0),Vector3(4.68,0.48,front*2.02),STONE.darkened(0.10))
	art.card(Brush.outline([-2.30,high-0.05,0,ridge-0.09,2.30,high-0.05]),front,front*2,plaster.lightened(0.08),CUT)
	art.box(Vector3(0,high-0.15,0),Vector3(4.73,0.19,front*2.04),trim)
	for side in [-1,1]:
		var eave := Vector2(2.53*side,high-0.17)
		var peak := Vector2(0,ridge)
		var slope := eave - peak if side == 1 else peak - eave
		var center := (peak+eave)*0.5
		art.transform = Transform3D(Basis(Vector3.BACK,slope.angle()),Vector3(center.x,center.y,0))
		art.box(Vector3(0,-0.09,0),Vector3(slope.length(),0.19,5.20),tiles.darkened(0.14))
		for course in 6:
			var width := slope.length()/6.0
			var x := -0.5*slope.length()+(course+0.5)*width
			art.box(Vector3(x,0.013,0),Vector3(width-0.022,0.033,5.22),tiles.lightened(float(course % 3)*0.08))
			for joint in range(-2, 3):
				var z := float(joint)*0.96+float(course%2)*0.22
				art.rect(x-width*0.35,z-0.033,x+width*0.35,z+0.033,0.041,tiles.darkened(0.17))
	art.transform = Transform3D.IDENTITY
	art.card(Brush.outline([-0.28,ridge-0.20,0,ridge+0.065,0.28,ridge-0.20,0.24,ridge-0.23,0,ridge-0.026,-0.24,ridge-0.23]),
		2.64,5.28,tiles.lightened(0.22),CUT)
	art.box(Vector3(1.05,high+1.51,-0.83),Vector3(0.52,1.67,0.53),plaster.darkened(0.31))
	art.box(Vector3(1.05,high+2.37,-0.83),Vector3(0.66,0.14,0.64),tiles)
	art.card(Brush.outline([-0.52,0,-0.53,1.43,-0.37,1.72,0.0,1.83,0.37,1.72,0.53,1.43,0.52,0]),
		front+0.091,0.12,INK,CUT)
	art.box(Vector3(0,0.075,front+0.23),Vector3(1.43,0.15,0.62),STONE)
	for wing in [-1,1]:
		var x := float(wing) * 1.43
		_window(art,x,1.28,front+0.07,1.0,trim)
		_window(art,x*0.61,high-0.82,front+0.07,0.87,trim)
	_window(art,0,high+0.74,front+0.024,0.61,trim)
	for side in [-1, 1]:
		art.transform = Transform3D(Basis(Vector3.UP, side*PI*0.5), Vector3(float(side)*2.31,0,0))
		for lateral in [-1.2, 0.92]:
			_window(art,lateral,high-1.06,0.034,0.78,trim)
			if variant == 1:
				_window(art,lateral,1.37,0.034,0.86,trim)
	art.transform = Transform3D.IDENTITY
	if variant != 1:
		var canopy := WARM if variant == 0 else Color("#668677")
		_awning(art,Vector3(0,2.43,front+0.53),4.03,0.85,canopy)


func _window(art: Brush, x: float, y: float, face: float, scale: float, frame: Color) -> void:
	art.box(Vector3(x,y,face),Vector3(0.85,0.92,0.12)*scale,INK)
	art.box(Vector3(x,y,face+0.071),Vector3(0.66,0.72,0.043)*scale,GOLD.lightened(0.31))
	art.box(Vector3(x,y,face+0.104),Vector3(0.050,0.75,0.040)*scale,frame.darkened(0.25))
	art.box(Vector3(x,y-0.02,face+0.104),Vector3(0.68,0.040,0.041)*scale,frame.darkened(0.25))
	art.box(Vector3(x,y-0.43*scale,face+0.13),Vector3(0.93,0.11,0.26)*scale,frame)


func _awning(art: Brush, center: Vector3, width: float, length: float, main: Color) -> void:
	art.transform = Transform3D(Basis(Vector3.RIGHT, 0.24),center)
	for index in 9:
		var edge := width/9.0
		var x := -width*0.5+(index+0.5)*edge
		var ink := main if index%2==0 else CREAM
		art.box(Vector3(x,0,0),Vector3(edge-0.009,0.066,length),ink)
		art.card(Brush.outline([x-edge*0.49,0,x+edge*0.49,0,x+edge*0.40,-0.14,x,-0.20,x-edge*0.40,-0.14]),
			length/2.0+0.014,0.046,ink.darkened(0.07),CUT)
	art.transform = Transform3D.IDENTITY


func _market(art: Brush, variant: int) -> void:
	for side in [-1,1]:
		for z in [-0.65,0.65]:
			art.box(Vector3(side*1.42,1.18,z),Vector3(0.14,2.36,0.14),CUT)
	art.box(Vector3(0,0.73,0.08),Vector3(2.95,0.18,1.54),CREAM.darkened(0.23))
	art.box(Vector3(0,0.42,0.68),Vector3(2.86,0.68,0.13),Color("#996b4a"))
	_awning(art,Vector3(0,2.31,0),3.32,1.72,WARM if variant == 0 else Color("#577c70"))
	for crate in 3:
		var x := (crate-1)*0.79
		art.box(Vector3(x,0.91,0.1),Vector3(0.63,0.22,0.54),CUT.lightened(0.12))
		for item in 3:
			art.box(Vector3(x+(item-1)*0.135,1.05,-0.03+float(item%2)*0.19),Vector3(0.21,0.16,0.22),GOLD if crate == 1 else WARM.lightened(crate*0.1))


func _gate_pier(art: Brush) -> void:
	art.box(Vector3(0,0.24,0),Vector3(1.94,0.48,1.78),STONE.darkened(0.20))
	for course in 11:
		var y := 0.62 + course * 0.305
		var color := STONE.lerp(CREAM, 0.08 + float(course%3)*0.12)
		art.box(Vector3(0,y,0),Vector3(1.52,0.30,1.48),color)
		art.box(Vector3(-0.42 if course%2 == 0 else 0.27,y,0.747),Vector3(0.043,0.24,0.010),color.darkened(0.26))
	art.box(Vector3(0,3.64,0),Vector3(1.72,0.23,1.71),CREAM.darkened(0.28))
	art.box(Vector3(0,3.88,0),Vector3(1.98,0.23,1.98),INK)
	for row in 5:
		var width := 1.88 - row*0.32
		art.box(Vector3(0,4.03+row*0.16,0),Vector3(width,0.166,width),WARM.darkened(0.07*row))
	art.box(Vector3(0,4.81,0),Vector3(0.19,0.24,0.19),GOLD)
	_window(art,0,2.60,0.77,0.82,INK)
	art.card(Brush.outline([-0.26,1.53,0.26,1.53,0.26,1.96,0,2.18,-0.26,1.96]),0.78,0.06,WARM,CUT)
	art.face(Brush.oval(Vector2(0,1.83),Vector2(0.115,0.117),10),0.786,CREAM)


func _well(art: Brush) -> void:
	for step in 3:
		var width := 2.10 - step*0.23
		art.box(Vector3(0,0.09+step*0.17,0),Vector3(width,0.17,width),STONE.lightened(step*0.09))
	art.box(Vector3(0,0.51,0),Vector3(1.37,0.13,1.37),Color("#658f83"))
	for side in [-1,1]:
		art.box(Vector3(side*0.82,1.17,0),Vector3(0.18,1.64,0.20),CUT)
	art.box(Vector3(0,1.84,0.02),Vector3(1.85,0.10,0.16),CUT)
	art.box(Vector3(0,1.53,0.12),Vector3(0.31,0.44,0.26),CREAM.darkened(0.29))
	_awning(art,Vector3(0,2.10,0.14),2.33,1.64,Color("#6f8b68"))


func _fence(art: Brush) -> void:
	for post in range(-2, 3):
		var x := post * 0.68
		art.card(Brush.outline([x-0.09,0,x+0.09,0,x+0.11,0.80,x,0.94,x-0.11,0.80]),0.10,0.15,CUT.lightened(0.18),INK)
	for y in [0.22,0.61]:
		art.box(Vector3(0,y,0.12),Vector3(2.94,0.125,0.11),CREAM.darkened(0.31))


func _straw(art: Brush) -> void:
	var trim := Brush.oval(Vector2(0,0.57),Vector2(0.67,0.53),10)
	art.card(trim,0.62,1.14,GOLD.darkened(0.10),CUT)
	art.face(Brush.oval(Vector2(-0.02,0.57),Vector2(0.53,0.42),11),0.621,CREAM.darkened(0.10))
	art.face(Brush.oval(Vector2(-0.02,0.57),Vector2(0.43,0.31),11),0.624,GOLD.darkened(0.13))
	art.face(Brush.oval(Vector2(0.015,0.56),Vector2(0.31,0.22),10),0.627,CREAM.darkened(0.05))
	art.face(Brush.oval(Vector2(0.015,0.55),Vector2(0.16,0.11),9),0.630,GOLD.darkened(0.14))


func _deadwood_plane(art: Brush, side: int) -> void:
	var height := 4.15 if side == 0 else 3.73
	var grey := Color("#777665")
	art.card(Brush.outline([-0.74,0,-0.38,0.38,-0.27,1.62,-0.61,2.61,-1.29,3.29,-1.22,3.56,-0.77,3.32,-0.33,2.91,
		-0.31,3.62,-0.12,height,0.12,height-0.16,0.09,3.09,0.34,2.53,0.82,2.92,1.19,3.13,1.29,2.89,
		0.78,2.26,0.30,1.85,0.38,0.38,0.65,0]),0.111,0.223,grey,INK)
	art.line(Vector2(-0.24,0.15),Vector2(-0.10,2.01),0.10,0.117,grey.lightened(0.27))
	art.line(Vector2(-0.08,1.74),Vector2(0.51,2.48),0.083,0.118,grey.lightened(0.21))
	for tuft in 4:
		var x := -0.37+tuft*0.23
		art.laminate(Brush.oval(Vector2(x,0.27+sin(tuft*1.9)*0.14),Vector2(0.24,0.11),8),0.125+tuft*0.004,0.035,SAGE.lightened(tuft*0.08))


func _topiary(art: Brush) -> void:
	art.box(Vector3(0,0.33,0),Vector3(0.82,0.66,0.82),Color("#9f725a"))
	art.box(Vector3(0,0.62,0),Vector3(0.94,0.15,0.94),Color("#bf8e71"))
	art.box(Vector3(0,1.04,0),Vector3(0.19,0.84,0.20),CUT)
	for yaw in [0.32,1.82]:
		art.transform = Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)
		art.card(Brush.oval(Vector2(0,1.92),Vector2(0.56,0.82),11),0.10,0.20,INK,SAGE)
		art.laminate(Brush.oval(Vector2(0,1.98),Vector2(0.44,0.64),10),0.134,0.078,SAGE.lightened(0.28))
		art.line(Vector2(-0.23,1.65),Vector2(0.20,2.35),0.060,0.138,SAGE.lightened(0.48))


func _stump(art: Brush, variant: int) -> void:
	var wood := Color("#6f6851").lightened(variant*0.07)
	art.card(Brush.outline([-1.09,0,-0.67,0.36,-0.53,0.94,-0.49,1.54,-0.26,1.66,0.11,1.57,0.52,1.68,0.62,1.35,0.51,0.54,0.75,0.28,1.07,0]),
		0.48,0.97,wood,CUT)
	for root in 3:
		var x := (root-1)*0.37
		art.laminate(Brush.outline([x-0.49,0,x-0.05,0.40,x-0.12,1.18,x+0.12,1.29,x+0.27,0.43,x+0.38,0]),
			0.55+root*0.037,0.10,wood.lightened(root*0.13))
	art.flat(Brush.oval(Vector2(0,-0.012),Vector2(0.50,0.41),10),1.60,CREAM.darkened(0.29))
	art.flat(Brush.oval(Vector2(0.045,-0.025),Vector2(0.325,0.27),9),1.603,CUT.lightened(0.24))
	art.flat(Brush.oval(Vector2(0.065,-0.02),Vector2(0.21,0.16),9),1.605,CREAM.darkened(0.26))


func _fallen_willow(art: Brush) -> void:
	art.card(Brush.outline([-2.02,0.09,-2.16,0.36,-1.95,0.66,-1.63,0.75,-0.9,0.51,-0.55,0.59,-0.21,0.92,0.14,0.94,
		0.25,0.69,0.65,0.65,1.62,0.72,2.02,0.86,2.11,0.61,1.87,0.19,1.4,0.09,0.60,0.20,-0.20,0,-1.08,0.06]),
		0.49,0.98,Color("#776651"),INK)
	art.line(Vector2(-1.85,0.36),Vector2(-0.83,0.23),0.102,0.495,CUT.lightened(0.39))
	art.line(Vector2(0.06,0.22),Vector2(1.82,0.49),0.084,0.498,CUT.lightened(0.35))
	for moss in 6:
		var x := -1.49+moss*0.55
		var z := 0.496+moss*0.001
		var y := 0.59 + sin(moss*2.37)*0.095
		art.laminate(Brush.oval(Vector2(x,y),Vector2(0.33,0.134),9),z+0.028,0.043,SAGE.lightened(0.18+moss*0.025))


func _crate(art: Brush, at: Vector3, size: Vector3, color: Color) -> void:
	art.box(at,size,color)
	var front := at.z+size.z/2.0
	for edge in [-1,1]:
		art.box(Vector3(at.x,at.y+edge*(size.y*0.41),front),Vector3(size.x*1.04,size.y*0.15,0.11),CUT.lightened(0.24))
	art.line(Vector2(at.x-size.x*0.41,at.y-size.y*0.32),Vector2(at.x+size.x*0.41,at.y+size.y*0.32),
		size.y*0.12,front+0.062,CREAM.darkened(0.28))


func _crate_stack(art: Brush, variant: int) -> void:
	var crate := Color("#a88358").lightened(variant*0.06)
	_crate(art,Vector3(-0.31,0.37,-0.23),Vector3(1.22,0.74,1.13),crate)
	_crate(art,Vector3(0.50,0.29,0.38),Vector3(0.92,0.58,0.91),crate.darkened(0.18))
	_crate(art,Vector3(-0.27,1.03,-0.13),Vector3(0.97,0.58,0.91),crate.lightened(0.12))
	if variant != 0:
		_crate(art,Vector3(0.37,0.82,0.23),Vector3(0.55,0.46,0.57),crate.darkened(0.12))


func _cart(art: Brush) -> void:
	var bed := Color("#855a40")
	art.box(Vector3(0,0.51,-0.20),Vector3(2.36,0.14,1.14),bed)
	for x in [-1.1,1.1]:
		art.box(Vector3(x,0.74,-0.23),Vector3(0.14,0.41,1.17),bed.lightened(0.14))
	for end in [-0.76,0.31]:
		art.box(Vector3(0,0.78,end),Vector3(2.34,0.43,0.16),bed.lightened(0.12))
	for x in [-0.60,0.56]:
		art.box(Vector3(x,0.31,0.7),Vector3(0.12,0.11,1.46),CUT)
		var hub := Vector2(x*1.8,0.28)
		art.card(Brush.oval(hub,Vector2(0.34,0.30),12),0.48,0.16,CUT,INK)
		art.face(Brush.oval(hub,Vector2(0.235,0.209),10),0.482,GOLD.darkened(0.26))
		art.face(Brush.oval(hub,Vector2(0.10,0.09),9),0.484,CUT)
	_crate(art,Vector3(0.15,1.0,-0.36),Vector3(0.8,0.86,0.79),Color("#af865e"))


func _street_barrier(art: Brush) -> void:
	for post in [-1.5,-0.55,0.55,1.5]:
		art.box(Vector3(post,0.39,0),Vector3(0.18,0.78,0.26),CUT)
		art.box(Vector3(post,0.085,0),Vector3(0.26,0.17,0.69),CUT.lightened(0.13))
	art.box(Vector3(0,0.62,0.055),Vector3(3.55,0.30,0.21),WARM.darkened(0.22))
	for panel in 8:
		var x := -1.71+panel*0.42
		art.face(Brush.outline([x,0.47,x+0.19,0.47,x+0.37,0.77,x+0.18,0.77]),0.164,CREAM.darkened(0.12))


func _street_rubble(art: Brush, variant: int) -> void:
	for slab in 4:
		var x := -0.60 + slab*0.39
		var z := cos(slab*2.21+variant)*0.17
		var top := 0.35+sin((slab+variant)*2.20)*0.17
		var tint := STONE.lerp(WARM, float((slab+variant)%3)*0.32)
		art.card(Brush.outline([x-0.29,0,x-0.25,top*0.62,x-0.095,top,x+0.15,top*0.88,x+0.29,top*0.44,x+0.21,0]),
			z+0.21,0.42,tint,CUT)
		art.line(Vector2(x-0.15,0.094),Vector2(x+0.10,top*0.67),0.045,z+0.213,tint.lightened(0.23))


func _gable(art: Brush, width: float, depth: float, wall_top: float, rise: float, wall: Color, roof: Color) -> void:
	var peak := Vector2(0,wall_top+rise)
	art.card(Brush.outline([-width,wall_top-0.07,0,peak.y-0.08,width,wall_top-0.07]),depth,depth*2,wall,CUT)
	for side in [-1,1]:
		var eave := Vector2(side*(width+0.23),wall_top-0.21)
		var rail := eave-peak if side == 1 else peak-eave
		var mid := (eave+peak)*0.5
		art.transform = Transform3D(Basis(Vector3.BACK,rail.angle()),Vector3(mid.x,mid.y,0))
		art.box(Vector3(0,-0.09,0),Vector3(rail.length(),0.18,depth*2+0.46),roof)
		for band in 4:
			var x := -rail.length()*0.5+(band+0.2)*rail.length()*0.25
			art.box(Vector3(x,0.009,0),Vector3(0.074,0.042,depth*2+0.49),roof.lightened(0.20))
	art.transform = Transform3D.IDENTITY
	art.card(Brush.outline([-0.23,peak.y-0.13,0,peak.y+0.06,0.23,peak.y-0.13,0.19,peak.y-0.18,0,peak.y-0.03,-0.19,peak.y-0.18]),
		depth+0.26,depth*2+0.52,roof.lightened(0.17),CUT)


func _terrace_house(art: Brush, variant: int) -> void:
	var brick := Color("#a66d5e") if variant == 0 else Color("#af9061")
	var front := 1.97
	art.box(Vector3(0,2.04,0),Vector3(3.83,4.08,front*2),brick)
	art.box(Vector3(0,1.98,0),Vector3(3.88,0.14,front*2.09),CREAM.darkened(0.28))
	art.box(Vector3(0,4.13,0),Vector3(3.92,0.28,front*2.08),brick.darkened(0.28))
	for step in 4:
		var width := 3.87-step*0.82
		art.box(Vector3(0,4.28+step*0.32,front-0.19),Vector3(width,0.32,0.49),brick.lightened(step*0.055))
		art.box(Vector3(0,4.45+step*0.32,front-0.16),Vector3(width+0.09,0.080,0.56),CREAM.darkened(0.28))
	_gable(art,1.73,front-0.59,3.91,0.83,brick,Color("#6a6865"))
	art.box(Vector3(-0.56,0.91,front+0.06),Vector3(0.91,1.82,0.19),INK)
	_window(art,0.89,1.15,front+0.065,1.08,CREAM.darkened(0.17))
	for x in [-0.89,0.0,0.89]:
		_window(art,x,3.06,front+0.06,0.81,CREAM.darkened(0.13))
	art.box(Vector3(0,2.49,front+0.21),Vector3(2.94,0.14,0.62),CUT)
	for p in range(-5,6):
		art.box(Vector3(p*0.265,2.67,front+0.46),Vector3(0.039,0.35,0.06),INK)
	art.box(Vector3(0,2.88,front+0.47),Vector3(2.83,0.068,0.075),INK)
	_side_windows(art,1.918,3.17,CREAM.darkened(0.13))


func _inn(art: Brush) -> void:
	var plaster := Color("#c09569")
	var front := 2.41
	art.box(Vector3(0,1.55,0),Vector3(5.6,3.1,front*2),plaster)
	art.box(Vector3(0,0.19,0),Vector3(5.64,0.38,front*2.02),STONE.darkened(0.10))
	_gable(art,2.80,front,3.11,1.4,plaster.lightened(0.19),Color("#536c65"))
	art.card(Brush.outline([-0.54,0,-0.54,1.51,-0.35,1.80,0.33,1.80,0.54,1.51,0.54,0]),
		front+0.105,0.12,INK,CUT)
	for x in [-1.5,1.49]:
		_window(art,x,1.25,front+0.073,1.36,CREAM.darkened(0.25))
		_window(art,x*0.56,2.48,front+0.071,0.71,CREAM.darkened(0.12))
	_awning(art,Vector3(0,2.04,front+0.61),5.06,1.0,Color("#618579"))
	art.box(Vector3(1.77,2.26,front+0.77),Vector3(0.16,0.12,1.1),CUT)
	art.card(Brush.oval(Vector2(1.77,1.94),Vector2(0.32,0.27),9),front+1.33,0.094,WARM,CUT)
	art.face(Brush.oval(Vector2(1.77,1.94),Vector2(0.15,0.11),9),front+1.334,GOLD)
	_side_windows(art,2.809,1.47,CREAM.darkened(0.21))


func _chapel(art: Brush) -> void:
	var stone := Color("#aea591")
	var slate := Color("#586763")
	art.box(Vector3(0,1.91,-0.83),Vector3(5.06,3.82,5.60),stone)
	_gable(art,2.53,3.54,3.85,1.78,stone.lightened(0.08),slate)
	art.box(Vector3(0,3.08,2.17),Vector3(2.12,6.16,2.24),stone.lightened(0.08))
	for band in [0.33,2.9,5.44,6.16]:
		art.box(Vector3(0,band,2.17),Vector3(2.23,0.14,2.36),STONE.darkened(0.05))
	for side in [-1,1]:
		art.box(Vector3(side*1.02,2.98,3.30),Vector3(0.18,5.84,0.14),stone.lightened(0.28))
	art.card(Brush.outline([-0.53,0,-0.54,1.54,0,2.10,0.53,1.54,0.53,0]),3.315,0.17,INK,CUT)
	art.card(Brush.oval(Vector2(0,3.72),Vector2(0.45,0.46),13),3.33,0.10,INK,CUT)
	art.face(Brush.oval(Vector2(0,3.72),Vector2(0.35,0.36),12),3.334,GOLD.lightened(0.46))
	for ray in 6:
		var a := TAU*ray/6.0
		art.line(Vector2(0,3.72),Vector2(cos(a)*0.33,3.72+sin(a)*0.34),0.040,3.337,INK)
	_window(art,0,5.60,3.32,0.78,CREAM.darkened(0.18))
	for step in 7:
		var width := 2.43-step*0.296
		art.box(Vector3(0,6.16+(step+0.5)*0.288,2.17),Vector3(width,0.292,width),slate.lightened((step%3)*0.055))
	art.box(Vector3(0,8.68,2.17),Vector3(0.119,0.99,0.102),CUT)
	art.box(Vector3(0,8.83,2.17),Vector3(0.58,0.121,0.106),CUT)
	for stair in 3:
		art.box(Vector3(0,0.04+stair*0.05,3.43+0.15*(2-stair)),Vector3(1.88-stair*0.13,0.10+stair*0.04,0.37),STONE)
	for side in [-1,1]:
		art.transform = Transform3D(Basis(Vector3.UP,side*PI*0.5),Vector3(side*2.53,0,-0.81))
		for window_x in [-1.54,0,1.54]:
			var glass := Brush.outline([window_x-0.31,1.59,window_x-0.31,2.77,window_x,3.31,
				window_x+0.31,2.77,window_x+0.31,1.59])
			art.card(glass,0.043,0.063,INK,CUT)
			var inset := Transform2D(0,Vector2(0.70,0.86),0,Vector2(window_x*0.30,0.33))*glass
			art.face(inset,0.048,GOLD.lightened(0.26))
			art.line(Vector2(window_x,1.79),Vector2(window_x,3.0),0.05,0.052,INK)
	art.transform = Transform3D.IDENTITY


func _back_house(art: Brush, variant: int) -> void:
	var chalk: Color = [Color("#9b8c79"),Color("#a98c76"),Color("#7c9182")][variant]
	var height := 3.45+variant*0.31
	art.box(Vector3(0,height*0.5,0),Vector3(4.66,height,4.10),chalk)
	_gable(art,2.33,2.05,height,1.67,chalk.lightened(0.09),chalk.darkened(0.39))
	for x in [-1.34,1.41]:
		_window(art,x,height-0.88,2.074,0.95,CREAM.darkened(0.31))


func _side_windows(art: Brush, wall_x: float, y: float, trim: Color) -> void:
	for side in [-1,1]:
		art.transform = Transform3D(Basis(Vector3.UP,side*PI*0.5),Vector3(side*wall_x,0,0))
		for x in [-1.13,1.12]:
			_window(art,x,y,0.025,0.84,trim)
	art.transform = Transform3D.IDENTITY
