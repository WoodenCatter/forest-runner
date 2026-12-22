extends RefCounted

const Brush = preload("res://game/paper_brush.gd")
const Route = preload("res://game/paper_route.gd")
const Cliffs = preload("res://game/paper_cliffs.gd")
const STEP := Route.TILE_LENGTH
const HALF := Route.ROAD_HALF
const ASH := Color("#665353")
const BASALT := Color("#473b46")
const SAND := Color("#a67860")
const RUST := Color("#a65d4b")
const EMBER := Color("#e18b4f")
const GOLD := Color("#f3c57d")
const WATER := Color("#76bac7")
const MAGMA_LEVEL := Route.LAVA_BASIN_HEIGHT - 2.7

var paper: Material
var meshes: Dictionary = {}


func _init(material: Material) -> void:
	paper = material


func section(world: Node3D, tile: Node3D, ground: Brush, key: int, rng: RandomNumberGenerator, area: Route.Section) -> void:
	match area:
		Route.Section.ASH_PASS: _ash_pass(world,tile,ground,key,rng)
		Route.Section.LAVA_PLATEAU: _plateau(world,tile,ground,key,rng)
		Route.Section.MAGMA_LAKE: _lake(world,tile,ground,key,rng)
		Route.Section.REBIRTH: _rebirth(world,tile,ground,key,rng)


func _road(art: Brush, ink: Color, tracks: bool, rng: RandomNumberGenerator, far: float = -STEP) -> void:
	art.rect(-HALF-0.18,far,HALF+0.18,0,-0.009,ink.darkened(0.21))
	art.rect(-HALF,far,HALF,0,0,ink)
	for side: float in [-1,1]:
		art.rect(side*4.62-0.047,far,side*4.62+0.047,0,0.006,GOLD.lerp(ink,0.36))
		for i in 13:
			var z := -0.7-i*2.60
			if z <= far: break
			art.rect(side*1.6-0.041,maxf(far,z-0.57),side*1.6+0.041,z,0.007,GOLD.lerp(ink,0.48))
	for index in range(46 if tracks else 24):
		var x := rng.randf_range(-4.4,4.4)
		var z := rng.randf_range(far+0.27,-0.28)
		var width := rng.randf_range(0.05,0.25)
		art.flat(Brush.outline([x-width,z+0.13,x+width,z+0.06,x+width*0.60,z-0.09,x-width*0.40,z-0.07]),
			0.002,ink.lerp(GOLD if index%4==0 else BASALT,0.28))

func _ash_pass(world: Node3D, tile: Node3D, art: Brush, key: int, rng: RandomNumberGenerator) -> void:
	var entrance := key == Route.SNOW_PASS_TILE
	art.gradient_strip(-57,57,0,-STEP,-0.028,Color("#657a62") if entrance else ASH,ASH)
	_road(art,Color("#a49175") if entrance else Color("#9e775f"),true,rng)
	for side: float in [-1,1]:
		_scatter(art,side,-STEP,ASH,rng)
		for group in 4:
			var z := -3.9-group*8.32+rng.randf_range(-1.6,1.5)
			var x := rng.randf_range(9.4,13.0)
			_put(world,tile,"ridge",Vector3(side*x,0,z),rng.randf_range(1.6,2.55),side*0.39,true)
			_put(world,tile,"ridge",Vector3(side*(x+12.2),0,z-2.5),rng.randf_range(3.1,4.8),-side*0.46)
			_put(world,tile,"slag",Vector3(side*(6.3+group%2*1.4),0,z-1.8),0.77+0.18*(group%2),side*0.63)
			if group%2 == 0:
				_put(world,tile,"ash_tree",Vector3(side*(x-2.7),0,z+1.6),1.15+0.30*group,-side*0.48,true)
			_put(world,tile,"ember_grass",Vector3(side*6.58,0,z+1.7),0.84+0.14*(group%3),side*0.31)
		if posmod(key+int(side),3) == 1:
			_put(world,tile,"vent",Vector3(side*15.9,0,-12.4),1.71,side*0.20)


