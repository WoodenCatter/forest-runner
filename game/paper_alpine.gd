extends RefCounted

const Brush = preload("res://game/paper_brush.gd")
const Route = preload("res://game/paper_route.gd")
const Cliffs = preload("res://game/paper_cliffs.gd")
const STEP := Route.TILE_LENGTH
const HALF := Route.ROAD_HALF
const FOREST_GROUND := Color("#657a62")
const SNOW := Color("#d5dfe4")
const ICE := Color("#5d91a8")
const ROCK := Color("#667386")

var material: Material
var meshes: Dictionary = {}


func _init(paper: Material) -> void:
	material = paper


func section(world: Node3D, tile: Node3D, ground: Brush, key: int, rng: RandomNumberGenerator,
		habitat: Route.Habitat, branch: int = Route.Branch.SNOW) -> void:
	var forest := habitat == Route.Habitat.FOREST
	var full_snow := habitat == Route.Habitat.SNOWFIELD
	var crest := full_snow and key >= Cliffs.FIRST_TILE
	var tree_line := forest and key >= Route.SNOW_PASS_TILE - 2
	var near_at := key * STEP
	var track := _terrain_ink(near_at + STEP * 0.5, true)
	if crest:
		var outline := Cliffs.outline(key)
		ground.flat(outline,-0.028,SNOW)
		_snow_cliff(ground,key,outline)
	for band in 2:
		var start := band * STEP * 0.5
		var finish := start + STEP * 0.5
		var near_path := _terrain_ink(near_at + start, true)
		var far_path := _terrain_ink(near_at + finish, true)
		if not crest:
			ground.gradient_strip(-57,57,-start,-finish,-0.028,
				_terrain_ink(near_at + start, false), _terrain_ink(near_at + finish, false))
		ground.gradient_strip(-HALF - 0.24, HALF + 0.24, -start, -finish, -0.009,
			near_path.darkened(0.20), far_path.darkened(0.20))
		ground.gradient_strip(-HALF, HALF, -start, -finish, 0.0, near_path, far_path)
	_print_trail(ground, track, full_snow, rng)
	for side: float in [-1.0, 1.0]:
		var bank := Cliffs.bank(key,side) if crest else PackedVector2Array()
		for patch in (19 if crest else 10):
			var x := rng.randf_range(6.4, 30.0)
			var width := rng.randf_range(1.3, 2.3 if crest else 5.8)
			var depth := rng.randf_range(1.2, 4.6)
			var z := rng.randf_range(-STEP + depth, -depth)
			var far_x := Cliffs.clear_width(bank,z,depth)-width-0.42 if crest else 57.0
			var near_x := HALF + 0.45 + width
			if far_x <= near_x: continue
			var center := Vector2(side * clampf(x,near_x,far_x),z)
			var base := _terrain_ink(near_at - center.y, false)
			var dusted := (not forest or (tree_line and patch < (key - Route.SNOW_PASS_TILE + 3) * 2)) and patch % 3 != 0
			var ink := base.lerp(SNOW if dusted else base.darkened(0.38), rng.randf_range(0.19, 0.42) if tree_line else rng.randf_range(0.27, 0.62))
			ground.flat(Brush.oval(center, Vector2(width, depth), 8), -0.023 + 0.001 * patch, ink)
		if forest:
			var fork_side := -1.0 if branch == Route.Branch.VOLCANO else 1.0
			if side == fork_side and key in [Route.FORK_TILE,Route.FORK_TILE+1]:
				var other := Route.Branch.SNOW if branch == Route.Branch.VOLCANO else Route.Branch.VOLCANO
				for i in 5:
					var z := -3.7-i*6.0
					var at := key*STEP-z
					var parallel := absf(Route.course_xy(at,other).x-Route.course_xy(at,branch).x)
					_place(world,tile,"forest_fir",Vector3(side*maxf(20.0,parallel+8.3+i%2*2.7),0,z),1.40+i*0.14,side*0.24)
			else:
				_woodland(world, tile, key, rng, side)
		elif full_snow:
			_snowfield(world, tile, key, rng, side)
		else:
			_pass(world, tile, key, rng, side)