func _plateau(world: Node3D, tile: Node3D, art: Brush, key: int, rng: RandomNumberGenerator) -> void:
	var coast := key >= Cliffs.FIRST_TILE
	var land_ink := ASH.lerp(RUST,0.24)
	if coast:
		_lava_sea(art,key,rng)
		var outline := Cliffs.outline(key,true)
		_rock_shore(art,outline,key,false,key==Route.SNOW_LIP_TILE-1)
		art.flat(outline,-0.028,land_ink)
	else:
		art.rect(-57,-STEP,57,0,-0.028,land_ink)
	_road(art,Color("#76636a"),true,rng)
	for side: float in [-1,1]:
		var bank := Cliffs.bank(key,-side) if coast else PackedVector2Array()
		if not coast: _scatter(art,side,-STEP,RUST.darkened(0.29),rng)
		for j in 3:
			var z := -6.0-j*10.8+side*2.1
			_put(world,tile,"slag",Vector3(side*6.5,0,z+1.5),0.84,side*0.31)
			_put(world,tile,"ember_grass",Vector3(side*7.2,0,z-1.5),0.88,-side*0.38)
		_shore_pools(art,side,rng,bank,0.0,-INF)
		if coast:
			_put(world,tile,"vent",Vector3(side*(Cliffs.clear_width(bank,-17.3,2.0)-2.0),0,-17.3),1.1,-side*0.33)
			_put(world,tile,"columns",Vector3(side*(Cliffs.clear_width(bank,-9.2,1.5)-3.1),0,-9.2),1.15,side*0.43,true)
			continue
		_put(world,tile,"columns",Vector3(side*15.1,0,-8.6),1.75,side*0.43,true)
		_put(world,tile,"vent",Vector3(side*17.2,0,-25.1),2.10,-side*0.58,true)
		_put(world,tile,"ridge",Vector3(side*36.2,0,-17.2),5.5,side*0.5)
		_put(world,tile,"ridge",Vector3(side*30.1,0,-29.5),3.28,-side*0.42)


func _lake(world: Node3D, tile: Node3D, art: Brush, key: int, rng: RandomNumberGenerator) -> void:
	_lava_sea(art,key,rng)
	if Route.gap_tile(key):
		for side: float in [-1,1]:
			var z := -12.0-side*4.0
			_put(world,tile,"columns",Vector3(side*16.2,_lava_height(key,z)-0.24,z),1.7,side*0.44)
			z = -22.0+side*4.1
			_put(world,tile,"vent",Vector3(side*25.0,_lava_height(key,z)-0.18,z),1.8,-side*0.40)
		return
	var landing := posmod(key-Route.RUINS_TILE,Route.ISLAND_TILES)==0
	var outline := Brush.outline([-6.0,0,5.4,0,8.1,-1.4,10.9,-4.5,13.3,-9.3,14.1,-18,13.1,-STEP,
		-13.1,-STEP,-12.2,-24,-14.1,-14,-12.7,-6.0,-8.3,-2.1]) if landing else Brush.outline([
		-13.1,0,13.1,0,13.0,-9.8,14.1,-18,11.4,-27.1,8.7,-30.0,6.2,-STEP,
		-5.7,-STEP,-8.7,-31.9,-10.1,-29.1,-12.2,-24,-14.1,-14,-12.7,-6])
	art.flat(outline,-0.027,Color("#5a4b53"))
	_rock_shore(art,outline,key,landing,not landing)
	_road(art,Color("#817177"),false,rng)
	for side: float in [-1,1]:
		for j in 3:
			var z := -5.7-j*10.3+side*1.7
			_put(world,tile,"slag",Vector3(side*(6.9+j%2*1.2),0,z),0.96,side*0.60)
			_put(world,tile,"ember_grass",Vector3(side*7.8,0,z+2.35),0.91,-side*0.60)
		_put(world,tile,"columns",Vector3(side*10.3,0,-16.6),1.01,-side*0.27,true)
		_put(world,tile,"vent",Vector3(side*21.0,_lava_height(key,-19.5)-0.17,-19.5),1.63,side*0.26)
		var lip := -3.3 if landing else -30.7
		_put(world,tile,"beacon",Vector3(side*5.71,0,lip),0.95,side*0.31,true)