func _snow_cliff(ground: Brush, key: int, rim: PackedVector2Array) -> void:
	var last_tile := key == Route.SNOW_LIP_TILE-1
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i+1)%rim.size()]
		if (a.y == 0.0 and b.y == 0.0) or (not last_tile and a.y == -STEP and b.y == -STEP): continue
		var top_a := Vector3(a.x,-0.028,a.y)
		var top_b := Vector3(b.x,-0.028,b.y)
		var foot_a := _snow_foot(a,key,last_tile)
		var foot_b := _snow_foot(b,key,last_tile)
		var lip_a := top_a.lerp(foot_a,0.17+0.075*sin(a.x*1.33+a.y))
		var lip_b := top_b.lerp(foot_b,0.17+0.075*sin(b.x*1.33+b.y))
		var mid_a := lip_a.lerp(foot_a,0.47)
		var mid_b := lip_b.lerp(foot_b,0.48)
		var ink := ROCK.lerp(Color("#859cae"),0.24+0.21*sin(i*1.71))
		ground.facet(top_a,top_b,lip_b,Color("#c5d6dc"))
		ground.facet(top_a,lip_b,lip_a,SNOW.darkened(0.12))
		ground.facet(lip_a,lip_b,mid_b,ink.lightened(0.10))
		ground.facet(lip_a,mid_b,mid_a,ink)
		ground.facet(mid_a,mid_b,foot_b,ink.darkened(0.13))
		ground.facet(mid_a,foot_b,foot_a,ink.darkened(0.27))


func _snow_foot(point: Vector2, key: int, last_tile: bool) -> Vector3:
	var at := key*STEP-point.y
	var setback := 2.6 * smoothstep(STEP-7.0,STEP,-point.y) if last_tile else 0.0
	var inset := clampf(point.x/8.0,-1,1)*(1.9+1.1*sin(at*0.93+point.x))
	return Vector3(point.x-inset,-9.2+sin(at*1.20+point.x*0.84)*1.8,point.y+setback)

func _terrain_ink(at: float, trail: bool) -> Color:
	var frost := smoothstep(Route.SNOW_PASS_BEGIN - 22.0, Route.SNOW_PASS_BEGIN + 72.0, at)
	var snow := smoothstep(Route.SNOWFIELD_BEGIN - 145.0, Route.SNOWFIELD_BEGIN + 11.0, at)
	if trail:
		return Color("#ad9c79").lerp(Color("#8e8b89"), frost).lerp(Color("#abc4cf"), snow)
	return FOREST_GROUND.lerp(Color("#a5adb5"), frost).lerp(SNOW, snow)


func _print_trail(ground: Brush, track: Color, full_snow: bool, rng: RandomNumberGenerator) -> void:
	for edge: float in [-HALF + 0.13, HALF - 0.13]:
		ground.rect(edge - 0.055, -STEP, edge + 0.055, 0, 0.004, track.lightened(0.42))
	for divider: float in [-1.6, 1.6]:
		for mark in 12:
			var z := -0.65 - mark * 2.82
			ground.rect(divider - 0.047, z - 0.63, divider + 0.047, z, 0.006, track.lightened(0.50))
	for index in 42:
		var x := rng.randf_range(-4.45, 4.45)
		var z := rng.randf_range(-STEP + 0.28, -0.28)
		var width := rng.randf_range(0.05, 0.28)
		ground.flat(Brush.outline([x-width,z+0.11,x+width,z+0.05,x+width*0.7,z-0.035,x-width*0.42,z-0.07]),
			0.003, track.lerp(track.darkened(0.30) if index % 2 == 0 else Color("#e0e9e6"), 0.33 if full_snow else 0.18))