func _rebirth(world: Node3D, tile: Node3D, art: Brush, key: int, rng: RandomNumberGenerator) -> void:
	var opening := key == Route.STARS_TILE
	if opening:
		var outline := Brush.outline([-13.2,0,13.2,0,27,-7.6,57,-16,57,-STEP,-57,-STEP,-57,-16,-27,-7.6])
		_lava_sea(art,key,rng)
		art.flat(outline,-0.028,Color("#715356"))
		_rock_shore(art,outline,key,true,false)
	else:
		art.rect(-57,-STEP,57,0,-0.028,Color("#715356"))
	if key <= Route.GATE_TILE:
		_road(art,Color("#b29373"),false,rng,-14.8 if key==Route.GATE_TILE else -STEP)
	var statues := key in [Route.STARS_TILE+1,Route.STARS_TILE+3,Route.STARS_TILE+5,Route.GATE_TILE]
	var statue_plot := 0 if key == Route.GATE_TILE else 1
	for side: float in [-1,1]:
		var statue_at := -6.2 if key == Route.GATE_TILE else -13.5-side*0.9
		_shore_pools(art,side,rng,PackedVector2Array(),7.0 if opening else 0.0,statue_at if statues else -INF)
		for j in 4:
			var z := -4.9-j*8.2+rng.randf_range(-1.1,0.9)
			var x := side*(7.1+j%2*1.2)
			if statues and j == statue_plot:
				continue
			_put(world,tile,"ember_grass",Vector3(x,0,z+1.5),1.25,side*0.54)
		_put(world,tile,"ember_fan",Vector3(side*13.8,0,-18.8+side*2.1),2.02,-side*0.38)
		_put(world,tile,"ridge",Vector3(side*26.0,0,-15.6-side*4.1),3.5,side*0.62)
		var beacon_at := -5.9 if key == Route.GATE_TILE else -11.8-side*3.8
		_put(world,tile,"beacon",Vector3(side*5.75,0,beacon_at),1.37,side*0.27)
		if statues:
			var yaw := 0.74 if side < 0.0 else PI-0.74
			_put(world,tile,"runner_statue",Vector3(side*8.0,0,statue_at),1.58,yaw,true)
	if key == Route.GATE_TILE:
		_rebirth_fire(world,tile,art,rng)


func _rock_shore(art: Brush, outline: PackedVector2Array, key: int, near_exposed: bool, far_exposed: bool) -> void:
	var rim := PackedVector2Array()
	# Subdivide the outline into big planar cuts. Widen toward the liquid so the rock emerges from it.
	for index in outline.size():
		var a := outline[index]
		var b := outline[(index+1)%outline.size()]
		var cuts := maxi(1,ceili(a.distance_to(b)/4.2))
		for slice in cuts:
			rim.append(a.lerp(b,float(slice)/cuts))
	for index in rim.size():
		var a := rim[index]
		var b := rim[(index+1)%rim.size()]
		if (not near_exposed and a.y == 0.0 and b.y == 0.0) or (not far_exposed and a.y == -STEP and b.y == -STEP):
			continue
		var top_a := Vector3(a.x,-0.027,a.y)
		var top_b := Vector3(b.x,-0.027,b.y)
		var base_a := _submerged_foot(key,a,near_exposed,far_exposed)
		var base_b := _submerged_foot(key,b,near_exposed,far_exposed)
		var mid_a := top_a.lerp(base_a,0.45+sin(a.x*1.6+a.y)*0.12)
		var mid_b := top_b.lerp(base_b,0.45+sin(b.x*1.6+b.y)*0.12)
		var ink := BASALT.lerp(ASH,0.27+0.16*sin(float(index)*1.7))
		art.facet(top_a,top_b,mid_b,ink.lightened(0.075))
		art.facet(top_a,mid_b,mid_a,ink)
		art.facet(mid_a,mid_b,base_b,ink.lerp(RUST,0.24))
		art.facet(mid_a,base_b,base_a,ink.lerp(EMBER,0.15))


func _submerged_foot(key: int, point: Vector2, near_exposed: bool, far_exposed: bool) -> Vector3:
	var x := point.x + clampf(point.x/5.0,-1,1)*(0.82+0.21*cos(point.y+point.x))
	var z := point.y
	if near_exposed: z += maxf(0,1.0-absf(point.y)/5.0)*1.05
	if far_exposed: z -= maxf(0,1.0-absf(point.y+STEP)/5.0)*0.85
	return Vector3(x,_lava_height(key,z)-0.67,z)


func _lava_height(key: int, z: float) -> float:
	var near := Route.tile_xy(key,Route.Branch.VOLCANO).y
	var far := Route.tile_xy(key+1,Route.Branch.VOLCANO).y
	return MAGMA_LEVEL-lerpf(near,far,-z/STEP)