func _woodland(world: Node3D, tile: Node3D, key: int, rng: RandomNumberGenerator, side: float) -> void:
	var snowy_edge := key == Route.SNOW_PASS_TILE - 1
	for group in 5:
		var z := -3.6 - group * 6.35 + rng.randf_range(-1.7, 1.7)
		var x := rng.randf_range(7.5, 11.5)
		var tree := "frost_fir" if snowy_edge and group >= 2 else "forest_fir"
		if not snowy_edge and posmod(key+group+int(side),5) in [1,3]:
			tree = "birch"
		_place(world, tile, tree, Vector3(side*x,0,z), rng.randf_range(0.88 if snowy_edge else 1.05,1.62), rng.randf_range(-0.28,0.25))
		_place(world, tile, "forest_fir", Vector3(side*(x+8),0,z-2.6), rng.randf_range(1.5,2.7), side*0.29)
		_place(world, tile, "fern", Vector3(side*(x-1.4),0,z+1.3), rng.randf_range(0.65,1.4), side*0.28)
		_place(world, tile, "frost_stone" if snowy_edge and group>1 else "forest_stone", Vector3(side*(x+2.3),0,z+2.1), rng.randf_range(0.50,1.0), -side*0.47)
		if group % 2 == 0:
			_place(world, tile, "forest_fir", Vector3(side*rng.randf_range(22.0,34.0),0,z-0.6), rng.randf_range(2.0,3.0), side*0.32)
			_place(world, tile, "fern", Vector3(side*6.0,0,z-2.9), 0.67, -side*0.24)
		if snowy_edge and group in [2,4]:
			_place(world,tile,"cliff",Vector3(side*(x+4.7),0,z-1.9), 0.70+group*0.12,-side*0.38)
	var cluster_z := -10.7 if side < 0 else -24.8
	_place(world,tile,"moss_log",Vector3(side*8.34,0,cluster_z),0.89,-side*0.43)
	_place(world,tile,"forest_fungi",Vector3(side*6.27,0,cluster_z+1.22),0.91,side*0.28)
	_place(world,tile,"forest_fungi",Vector3(side*7.20,0,cluster_z-0.67),0.65,-side*0.24)


func _pass(world: Node3D, tile: Node3D, key: int, rng: RandomNumberGenerator, side: float) -> void:
	var height := (key - Route.SNOW_PASS_TILE) / 5.0
	var shelter := key == Route.SNOW_PASS_TILE + 2 and side < 0
	for group in 4:
		var z := -4.2 - group * 8.15 + rng.randf_range(-1.5, 1.5)
		var x := lerpf(11.5, 8.5, height) + rng.randf_range(0.0, 2.4)
		var cliff_scale := rng.randf_range(1.15,1.7) + height*0.48
		var facing := side*rng.randf_range(0.12,0.49)
		if not shelter or group not in [1,2]:
			_place(world, tile, "cliff", Vector3(side*x,0,z), cliff_scale, facing)
		_place(world, tile, "cliff", Vector3(side*(x+8.3),0,z-2.1), rng.randf_range(2.15,3.05), side*0.30)
		_place(world, tile, "frost_stone", Vector3(side*6.2,0,z+2.1), rng.randf_range(0.53,0.97), -side*0.26)
		if key == Route.SNOW_PASS_TILE and group < 2:
			_place(world,tile,"forest_fir",Vector3(side*(x-2.1),0,z-3.7),1.04,-side*0.22)
			_place(world,tile,"fern",Vector3(side*6.3,0,z-1.8),0.62,side*0.17)
		if group % 2 == 0 and height < 0.81 and (not shelter or group != 2):
			_place(world, tile, "frost_fir", Vector3(side*(x-1.9),0,z-2.4), rng.randf_range(0.72,1.08), side*0.44)
	if shelter:
		_place(world,tile,"pass_shelter",Vector3(-8.73,0.0,-15.1),1.04,0.55)
		_place(world,tile,"trail_sign",Vector3(-5.95,0.0,-12.5),0.92,-0.24)
	elif (key+int(side))%3==0:
		_place(world,tile,"trail_sign",Vector3(side*6.30,0,-9.76),0.78,-side*0.46)
	_place(world,tile,"cairn",Vector3(side*6.98,0,-20.7-side*3.3),0.93+0.16*side,-side*0.38)
	if key == Route.SNOWFIELD_TILE - 1:
		_place(world, tile, "cliff", Vector3(side*9.55,0,-29.5), 2.69 if side < 0 else 2.46, side*0.25)


func _snowfield(world: Node3D, tile: Node3D, key: int, rng: RandomNumberGenerator, side: float) -> void:
	if key >= Cliffs.FIRST_TILE:
		var bank := Cliffs.bank(key,side)
		for i in 5:
			var z := -4.2-i*5.90+rng.randf_range(-0.90,0.90)
			var edge := Cliffs.clear_width(bank,z,2.0)
			var x := clampf(edge * (0.51 if i%2 else 0.72),6.4,edge-1.35)
			var kind := ["drift","frost_stone","ice_sail","frost_stone","cairn"][i] as String
			_place(world,tile,kind,Vector3(side*x,0,z),1.13 if i==0 else 0.95,side*0.24)
		return
	var lake_side := -1.0 if key%2 == 0 else 1.0
	for group in 3:
		var z := -4.1 - group * 11.85 + rng.randf_range(-2.2, 2.2)
		var x := rng.randf_range(9.0, 15.0)
		var drift_size := rng.randf_range(1.35,2.70)
		if side != lake_side or group != 1:
			_place(world, tile, "drift", Vector3(side*x,0,z), drift_size, side*0.25)
		_place(world, tile, "ice", Vector3(side*(x+5.6),0,z-2.9), rng.randf_range(0.65,1.35), side*0.43)
		_place(world, tile, "frost_stone", Vector3(side*6.1,0,z+1.9), rng.randf_range(0.40,0.77), -side*0.35)
	if side == lake_side:
		_place(world,tile,"frozen_pool",Vector3(side*12.9,0,-14.0),1.48,-side*0.23)
		_place(world,tile,"ice_sail",Vector3(side*16.3,0,-19.8),1.29,side*0.46)
		_place(world,tile,"ice_sail",Vector3(side*15.7,0,-11.5),0.70,-side*0.81)
	else:
		_place(world,tile,"cairn",Vector3(side*6.76,0,-10.1),0.73,-side*0.48)
		_place(world,tile,"ice_sail",Vector3(side*12.3,0,-25.2),1.60,-side*0.52)
	var skyline_z := -9.7 if posmod(key,2) == 0 else -26.8
	var ridge_x := rng.randf_range(19.5, 24.0)
	_place(world, tile, "peak", Vector3(side*ridge_x,0,skyline_z), rng.randf_range(3.1,4.0), side*0.18)
	_place(world, tile, "peak", Vector3(side*(ridge_x+17.0),0,skyline_z-5.2), rng.randf_range(4.7,5.45), -side*0.23)
	_place(world, tile, "peak", Vector3(side*(ridge_x+9.4),0,-STEP-skyline_z+2.2), rng.randf_range(3.5,4.25), -side*0.08)


func _place(world: Node3D, tile: Node3D, kind: String, point: Vector3, scale_value: float, yaw: float) -> void:
	var mesh := mesh_for(kind)
	var footprint := Transform3D(Basis(Vector3.UP,yaw).scaled_local(Vector3.ONE*scale_value),Vector3.ZERO) * mesh.get_aabb()
	var verge := HALF + 0.56
	if point.x < 0.0:
		point.x = minf(point.x,-verge-footprint.end.x)
	else:
		point.x = maxf(point.x,verge-footprint.position.x)
	world.place_prop(tile, mesh, point, scale_value, yaw, 0.0, absf(point.x) < 17.0)


func mesh_for(kind: String) -> ArrayMesh:
	if meshes.has(kind):
		return meshes[kind]
	var art := Brush.new()
	match kind:
		"forest_fir", "frost_fir": _fir(art, kind == "frost_fir")
		"fern": _fern(art)
		"cliff", "peak": _ridge(art, kind == "peak")
		"forest_stone": _stone(art, false)
		"frost_stone": _stone(art, true)
		"ice", "ice_ridge": _ice(art, kind == "ice_ridge")
		"drift": _drift(art)
		"root": _root(art)
		"pass_barrier": _barrier(art)
		"fire": _fire(art)
		"birch": _birch(art)
		"moss_log": _moss_log(art)
		"forest_fungi": _forest_fungi(art)
		"pass_shelter": _pass_shelter(art)
		"trail_sign": _trail_sign(art)
		"cairn": _cairn(art)
		"ice_sail": _ice_sail(art)
		"frozen_pool": _frozen_pool(art)
	var mesh := art.mesh(material)
	meshes[kind] = mesh
	return mesh