func _lava_sea(art: Brush, key: int, rng: RandomNumberGenerator) -> void:
	var previous := art.transform
	var rise := (_lava_height(key,0.0)-_lava_height(key,-STEP))/STEP
	art.transform = Transform3D(Basis(Vector3.RIGHT,Vector3.UP,Vector3(0,rise,1)),Vector3(0,_lava_height(key,0.0),0))
	art.rect(-67,-STEP,67,0,0.0,Color("#c76947"))
	for i in 13:
		var center := Vector2(-53.0+i*8.7+rng.randf_range(-4,4),rng.randf_range(-STEP+3.8,-3.8))
		var width := rng.randf_range(4.0,13.4)
		var depth := rng.randf_range(1.22,3.55)
		var flow := Brush.outline([center.x-width,center.y+depth*0.24,center.x-width*0.56,center.y-depth*0.28,
			center.x-width*0.09,center.y-depth*0.83,center.x+width*0.71,center.y-depth*0.63,
			center.x+width,center.y-depth*0.07,center.x+width*0.24,center.y+depth*0.18,
			center.x-width*0.31,center.y+depth*0.80,center.x-width*0.82,center.y+depth*0.42])
		art.flat(flow,0.012+i*0.0019,EMBER.lerp(RUST,rng.randf_range(0.14,0.53)))
	for i in 17:
		var position := Vector2(rng.randf_range(-59,59),rng.randf_range(-STEP+0.65,-0.65))
		var reach := rng.randf_range(1.65,8.9)
		var glint := Brush.outline([position.x-reach,position.y+0.48,position.x-reach*0.72,position.y+0.33,
			position.x-reach*0.08,position.y+0.26,position.x+reach*0.49,position.y-0.12,position.x+reach,position.y-0.10,
			position.x+reach*0.57,position.y+0.08,position.x,position.y+0.49,position.x-reach*0.61,position.y+0.57])
		art.flat(glint,0.048+i*0.0008,GOLD.lerp(RUST,rng.randf_range(0.06,0.68)))
	art.transform = previous

func _scatter(art: Brush, side: float, far: float, ink: Color, rng: RandomNumberGenerator) -> void:
	for i in 19:
		var center := Vector2(side*rng.randf_range(6.3,46.2),rng.randf_range(far+2.0,-2.0))
		art.flat(Brush.oval(center,Vector2(rng.randf_range(0.7,3.6),rng.randf_range(0.36,1.93)),9),
			-0.025+i*0.0006,ink.lerp(BASALT if i%3 else SAND,rng.randf_range(0.13,0.47)))

func _shore_pools(art: Brush, side: float, rng: RandomNumberGenerator, bank: PackedVector2Array,
		near_cut: float, statue_at: float) -> void:
	var centers: Array[Vector2] = []
	var sizes: Array[Vector2] = []
	var cluster := rng.randf_range(-25.0,-8.0)
	var count := rng.randi_range(1,4)
	if rng.randf() < 0.15: count = 0
	for i in count:
		var wide := i == 0 and rng.randf() < 0.68
		var radii := Vector2(rng.randf_range(3.2,8.7),rng.randf_range(2.5,6.4)) if wide else Vector2(
			rng.randf_range(0.7,2.9),rng.randf_range(0.62,3.1))
		if not bank.is_empty(): radii *= rng.randf_range(0.56,0.78)
		var rotation := rng.randf_range(-0.38,0.38)
		var bound := Vector2(absf(cos(rotation))*radii.x+absf(sin(rotation))*radii.y,
			absf(cos(rotation))*radii.y+absf(sin(rotation))*radii.x)*1.14
		for attempt in 10:
			var z := clampf(cluster+rng.randf_range(-12.0,12.0),-STEP+bound.y+0.45,-near_cut-bound.y-0.45)
			var width := 25.0 if near_cut > 0.0 else 34.0
			if not bank.is_empty(): width = Cliffs.clear_width(bank,z,bound.y)
			var min_x := 7.7+bound.x
			var max_x := width-bound.x-0.48
			if max_x <= min_x: continue
			var x := lerpf(min_x,max_x,pow(rng.randf(),1.75))
			var center := Vector2(side*x,z)
			if x-bound.x < 10.4 and absf(z-statue_at) < bound.y+2.1: continue
			var overlaps := false
			for other in centers.size():
				if ((center-centers[other])/(bound+sizes[other]+Vector2.ONE*0.40)).length_squared() < 1.0:
					overlaps = true
					break
			if overlaps: continue
			centers.append(center)
			sizes.append(bound)
			_glow_pool(art,center,radii,rotation,rng.randf_range(0,TAU),-0.023+i*0.0017)
			break


func _glow_pool(art: Brush, center: Vector2, radii: Vector2, rotation: float, phase: float, y: float) -> void:
	var inks := [BASALT.darkened(0.11),Color("#91523f"),EMBER,Color("#f6b764")]
	for layer in inks.size():
		var points := PackedVector2Array()
		for i in 18:
			var angle := TAU*i/18.0
			var lobe := 0.96+sin(angle*3.0+phase)*0.13+cos(angle*5.0-phase)*0.08
			var offset := (Vector2(cos(angle),sin(angle))*radii*lobe*(1.0-layer*0.135)).rotated(rotation)
			points.append(center+offset)
		art.flat(points,y+layer*0.0004,inks[layer])
	var fleck := Brush.outline([-0.48,0.06,-0.16,-0.16,0.33,-0.26,0.52,-0.04,0.16,-0.07,-0.24,0.12])
	for i in fleck.size():
		fleck[i] = center + (fleck[i]*radii).rotated(rotation)
	art.flat(fleck,y+0.0017,GOLD)


func road_pool(at: float, width: float, depth: float, variant: int) -> ArrayMesh:
	var art := Brush.new()
	var half := Vector2(width,depth)*0.5
	var layers: Array[PackedVector2Array] = []
	var colors := [Color("#3f303c"),Color("#872f33"),Color("#d85732"),Color("#ff9a45"),
		Color("#ffd480"),Color("#fcb051")]
	for scale in [1.0,0.90,0.81,0.65]:
		var rim := PackedVector2Array()
		for i in 18:
			var angle := TAU*i/18.0
			var wobble := sin(angle*3.0+variant*2.16)*0.16+cos(angle*5.0)*0.07
			var p := Vector2(cos(angle),sin(angle))
			# Broad corners keep the visible bank close to the lane-sized collision area.
			p = p.sign()*Vector2(pow(absf(p.x),0.49),pow(absf(p.y),0.61))
			rim.append(p*half*scale*(0.92+wobble*(1.0-0.60*absf(p.x))))
		layers.append(rim)
	for side: float in [-1,1]:
		var streak := Brush.outline([-0.62,0.12,-0.21,-0.13,0.18,-0.25,0.57,-0.04,0.22,0.01,-0.26,0.05,-0.56,0.20])
		for i in streak.size():
			streak[i] = (streak[i]*side+Vector2(0.04,0.27*side))*half
		layers.append(streak)
	var first := floori((at-depth*0.68)/STEP)
	var last := floori((at+depth*0.68)/STEP)
	for key in range(first,last+1):
		var start := key*STEP
		var near := at-start
		var far := near-STEP
		var frame := Route.ground_frame(at,start,0,0,Route.Branch.VOLCANO)
		frame.origin -= frame.basis.z*near
		art.transform = frame
		var crop := Brush.outline([-width,far,width,far,width,near,-width,near])
		for index in layers.size():
			for piece in Geometry2D.intersect_polygons(layers[index],crop):
				art.flat(piece,0.018+index*0.005,colors[index])
	return art.mesh(paper)


func _put(world: Node3D,tile: Node3D, kind: String, point: Vector3, size: float, yaw: float, shadow: bool = false) -> void:
	var node: MeshInstance3D = world.paper_instance(tile, mesh_for(kind),point,Vector3.ONE*size,yaw)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func mesh_for(kind: String) -> ArrayMesh:
	if meshes.has(kind): return meshes[kind]
	var art := Brush.new()
	match kind:
		"ridge": _ridge(art)
		"columns","slag","lava_crest": _columns(art,kind)
		"ash_tree": _tree(art)
		"vent": _vent(art)
		"ember_grass","ember_fan": _embers(art,kind=="ember_fan")
		"beacon","fork_sign": _sign(art,kind=="fork_sign")
		"water": _water(art)
		"runner_statue": _runner_statue(art)
		"rebirth_flame": _flame(art)
		"rising_embers": _rising_embers(art)
	var mesh := art.mesh(paper)
	meshes[kind] = mesh
	return mesh