func _birch(art: Brush) -> void:
	var bark := Color("#c9c3a1")
	var leaves := Color("#839575")
	for angle: float in [0, PI*0.5]:
		art.transform = Transform3D(Basis(Vector3.UP,angle),Vector3.ZERO)
		art.card(Brush.outline([-0.22,0,-0.15,1.42,-0.23,3.27,-0.05,4.73,0.08,4.79,0.04,3.28,0.14,1.58,0.22,0]),
			0.099,0.173,bark,Color("#79725d"))
		art.laminate(Brush.outline([-0.11,1.67,-0.67,2.70,-0.62,2.82,-0.39,2.52,0.10,2.01,0.10,1.80]),0.111,0.087,bark.darkened(0.14))
		for mark in 6:
			var y := 0.38+mark*0.46
			var side := -1.0 if mark%2==0 else 1.0
			art.line(Vector2(side*0.15,y),Vector2(-side*0.05,y+0.055),0.065,0.104,Color("#6e7160"))
		for crown in 4:
			var y := 2.53+crown*0.51
			var x := sin(crown*2.14)*0.47
			var w := 1.08-crown*0.10
			var ink := leaves.lerp(Color("#b2ac70"),0.20+crown*0.14)
			art.laminate(Brush.oval(Vector2(x,y),Vector2(w,0.77),9),0.164+crown*0.016,0.075,ink)
			for i in 5:
				var leaf := Vector2(x+cos(i*1.4)*w*0.62,y+sin(i*1.7)*0.40)
				art.laminate(Brush.oval(leaf,Vector2(0.21,0.128),6),0.182+crown*0.016,0.045,ink.lightened(0.18))
	art.transform = Transform3D.IDENTITY

func _moss_log(art: Brush) -> void:
	var wood := Color("#766551")
	art.box(Vector3(0,0.25,0),Vector3(2.66,0.47,0.83),wood)
	art.laminate(Brush.outline([-1.29,0.29,-1.13,0.52,-0.61,0.56,-0.37,0.47,0.43,0.52,0.75,0.60,1.30,0.42,1.21,0.30]),
		0.45,0.11,Color("#748b5c"))
	for bark in 4:
		var x := -1.01+bark*0.68
		art.line(Vector2(x,0.12),Vector2(x+0.48,0.26),0.057,0.423,wood.lightened(0.24))
	art.transform = Transform3D(Basis(Vector3.UP,PI*0.5),Vector3(1.35,0.25,0))
	for ring in 3:
		art.laminate(Brush.oval(Vector2.ZERO,Vector2(0.38-ring*0.095,0.22-ring*0.049),9),0.047+ring*0.008,0.055,
			Color("#b9996a").darkened(0.13*float(ring%2)))
	art.transform = Transform3D.IDENTITY

func _forest_fungi(art: Brush) -> void:
	for i in 4:
		var x := -0.52+i*0.34
		var h := 0.42+sin(i*1.59)*0.16
		var z := 0.11*cos(i*2.1)
		var cap := Color("#a36b5b").lerp(Color("#d6a368"),float(i%3)*0.25)
		art.box(Vector3(x,h*0.49,z),Vector3(0.09,h,0.10),Color("#d4bf97"))
		art.laminate(Brush.outline([x-0.24,h*0.73,x-0.20,h*1.06,x-0.09,h*1.25,x+0.11,h*1.28,x+0.24,h*1.02,x+0.27,h*0.74]),
			0.17+z,0.11,cap)
		art.laminate(Brush.oval(Vector2(x-0.04,h*1.08),Vector2(0.083,0.042),7),0.19+z,0.044,cap.lightened(0.43))

func _pass_shelter(art: Brush) -> void:
	var timber := Color("#786559")
	var stone := Color("#77808a")
	art.box(Vector3(0,0.16,0),Vector3(3.18,0.32,2.67),stone)
	art.box(Vector3(0,1.21,0),Vector3(2.78,1.93,2.23),timber)
	art.box(Vector3(-0.51,0.91,1.126),Vector3(0.67,1.29,0.07),timber.darkened(0.29))
	art.box(Vector3(0.53,1.31,1.144),Vector3(0.75,0.67,0.12),stone.lightened(0.18))
	art.box(Vector3(0.53,1.31,1.215),Vector3(0.56,0.49,0.029),Color("#ddb27a"))
	art.box(Vector3(0.53,1.31,1.241),Vector3(0.052,0.55,0.036),timber)
	for y: float in [0.53,0.84,1.15,1.48,1.81]:
		art.box(Vector3(0,y,0.03),Vector3(2.82,0.035,2.25),timber.darkened(0.19))
	art.card(Brush.outline([-1.42,2.14,0,3.13,1.42,2.14]),1.12,2.24,timber,stone)
	for side: float in [-1,1]:
		var angle := -side*0.60
		art.transform = Transform3D(Basis(Vector3.BACK,angle),Vector3(side*0.78,2.65,0))
		art.box(Vector3(0,0,0),Vector3(1.99,0.20,2.69),Color("#6c7580"))
		art.box(Vector3(0,0.14,0),Vector3(1.93,0.12,2.65),SNOW)
	art.transform = Transform3D.IDENTITY
	art.box(Vector3(0,3.18,0),Vector3(0.22,0.13,2.69),SNOW)
	art.box(Vector3(-1.05,2.90,-0.44),Vector3(0.31,0.79,0.31),stone.darkened(0.13))
	art.box(Vector3(-1.05,3.30,-0.44),Vector3(0.42,0.09,0.42),SNOW)

func _trail_sign(art: Brush) -> void:
	var wood := Color("#857065")
	art.box(Vector3(0,0.83,0),Vector3(0.16,1.66,0.18),wood.darkened(0.14))
	for i in 2:
		var y := 1.03+i*0.37
		var side := 1.0 if i==0 else -1.0
		art.laminate(Brush.outline([-side*0.35,y-0.15,side*0.56,y-0.15,side*0.83,y,side*0.54,y+0.16,-side*0.35,y+0.16]),
			0.15,0.10,wood)
		art.line(Vector2(-side*0.16,y),Vector2(side*0.38,y),0.075,0.159,Color("#dfb777"))
	art.box(Vector3(0,1.67,0),Vector3(0.26,0.083,0.26),SNOW)

func _cairn(art: Brush) -> void:
	for angle: float in [0,1.57]:
		art.transform = Transform3D(Basis(Vector3.UP,angle),Vector3.ZERO)
		for i in 4:
			var h := 0.24-i*0.03
			var y := i*0.195
			var w := 0.53-i*0.09
			var offset := sin(i*1.17)*0.070
			art.laminate(Brush.outline([offset-w,y,offset-w*0.81,y+h*0.71,offset-w*0.18,y+h,offset+w*0.69,y+h*0.91,offset+w,y+h*0.44,offset+w*0.72,y]),
				0.09,0.18,ROCK.lightened(0.16+i*0.08))
	art.transform = Transform3D.IDENTITY

func _ice_sail(art: Brush) -> void:
	for index in 3:
		var x := -0.85+index*0.91
		var h := 1.35+sin(index*1.75)*1.16
		var z := -0.34+0.23*index
		var outline := Brush.outline([x-0.53,0,x-0.36,h*0.58,x-0.07,h,x+0.26,h*0.84,x+0.64,h*0.25,x+0.51,0])
		art.card(outline,z+0.08,0.34,ICE.lerp(SNOW,0.23),ROCK)
		art.laminate(Brush.outline([x-0.43,0.10,x-0.31,h*0.55,x-0.07,h*0.95,x+0.09,h*0.57,x+0.27,h*0.14]),
			z+0.117,0.065,Color("#adcbd6"))
		art.line(Vector2(x-0.11,h*0.69),Vector2(x+0.21,h*0.28),0.056,z+0.125,SNOW)
		art.box(Vector3(x,0.14,z-0.10),Vector3(0.41,0.28,0.94),ICE.darkened(0.15))

func _frozen_pool(art: Brush) -> void:
	var center := Vector2.ZERO
	art.flat(Brush.oval(center,Vector2(3.65,2.61),13),0.009,Color("#91b3c4"))
	art.flat(Brush.oval(center,Vector2(3.32,2.32),13),0.018,Color("#a7c2d1"))
	art.flat(Brush.oval(Vector2(-0.40,-0.22),Vector2(2.43,1.53),13),0.023,Color("#b2cedb"))
	for i in 7:
		var x := -2.47+i*0.78
		var z := sin(i*1.64)*1.13
		art.flat(Brush.outline([x-0.51,z+0.28,x-0.15,z+0.055,x+0.27,z-0.11,x+0.73,z-0.69,
			x+0.32,z-0.02,x-0.13,z+0.14]),0.026,SNOW.lightened(0.12))