func _ridge(art: Brush) -> void:
	var base := [Vector3(-2.3,0,1.0),Vector3(1.9,0,1.1),Vector3(2.6,0,-0.7),Vector3(-1.7,0,-1.2)]
	var neck := [Vector3(-1.2,2.1,0.45),Vector3(1.0,1.65,0.42),Vector3(1.24,2.34,-0.39),Vector3(-1.06,2.5,-0.53)]
	var tip := Vector3(0.12,3.65,-0.35)
	for i in 4:
		var j := (i+1)%4
		var color := BASALT.lerp(RUST,float(i)*0.13)
		art.facet(base[i],neck[j],base[j],color)
		art.facet(base[i],neck[i],neck[j],color.lightened(0.075))
		art.facet(neck[i],tip,neck[j],color.lightened(0.15))
		var a: Vector3 = neck[i]
		var b: Vector3 = neck[j]
		var offset := Vector3(0,0,0.025 if i==0 else -0.025)
		art.facet(a+offset,b+offset,b.lerp(tip,0.31)+offset,RUST.lerp(SAND,0.25))

func _columns(art: Brush, kind: String) -> void:
	var counts := 4 if kind=="columns" else 3
	for i in counts:
		var x := -0.97+i*0.55
		var z := cos(i*2.0)*0.32
		var h := (0.89+sin(i*1.55)*0.61) * (1.28 if kind=="columns" else 0.64 if kind=="slag" else 0.81)
		var rim := Brush.outline([x-0.35,0,x-0.37,h*0.66,x-0.19,h,x+0.18,h*0.91,x+0.34,h*0.64,x+0.31,0])
		art.card(rim,0.34+z,0.61,BASALT.lightened(0.07+0.08*(i%3)),ASH)
		var ink := EMBER if kind=="lava_crest" else SAND.darkened(0.29)
		art.laminate(Brush.outline([x-0.29,h*0.59,x-0.18,h*0.91,x+0.17,h*0.83,x+0.26,h*0.64,x+0.05,h*0.69,x-0.08,h*0.49]),
			0.37+z,0.078,ink)
		if kind=="columns":
			art.line(Vector2(x-0.11,0.12),Vector2(x+0.04,h*0.71),0.059,0.39+z,SAND.darkened(0.35))

func _tree(art: Brush) -> void:
	for angle: float in [0.0,PI*0.5]:
		art.transform = Transform3D(Basis(Vector3.UP,angle),Vector3.ZERO)
		art.card(Brush.outline([-0.23,0,-0.14,1.4,-0.85,2.26,-1.17,2.44,-0.96,2.61,-0.32,2.12,-0.16,2.63,0.04,3.59,
			0.23,3.47,0.22,2.42,0.80,2.80,0.92,2.6,0.34,1.99,0.31,1.15,0.29,0]),0.092,0.17,Color("#55444a"),BASALT)
		art.line(Vector2(-0.024,0.39),Vector2(0.137,2.55),0.068,0.101,Color("#8f6556"))
	art.transform = Transform3D.IDENTITY

func _vent(art: Brush) -> void:
	_columns(art,"slag")
	art.flat(Brush.oval(Vector2(0,-0.12),Vector2(0.83,0.71),11),0.011,RUST)
	for layer in 3:
		var y := 0.71+layer*0.58
		var shift := sin(layer*1.65)*0.37
		art.laminate(Brush.oval(Vector2(shift,y),Vector2(0.49+layer*0.13,0.32+layer*0.08),9),
			0.083-layer*0.16,0.062,ASH.lerp(Color("#b48a76"),0.25+layer*0.12))
	for i in 3:
		art.laminate(Brush.oval(Vector2(-0.34+i*0.32,0.71+i*0.22),Vector2(0.08,0.10),7),0.146,0.068,EMBER)

func _embers(art: Brush, large: bool) -> void:
	for i in (7 if large else 5):
		var x := -0.63+i*(0.21 if large else 0.29)
		var h := (1.20+sin(i*1.68)*0.42) if large else (0.39+sin(i*1.68)*0.19)
		var lean := (i-3.0)*0.20
		art.laminate(Brush.outline([x-0.08,0,x-0.19,h*0.33,x+lean*0.68,h*0.68,x+lean,h,x+lean+0.07,h*0.51,x+0.19,0]),
			0.10+sin(i*2.72)*0.19,0.083,RUST.lerp(GOLD,0.22+0.17*(i%3)))