func _fir(art: Brush, frost: bool) -> void:
	var needles := Color("#3b6254") if frost else Color("#255e48")
	for angle in [0.0, PI*0.5]:
		art.transform = Transform3D(Basis(Vector3.UP,angle),Vector3.ZERO)
		art.box(Vector3(0,0.72,0),Vector3(0.25,1.44,0.16),Color("#6f5142"))
		var rim := Brush.outline([-0.95,0.65,-0.70,1.18,-1.03,1.15,-0.54,2.12,-0.71,2.06,
			-0.32,2.95,-0.47,2.81,0,4.07,0.44,2.86,0.27,2.95,0.68,2.06,0.49,2.14,1.00,1.11,0.65,1.21,0.91,0.73,0.10,0.55])
		art.card(rim, 0.051, 0.102, needles, needles.darkened(0.46), 2.94, 4.07)
		for level in 3:
			var y := 0.85 + level*0.78
			var width := 0.80 - level*0.17
			var ink := SNOW.lerp(Color("#8faeb1"), level*0.15) if frost else needles.lightened(0.24 + level*0.10)
			art.laminate(Brush.outline([-width,y,-width*0.73,y+0.29,0.04,y+0.81,width*0.77,y+0.16,0.28,y+0.06,-0.06,y+0.12]),0.095,0.037,ink)
	art.transform = Transform3D.IDENTITY


func _fern(art: Brush) -> void:
	for angle in [-0.6, 0.6]:
		art.transform = Transform3D(Basis(Vector3.UP, angle), Vector3.ZERO)
		for side: float in [-1.0, 1.0]:
			var ink := Color("#8c9f67") if side > 0 else Color("#a8ae6f")
			art.laminate(Brush.outline([0,0.02,side*0.24,0.43,side*0.47,0.68,side*0.78,0.76,
				side*0.65,0.59,side*0.89,0.59,side*0.62,0.44,side*0.76,0.32,side*0.39,0.37,side*0.48,0.22,side*0.23,0.21]),
				0.058,0.052,ink)
	art.transform = Transform3D.IDENTITY


func _ridge(art: Brush, peak: bool) -> void:
	var height := 5.0 if peak else 3.96
	var width := 3.05 if peak else 1.76
	var body := Color("#829dad") if peak else Color("#68798a")
	var cap := Color("#eef0ee") if peak else Color("#c9d5db")
	var tip := Vector3(-0.18 * width, height, -0.16 * width)
	var foot: Array[Vector3] = []
	var shoulder: Array[Vector3] = []
	for side in 7:
		var angle := TAU * side / 7.0 + 0.22
		var radial := Vector3(cos(angle), 0, sin(angle) * (0.61 if peak else 0.77)) * width
		foot.append(radial * (0.90 + 0.13 * sin(side * 2.16)))
		var ledge := radial * (0.52 + 0.13 * cos(side * 2.46)) + tip * 0.15
		ledge.y = height * (0.46 + 0.14 * cos(side * 1.55))
		shoulder.append(ledge)
	for side in 7:
		var next := (side + 1) % 7
		var a := shoulder[side]
		var b := shoulder[next]
		var snow_a := a.lerp(tip, (0.21 if peak else 0.43) + 0.15 * sin(side * 2.55))
		var snow_b := b.lerp(tip, (0.21 if peak else 0.43) + 0.15 * sin(next * 2.55))
		var notch := (snow_a + snow_b).lerp(a + b, 0.14) * 0.5
		var ink := body.lerp(Color("#4b5e76"), float(side % 3) * 0.18)
		art.facet(foot[side], foot[next], b, ink)
		art.facet(foot[side], b, a, ink.lightened(0.13))
		art.facet(a, b, notch, ink)
		art.facet(a, notch, snow_a, ink.lightened(0.13))
		art.facet(b, snow_b, notch, ink)
		art.facet(snow_a, notch, tip, cap)
		art.facet(notch, snow_b, tip, cap.lerp(ICE, float(side % 3) * 0.11))


func _stone(art: Brush, frosted: bool) -> void:
	var body := ROCK if frosted else Color("#708273")
	for angle: float in [0.0, PI*0.5]:
		art.transform = Transform3D(Basis(Vector3.UP,angle),Vector3.ZERO)
		art.laminate(Brush.outline([-0.86,0,-0.75,0.52,-0.31,0.83,0.30,0.93,0.74,0.57,0.85,0.07]),0.084,0.15,body)
		art.laminate(Brush.outline([-0.71,0.53,-0.31,0.83,0.30,0.93,0.64,0.64,0.15,0.54,-0.03,0.66,-0.42,0.48]),
			0.118,0.041,SNOW if frosted else body.lightened(0.30))
	art.transform = Transform3D.IDENTITY


func _ice(art: Brush, ridge: bool) -> void:
	for angle: float in [0.0, PI*0.5]:
		art.transform = Transform3D(Basis(Vector3.UP,angle),Vector3.ZERO)
		var edge := Brush.outline([-1.12,0,-0.86,0.66,-0.56,0.89,-0.24,0.73,0.04,1.48,0.36,1.59,0.64,0.96,0.86,1.01,1.16,0.64,1.23,0])
		if ridge:
			edge = Brush.outline([-1.30,0,-1.24,0.52,-0.86,0.79,-0.53,0.66,-0.21,1.04,0.16,0.85,0.43,0.94,0.92,0.75,1.20,0.79,1.29,0])
		art.card(edge,0.065,0.147,ICE,Color("#40667f"))
		art.laminate(Brush.outline([-0.88,0.13,-0.59,0.64,-0.24,0.50,0.19,0.78,0.64,0.56,1.0,0.65,1.04,0.32,0.63,0.15,0.16,0.28,-0.27,0.05]),
			0.102,0.049,Color("#a1c5ce"))
		art.line(Vector2(-0.58,0.47),Vector2(-0.18,0.28),0.065,0.107,Color("#e4eced"))
	art.transform = Transform3D.IDENTITY


func _drift(art: Brush) -> void:
	for level in 3:
		var inset := level * 0.34
		var y := level * 0.085
		var lip := Brush.outline([-2.3+inset,y,-1.37+inset,y+0.31,-0.18,y+0.51,0.63,y+0.46,1.74-inset,y+0.30,2.2-inset,y,-0.45,y])
		art.laminate(lip, 0.17 + level*0.26, 0.28, SNOW.lerp(Color("#a2bfcb"), level*0.17))


func _root(art: Brush) -> void:
	art.box(Vector3(0,0.13,0),Vector3(2.26,0.27,0.74),Color("#614a38"))
	art.laminate(Brush.outline([-1.2,0.06,-0.89,0.38,-0.60,0.34,-0.40,0.72,-0.18,0.79,0.02,0.42,0.35,0.51,0.63,0.26,1.16,0.16,1.24,0.05]),
		0.42,0.13,Color("#81634a"))
	art.line(Vector2(-0.80,0.23),Vector2(-0.29,0.44),0.09,0.427,Color("#b49365"))


func _barrier(art: Brush) -> void:
	var timber := Color("#76584c")
	art.box(Vector3(0,0.75,0),Vector3(4.60,0.31,0.30),timber)
	for x: float in [-2.03, 2.03]:
		art.box(Vector3(x,0.44,-0.12),Vector3(0.23,0.89,0.26),timber.darkened(0.25))
	for x: float in [-1.75,-0.85,0.05,0.95,1.85]:
		art.laminate(Brush.outline([x-0.22,0.61,x-0.02,0.61,x+0.22,0.89,x+0.01,0.89]),0.173,0.032,Color("#eed0a3"))


func _fire(art: Brush) -> void:
	var logs := Color("#674533")
	for angle: float in [-0.67, 0.67]:
		art.transform = Transform3D(Basis(Vector3.UP,angle),Vector3.ZERO)
		art.box(Vector3(0,0.19,0),Vector3(1.43,0.28,0.32),logs)
		art.laminate(Brush.outline([-0.70,0.27,0.65,0.26,0.43,0.36,-0.43,0.36]),0.18,0.06,Color("#aa7751"))
	for angle: float in [0.0, PI*0.5]:
		art.transform = Transform3D(Basis(Vector3.UP,angle),Vector3.ZERO)
		art.card(Brush.outline([-0.50,0.30,-0.63,0.61,-0.36,1.23,-0.27,0.90,-0.04,1.33,
			-0.07,1.72,0.29,1.33,0.48,0.97,0.58,1.17,0.69,0.70,0.52,0.35,0.23,0.25,-0.26,0.26]),
			0.067,0.126,Color("#d76235"),Color("#98412a"))
		art.laminate(Brush.outline([-0.38,0.40,-0.42,0.62,-0.20,1.02,-0.17,0.77,0.10,1.34,0.27,1.03,
			0.40,0.79,0.46,0.87,0.48,0.54,0.20,0.35,-0.12,0.34]),0.12,0.065,Color("#f3ad45"))
		art.laminate(Brush.outline([-0.20,0.41,-0.17,0.67,0.10,1.00,0.16,0.76,0.32,0.51,0.17,0.40]),0.157,0.041,Color("#ffe6a2"))
	art.transform = Transform3D.IDENTITY