func _sign(art: Brush, fork: bool) -> void:
	art.box(Vector3(0,0.78,0),Vector3(0.19,1.57,0.24),BASALT)
	if fork:
		for side: float in [-1,1]:
			var y := 1.20+side*0.18
			var ink := Color("#a5c3c7") if side < 0 else GOLD
			art.laminate(Brush.outline([side*0.10,y-0.13,side*0.73,y-0.13,side*1.02,y,side*0.73,y+0.14,side*0.10,y+0.14]),0.17,0.099,ink)
	else:
		art.box(Vector3(0,1.32,0),Vector3(0.42,0.20,0.39),ASH)
		art.laminate(Brush.outline([-0.21,1.35,0,1.84,0.22,1.35,0,1.25]),0.13,0.21,GOLD)

func _water(art: Brush) -> void:
	art.flat(Brush.oval(Vector2.ZERO,Vector2(1.20,1.01),12),0.008,Color("#657a80"))
	art.flat(Brush.oval(Vector2.ZERO,Vector2(1.02,0.82),12),0.063,WATER.darkened(0.30))
	art.flat(Brush.oval(Vector2(-0.09,-0.03),Vector2(0.80,0.63),12),0.073,WATER)
	for turn in 2:
		art.transform = Transform3D(Basis(Vector3.UP,turn*PI*0.5),Vector3.ZERO)
		art.card(Brush.outline([-0.43,0.48,-0.38,0.76,-0.15,1.13,0.0,1.54,0.17,1.19,0.43,0.76,0.45,0.51,0.22,0.27,-0.23,0.28]),
			0.085,0.145,Color("#7fc5da"),Color("#3c6c85"))
		art.laminate(Brush.outline([-0.26,0.60,-0.10,1.06,0.0,1.21,-0.025,0.76,0.108,0.54,-0.095,0.44]),
			0.11,0.046,Color("#d8eef1"))
	art.transform = Transform3D.IDENTITY

func _runner_statue(art: Brush) -> void:
	var stone := Color("#aaa099")
	var shade := Color("#716b73")
	var edge := Color("#857b80")
	art.box(Vector3(0,0.105,0),Vector3(2.87,0.21,1.49),BASALT)
	art.box(Vector3(0,0.264,0),Vector3(2.71,0.16,1.35),shade)
	art.box(Vector3(0,0.365,0),Vector3(2.54,0.12,1.27),edge)
	# The rear boot is planted on the plinth, with the other knee lifted into the stride.
	art.card(Brush.outline([-0.37,1.85,0.19,1.69,-0.40,1.11,-0.78,0.62,-0.79,0.43,
		-1.17,0.43,-1.18,0.62,-0.98,0.88,-0.88,1.39]),0.02,0.46,edge,shade)
	art.card(Brush.outline([-0.22,1.74,0.13,1.98,0.78,1.65,0.93,1.41,0.66,0.86,0.93,0.78,
		0.95,0.62,0.49,0.58,0.30,0.75,0.47,1.35,-0.29,1.43]),0.33,0.29,stone,edge)
	art.card(Brush.outline([0.14,2.47,0.31,2.66,0.59,2.48,0.57,2.25,0.76,2.27,1.08,2.60,
		1.27,2.51,1.15,2.20,0.76,1.93,0.50,1.98,0.18,2.15]),-0.11,0.27,edge,shade)
	art.card(Brush.outline([-0.50,1.65,-0.43,1.98,-0.09,2.48,0.16,2.66,0.49,2.63,0.59,2.47,
		0.42,2.09,0.27,1.85,0.16,1.63,-0.09,1.54]),0.25,0.51,stone,shade)
	art.laminate(Brush.outline([-0.39,2.36,0.11,2.62,0.47,2.63,0.58,2.51,0.35,2.40,-0.61,2.40,-1.07,2.19,-1.12,2.28]),
		0.29,0.10,shade.lightened(0.23))
	art.card(Brush.outline([0.20,2.72,0.14,2.97,0.29,3.20,0.53,3.27,0.75,3.16,0.82,2.98,
		0.94,2.88,0.82,2.80,0.79,2.63,0.56,2.58,0.37,2.63]),0.24,0.48,stone.lightened(0.11),edge)
	art.laminate(Brush.outline([0.13,2.98,0.27,3.19,0.52,3.27,0.74,3.17,0.83,2.99,0.55,2.92,0.31,2.78,0.20,2.85]),
		0.28,0.09,shade.lightened(0.13))
	art.card(Brush.outline([0.18,2.45,0.30,2.30,0.17,2.07,-0.18,1.80,-0.44,1.82,-0.90,2.06,
		-0.86,2.25,-0.62,2.23,-0.33,2.11,-0.13,2.35]),0.43,0.29,stone.lightened(0.04),edge)
	art.line(Vector2(0.60,2.94),Vector2(0.79,2.96),0.047,0.304,shade)
	art.line(Vector2(-0.25,1.95),Vector2(-0.08,1.87),0.045,0.45,edge)
	art.line(Vector2(0.53,1.60),Vector2(0.69,1.48),0.051,0.35,edge)
	art.line(Vector2(-1.04,0.30),Vector2(0.92,0.30),0.036,0.68,SAND.darkened(0.13))

func _rebirth_fire(world: Node3D, tile: Node3D, art: Brush, rng: RandomNumberGenerator) -> void:
	var flame := mesh_for("rebirth_flame")
	var embers := mesh_for("rising_embers")
	var center := Vector2(0,-12.0)
	_glow_pool(art,center,Vector2(6.2,6.85),0.09,0.8,0.015)
	for index in 15:
		var angle := TAU*index/15.0
		var edge := center + Vector2(cos(angle)*6.15,sin(angle)*6.05)
		_put(world,tile,"slag",Vector3(edge.x,0.022,edge.y),rng.randf_range(0.33,0.61),angle*0.75)
	for row in 3:
		for column in 5:
			var x := (column-2)*1.93 + rng.randf_range(-0.53,0.53)
			var z := center.y+3.8-row*3.55+rng.randf_range(-0.84,0.84)
			var height := [0.58,1.23,1.02][row] as float
			height *= lerpf(1.0,0.56,absf(x)/5.2)*rng.randf_range(1.45,1.94)
			world.place_prop(tile,flame,Vector3(x,0.026,z),height,rng.randf_range(-0.94,0.94),
				rng.randf_range(0.055,0.12),false)
	for i in 5:
		world.place_prop(tile,embers,Vector3((i-2)*2.1,1.2,-13.5+i%2*2.8),0.94+i%3*0.16,
			i*0.59,0.085,false)


func _flame(art: Brush) -> void:
	for plane in 2:
		art.transform = Transform3D(Basis(Vector3.UP,plane*1.18),Vector3.ZERO)
		art.card(Brush.outline([-0.72,0.04,-1.04,0.51,-0.91,1.24,-0.51,1.93,-0.50,1.41,
			-0.23,1.03,-0.21,1.69,0.18,2.36,0.23,3.16,0.60,2.59,0.76,1.89,0.50,1.32,
			0.65,1.24,1.02,1.82,1.07,1.12,0.92,0.47,0.63,0.07,0,0]),
			0.081,0.13,Color("#d8603b"),Color("#a74b41"))
		art.laminate(Brush.outline([-0.55,0.08,-0.71,0.62,-0.60,1.24,-0.29,0.99,-0.04,0.69,
			-0.03,1.57,0.36,2.34,0.58,1.80,0.32,1.06,0.50,0.82,0.75,1.18,0.69,0.53,0.46,0.10]),
			0.118,0.065,Color("#ffae51"))
		art.laminate(Brush.outline([-0.35,0.10,-0.43,0.50,-0.29,0.75,-0.10,0.50,0.07,0.77,
			0.18,1.50,0.37,1.14,0.25,0.58,0.43,0.65,0.37,0.24,0.22,0.09]),
			0.150,0.060,Color("#ffe19c"))
	art.transform = Transform3D.IDENTITY


func _rising_embers(art: Brush) -> void:
	for i in 9:
		var x := sin(i*2.05)*1.16
		var y := 1.0+i*0.48
		var width := 0.058+i%3*0.023
		art.laminate(Brush.outline([x-width,y,x,y+0.18,x+width,y+0.05,x,y-0.083]),
			cos(i*1.73)*0.88,0.046,GOLD.lightened(i%3*0.11))
