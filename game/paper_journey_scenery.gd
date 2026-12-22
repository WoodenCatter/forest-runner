extends RefCounted

const Brush = preload("res://game/paper_brush.gd")
const Props = preload("res://game/paper_props.gd")
const Route = preload("res://game/paper_route.gd")
const Extra = preload("res://game/paper_journey_props.gd")
const HALF := Route.ROAD_HALF
const MARSH_WATER := Color("#497d83")
const WET_INK := Color("#75a195")
const GRASS := Color("#71877a")
const MUD := Color("#78795a")
const WOOD := Color("#ad825f")
const STONE := Color("#8f8d7e")
const CURB := Color("#b6ac94")
const STRIPE := Color("#ecd3a0")
const TOWN_GROUND := Color("#8b8176")

var extra: Extra


func _init(material: Material) -> void:
	extra = Extra.new(material)


func village_dressing(world: Node3D, tile: Node3D, ground: Brush, cottages: Array[Vector2], rng: RandomNumberGenerator) -> void:
	for parcel in cottages:
		var side := signf(parcel.x)
		var x := parcel.x
		var z := parcel.y
		var path_start := side * (HALF + 0.25)
		var path_end := x - side * 1.95
		ground.flat(Brush.outline([path_start,z+1.4,path_end,z+0.65,x,z+2.2,x,z+4.0,path_end,z+2.14,path_start,z+2.9]), -0.001,
			Color("#b6a27e"))
		_add(world,tile,"fence",0,Vector3(x+side*2.75,0,z+4.68),1.1,0.06)
		_add(world,tile,"straw",0,Vector3(x+side*3.35,0,z+3.1),0.9,0.12)
		_add(world,tile,"straw",0,Vector3(x+side*4.45,0,z+3.32),0.78,0.6)
		if z > -29.0:
			_add(world,tile,"flower_box",1,Vector3(x-side*2.15,0,z-2.2),0.78,side*0.18)
		for row in 4:
			var field_z := z + 6.0 + row*0.75
			if field_z < -0.25:
				for band in 3:
					var dx := x + side * (4.20 + band*1.28)
					ground.rect(dx-0.57,field_z-0.31,dx+0.57,field_z+0.29,-0.014,
						GRASS.lerp(Props.GOLD,rng.randf_range(0.37,0.60)))
					if row % 2 == band % 2:
						_generic(world,tile,"bloom",band,Vector3(dx,-0.019,field_z),0.54)


func marsh_section(world: Node3D, tile: Node3D, ground: Brush, key: int, near_z: float,
		far_z: float, rng: RandomNumberGenerator, dress: bool = true) -> void:
	ground.rect(-57,far_z,57,near_z,-0.74,MARSH_WATER)
	for side in [-1.0,1.0]:
		_marsh_bank(ground,key,near_z,far_z,side)
		if not dress:
			continue
		var count := 1 if near_z-far_z < 22.0 else 2+posmod(key+int(side),3)
		for group in count:
			var z := lerpf(near_z,far_z,(group+0.48)/count) + rng.randf_range(-0.93,0.82)
			var reach := _water_reach(key*Route.TILE_LENGTH-z,side)
			var size_class := posmod(key*2+group+int(side),4)
			var radius: Vector2 = [Vector2(0.86,1.08),Vector2(1.53,2.08),Vector2(3.24,3.73),Vector2(6.8,5.71)][size_class]
			var width := minf(radius.x*rng.randf_range(0.84,1.15),(reach-6.25)*0.39)
			var depth := minf(radius.y*rng.randf_range(0.78,1.19),minf(near_z-z,z-far_z)*0.86)
			if width < 0.76:
				continue
			var x: float = side * rng.randf_range(5.74+width*1.11,reach-0.51-width*1.11)
			_island(ground,Vector2(x,z),Vector2(width,depth),group)
			if width > 2.05 and depth > 1.55:
				var tree := "deadwood" if posmod(group+key,3)==0 else "willow"
				_add(world,tile,tree,0 if tree=="deadwood" else rng.randi_range(0,2),Vector3(x,-0.34,z-0.18),
					rng.randf_range(0.82,1.29),rng.randf_range(-0.41,0.35),0.012,true)
			elif width > 1.18 and group%2==0:
				_add(world,tile,"fallen_willow",0,Vector3(x,-0.34,z),0.66,-side*0.71)
			if width >= 1.2 and posmod(key+group+int(side),4) == 2:
				_add(world,tile,"heron",0,Vector3(x-side*width*0.54,-0.34,z+depth*0.14),0.86,side*0.45,0.0,true)
			var reed_count := clampi(roundi(width),1,5)
			for cluster in reed_count:
				var dx := x+lerpf(-width*0.53,width*0.53,(cluster+0.5)/reed_count)
				var dz := z+depth*rng.randf_range(0.30,0.50)
				_add(world,tile,"reeds",cluster%3,Vector3(dx,-0.346,dz),rng.randf_range(0.62,1.12),
					rng.randf_range(-0.35,0.34),0.027)
		_shore_pockets(world,tile,ground,key,near_z,far_z,side,rng)
		for cluster in (5 if near_z-far_z < 22 else 13):
			var z := rng.randf_range(far_z+0.9,near_z-0.9)
			var x: float = side * rng.randf_range(5.67,minf(8.35,_water_reach(key*Route.TILE_LENGTH-z,side)-0.28))
			_lily_pad(ground,Vector2(x,z),rng)
			if cluster % 3 == 1:
				_generic(world,tile,"bloom",cluster%2,Vector3(x,-0.706,z),0.33,0.2)
		for ring in 38:
			var z := rng.randf_range(far_z+0.31,near_z-0.31)
			var x: float = side*rng.randf_range(5.11,_water_reach(key*Route.TILE_LENGTH-z,side)-0.18)
			var size := rng.randf_range(0.38,1.67)
			var wash := MARSH_WATER.lerp(WET_INK.lightened(0.24),rng.randf_range(0.23,0.70))
			ground.flat(Brush.outline([x-size,z,x-size*0.40,z-0.073,x+size*0.39,z-0.043,x+size,z+0.039,x,z+0.11]),
				-0.731+float(ring%9)*0.00045,wash)
	_boardwalk(world,tile,ground,key,near_z,far_z)


func _water_reach(at: float, side: float) -> float:
	# A broad basin gives way to a hummock meadow and then a narrower outlet.
	var main := smoothstep(243.0+side*8.0,272.0+side*8.0,at)*(1.0-smoothstep(311.0+side*6.0,348.0+side*6.0,at))
	var outlet := smoothstep(383.0-side*9.0,410.0-side*9.0,at)*(1.0-smoothstep(425.0,455.0,at))
	var variation := sin(at*0.103+side*1.41)*1.28+cos(at*0.181-side*0.66)*0.55
	return maxf(6.75,8.35+(22.0+side*3.9)*main+(8.8-side*1.9)*outlet+variation)


func _marsh_bank(ground: Brush, key: int, near_z: float, far_z: float, side: float) -> void:
	for layer in 3:
		var rim := PackedVector2Array()
		var steps := ceili((near_z-far_z)/2.0)
		for i in range(steps + 1):
			var z := lerpf(near_z,far_z,float(i)/steps)
			var at := key * Route.TILE_LENGTH-z
			var fringe := _water_reach(at, side)
			rim.append(Vector2(side*(fringe+layer*0.64),z))
		rim.append(Vector2(side*57,far_z))
		rim.append(Vector2(side*57,near_z))
		var ink: Color = [WET_INK,Color("#899c75"),GRASS][layer]
		ground.flat(rim,-0.59+layer*0.10,ink)


func _shore_pockets(world: Node3D, tile: Node3D, ground: Brush, key: int, near_z: float,
		far_z: float, side: float, rng: RandomNumberGenerator) -> void:
	var origin := key*Route.TILE_LENGTH
	var count := 2+posmod(key+int(side),3)
	for i in count:
		var z := lerpf(near_z,far_z,(i+0.5)/count)
		var reach := _water_reach(origin-z,side)
		var size := Vector2(rng.randf_range(1.53,4.88),minf(rng.randf_range(0.94,3.65),(near_z-far_z)/count*0.37))
		var bank_edge := maxf(reach,maxf(_water_reach(origin-z-size.y,side),_water_reach(origin-z+size.y,side)))
		var x: float = side * (bank_edge+size.x*1.16+rng.randf_range(0.95,3.2))
		if reach < 18.5 and (i+key+int(side))%4 != 1:
			_pond(ground,Vector2(x,z),size,i+key)
			for clump in 3:
				var dx: float = x+side*size.x*(0.43+clump*0.22)
				var dz := z-size.y*0.54+clump*size.y*0.53
				_add(world,tile,"reeds",clump,Vector3(dx,-0.374,dz),0.68+clump*0.11,side*0.21,0.026)
		else:
			_add(world,tile,"reeds",i%3,Vector3(side*(reach+1.55),-0.384,z),1.25,side*0.23,0.026)
		var rear_x: float = side*minf(49.0,absf(x)+size.x+3.7)
		var tree := "deadwood" if (i+key)%2==0 else "willow"
		_add(world,tile,tree,0 if tree=="deadwood" else posmod(i+key,3),Vector3(rear_x,-0.381,z-0.82),
			rng.randf_range(0.89,1.55),side*0.14,0.009,absf(rear_x)<27.0)
		_add(world,tile,"reeds",(i+1)%3,Vector3(rear_x-side*1.02,-0.386,z+0.13),0.97,-side*0.32,0.026)


func _pond(ground: Brush, center: Vector2, radii: Vector2, pattern: int) -> void:
	for layer in 3:
		var edge := _scalloped_ring(center,radii*(1.0-layer*0.115),pattern)
		var ink: Color = [Color("#8f9f87"), WET_INK, MARSH_WATER.lerp(Color("#35666c"),0.23)][layer]
		ground.flat(edge,-0.378+0.004*layer,ink)
	for ray in 4:
		var x := center.x+sin(ray*2.76+pattern)*radii.x*0.43
		var z := center.y+(ray-1.5)*radii.y*0.26
		var reach := radii.x*(0.15+float(ray%3)*0.064)
		ground.flat(Brush.outline([x-reach,z,x-reach*0.22,z-0.042,x+reach,z+0.034,x+reach*0.36,z+0.067]),
			-0.366,MARSH_WATER.lerp(WET_INK,0.66))


func _scalloped_ring(center: Vector2, radii: Vector2, index: int) -> PackedVector2Array:
	var ring := PackedVector2Array()
	for i in 15:
		var a := TAU*float(i)/15.0
		var scallop := 1.0+cos(a*3.0+index)*0.077+sin(a*5+index)*0.048
		ring.append(center+Vector2(cos(a),sin(a))*radii*scallop)
	return ring


func _island(ground: Brush, center: Vector2, radii: Vector2, index: int) -> void:
	for layer in 3:
		var ring := _scalloped_ring(center,radii*(1.0-layer*0.105),index)
		var ink: Color = [WET_INK,MUD,GRASS][layer]
		ground.flat(ring,-0.61+layer*0.137+index*0.001,ink)


func _lily_pad(ground: Brush, center: Vector2, rng: RandomNumberGenerator) -> void:
	var size := rng.randf_range(0.20,0.46)
	var cut := rng.randf_range(0,TAU)
	var pad := PackedVector2Array([center])
	for i in 10:
		var a := cut + 0.24 + (TAU-0.68)*float(i)/9.0
		pad.append(center+Vector2(cos(a),sin(a)*0.76)*size)
	ground.flat(pad,-0.719,GRASS.lerp(Props.LIME,rng.randf_range(0.04,0.39)))


func shore_fringe(world: Node3D, tile: Node3D, ground: Brush, join_z: float, wet_direction: float) -> void:
	for side in [-1.0,1.0]:
		for layer in 3:
			var rim := PackedVector2Array()
			for point in 19:
				var x := HALF + 0.31 + point*2.89
				var runout := 0.72 + absf(sin(point*1.65))*2.06 + cos(point*0.42)*0.41
				var z := join_z + wet_direction*(runout+layer*0.54)
				rim.append(Vector2(side*x,z))
			rim.append(Vector2(side*57.13,join_z))
			rim.append(Vector2(side*(HALF+0.31),join_z))
			var ink: Color = [GRASS, MUD.lerp(GRASS,0.48), WET_INK][layer]
			ground.flat(rim,-0.052-layer*0.18,ink)
		for slot in 4:
			var x: float = side*(6.72+slot*1.4)
			var z := join_z + wet_direction*(0.76+0.28*sin(slot*2.19))
			_add(world,tile,"reeds",slot%3,Vector3(x,-0.065,z),0.82+0.09*slot,-side*0.23,0.02)


func marsh_approach(world: Node3D, tile: Node3D, ground: Brush, rng: RandomNumberGenerator,
		village_green: Color, village_track: Color) -> void:
	var join := -Route.SURFACE_JOIN
	ground.gradient_strip(-57,57,0,join,-0.033,village_green,GRASS)
	ground.gradient_strip(-HALF,HALF,0,join,0.0,village_track,WOOD)
	_mark_lanes(ground,Route.APPROACH_TILE,0,join,0.011)
	for side in [-1.0,1.0]:
		for i in 6:
			var z := -1.4 - i*2.87 + rng.randf_range(-0.31,0.34)
			var x: float = side * rng.randf_range(5.8, 9.1)
			var dust := GRASS.lerp(WET_INK, clampf(-z/20.0,0,1))
			ground.flat(_scalloped_ring(Vector2(x,z),Vector2(0.93,0.68+i*0.10),i),-0.021,dust)
			if i < 3:
				_generic(world,tile,"fern",i%3,Vector3(x,-0.014,z),0.63+0.11*i,side*0.17)
			else:
				_add(world,tile,"reeds",i%3,Vector3(x,-0.017,z),0.62+0.043*i,-side*0.16,0.017)
		for i in 5:
			var at := Vector2(side*(9.4+i*4.25+rng.randf_range(-1.2,1.2)), -1.8-i*2.87+side*0.56)
			var damp := clampf(-at.y / Route.SURFACE_JOIN, 0, 1)
			var radius := Vector2(2.1+damp*2.2,1.25+damp*1.04)
			ground.flat(_scalloped_ring(at,radius,i),-0.024,GRASS.lerp(WET_INK,damp))
			if i >= 2:
				ground.flat(_scalloped_ring(at,radius*0.68,i),-0.020,MARSH_WATER.lerp(GRASS,0.14))
				_add(world,tile,"reeds",i%3,Vector3(at.x-side*radius.x*0.68,-0.014,at.y+0.55),0.78+damp*0.44,-side*0.16,0.020)
				if i % 2 == 0:
					_add(world,tile,"willow",i%3,Vector3(at.x+side*radius.x*0.74,0,at.y-0.31),1.16,side*0.22,0.012,true)
			else:
				_generic(world,tile,"fir",i%4,Vector3(at.x+side*2.4,0,at.y),1.05-side*0.11,side*0.18)
				_generic(world,tile,"fern",i%3,Vector3(at.x-side*1.0,0,at.y+0.7),0.78)


func river_crossing(world: Node3D, tile: Node3D, ground: Brush, key: int, rng: RandomNumberGenerator, entering_town: bool) -> void:
	const WATER := Color("#4f8f9f")
	const FOAM := Color("#a4cbc8")
	var near := -Route.RIVER_NEAR
	var far := -Route.RIVER_FAR
	var near_ink := GRASS if entering_town else TOWN_GROUND
	var far_ink := TOWN_GROUND if entering_town else Color("#657a62")
	var approach := -4.0 if entering_town else 0.0
	ground.rect(-57, near, 57, approach, -0.055 if entering_town else -0.041, near_ink)
	ground.rect(-57, -Route.TILE_LENGTH, 57, far, -0.041 if entering_town else -0.028, far_ink)
	if entering_town:
		ground.gradient_strip(-HALF,HALF,approach,near,0.0,WOOD,Color("#c2a68a"))
		_street_surface(ground,key,far,-Route.TILE_LENGTH,rng)
	else:
		_street_surface(ground,key,approach,near,rng)
		ground.gradient_strip(-HALF,HALF,far,-Route.TILE_LENGTH,0.0,Color("#bfa481"),Color("#ad9c79"))
		_mark_lanes(ground,key,far,-Route.TILE_LENGTH,0.01)
	ground.rect(-67,far-0.22,67,near+0.22,-1.03,WATER)
	for side: float in [-1, 1]:
		var bank := near if side > 0 else far
		var shore := near_ink if side > 0 else far_ink
		for run in range(-13,13):
			var x := run*4.6
			var inset := 0.66+0.35*absf(sin(run*1.56))
			var edge := Brush.outline([x,bank+side*0.08,x+4.6,bank+side*0.08,x+4.6,bank-side*inset,
				x+2.5,bank-side*(inset+0.47),x+1.0,bank-side*inset,x,bank-side*0.73])
			ground.flat(edge, -0.49, shore.lightened(0.18))
			ground.rect(x,minf(bank+side*0.22,bank-side*0.38),x+4.6,maxf(bank+side*0.22,bank-side*0.38),-0.18,shore.darkened(0.12))
		for i in 32:
			var x := -57.0+i*3.67+rng.randf_range(-0.74,0.74)
			var z := bank-side*rng.randf_range(1.15,4.81)
			var width := rng.randf_range(0.75,2.23)
			ground.flat(Brush.outline([x-width,z,x-width*0.30,z-0.11,x+width,z+0.05,x+width*0.32,z+0.17]),
				-1.022+float(i%7)*0.001,WATER.lerp(FOAM,rng.randf_range(0.32,0.68)))
	_crossing_deck(ground,near,far,rng,entering_town)
	for side: float in [-1, 1]:
		if entering_town:
			_bank_fence(ground, side, far-1.65, true)
			_add(world,tile,"gate_pier",0,Vector3(side*6.31,0,far-3.25),1.18,-side*0.19,0,true)
			_generic(world,tile,"lantern",0,Vector3(side*6.06,0,far-6.62),1.10,-side*0.16)
			for i in 6:
				_add(world,tile,"reeds",i%3,Vector3(side*(6.9+i*3.14),-0.043,-6.14+sin(i*1.5)*0.55),0.72+i%2*0.24)
		else:
			_bank_fence(ground, side, near+1.80, false)
			_generic(world,tile,"lantern",0,Vector3(side*5.95,0,near+4.34),1.11,-side*0.16)
			for i in 5:
				_generic(world,tile,"fir",i%4,Vector3(side*(7.2+i*3.3),0,far-4.6-(i%2)*2.2),1.05+i*0.12,side*0.18)
				_generic(world,tile,"fern",i%3,Vector3(side*(6.5+i*2.74),0,far-2.8),0.78)


func _crossing_deck(ground: Brush, near: float, far: float, rng: RandomNumberGenerator, townward: bool) -> void:
	var ink := Color("#c2ad96") if townward else Color("#a37d57")
	var trim := Color("#e0c8a5") if townward else Color("#c69966")
	var center := (near+far)*0.5
	var length := near-far
	ground.box(Vector3(0,-0.31,center),Vector3(9.7,0.62,length),ink.darkened(0.27))
	for board in 18:
		var along := near-(board+0.5)*length/18.0
		ground.rect(-HALF,along-length/36.0+0.017,HALF,along+length/36.0-0.017,0.009,ink.lerp(trim,rng.randf_range(0.06,0.56)))
	_mark_lanes(ground,0,near,far,0.014)
	for side: float in [-1,1]:
		var x := 4.92*side
		ground.box(Vector3(x,0.60,center),Vector3(0.22,0.13,length),trim)
		ground.box(Vector3(x,0.28,center),Vector3(0.14,0.10,length),ink.darkened(0.14))
		for post in 8:
			var z := lerpf(near-0.25,far+0.25,post/7.0)
			ground.box(Vector3(x,0.26,z),Vector3(0.26,0.74,0.26),ink.darkened(0.19))
		for z in [near-2.2, far+2.2]:
			ground.box(Vector3(side*3.95,-0.70,z),Vector3(0.83,0.65,2.25),ink.darkened(0.26))


func _bank_fence(ground: Brush, side: float, z: float, stone: bool) -> void:
	var ink := Color("#bdad98") if stone else Color("#967455")
	for i in 13:
		var x := side*(7.6+i*3.27)
		ground.box(Vector3(x,0.35,z),Vector3(0.37,0.79,0.38),ink)
		ground.box(Vector3(x,0.76,z),Vector3(0.50,0.11,0.47),ink.lightened(0.19))
		if i < 12:
			ground.box(Vector3(x+side*1.63,0.58,z),Vector3(3.12,0.14,0.20),ink.darkened(0.18))
			ground.box(Vector3(x+side*1.63,0.29,z),Vector3(3.12,0.10,0.17),ink.darkened(0.22))


func _boardwalk(world: Node3D, tile: Node3D, ground: Brush, key: int, near_z: float, far_z: float) -> void:
	var deck := Brush.new()
	var length := near_z-far_z
	var middle := (near_z+far_z)*0.5
	deck.box(Vector3(0,-0.16,middle),Vector3(HALF*2,0.33,length),WOOD.darkened(0.29))
	var plank_count := ceili(length/0.87)
	for row in plank_count:
		var z0 := lerpf(near_z,far_z,float(row+1)/plank_count)
		var z1 := lerpf(near_z,far_z,float(row)/plank_count)
		var grain := 0.50+0.44*sin((key*91.0+row)*12.331)
		var ink := WOOD.lerp(Props.CREAM,0.09+grain*0.30)
		ground.rect(-HALF,z0+0.013,HALF,z1-0.013,0.008,ink)
		if row % 3 == 1:
			for side in [-1,1]:
				var x: float = side*(HALF - 0.29)
				ground.flat(Brush.oval(Vector2(x,(z0+z1)*0.5),Vector2(0.07,0.065),6),0.012,WOOD.darkened(0.42))
	for side in [-1.0,1.0]:
		var x: float = side*(HALF-0.15)
		deck.box(Vector3(x,-0.10,middle),Vector3(0.25,0.18,length),WOOD.darkened(0.18))
		var count := ceili(length/3.24)
		for i in count:
			var z := lerpf(near_z,far_z,(i+0.48)/count)
			deck.box(Vector3(x,-0.44,z),Vector3(0.20,0.62,0.23),WOOD.darkened(0.25))
	_mark_lanes(ground,key,near_z,far_z,0.017)
	world.paper_instance(tile,deck.mesh(world.props.material),Vector3.ZERO)


func town_section(world: Node3D, tile: Node3D, ground: Brush, key: int, near_z: float,
		far_z: float, rng: RandomNumberGenerator, is_gate: bool) -> void:
	ground.rect(-57,far_z,57,near_z,-0.041,TOWN_GROUND)
	_street_surface(ground,key,near_z,far_z,rng)
	for side: float in [-1.0,1.0]:
		var facing: float = -side*PI*0.5
		_town_backstreets(world,tile,ground,key,near_z,far_z,side,rng)
		var count := 1 if is_gate else 3
		for unit in count:
			var base_z := lerpf(near_z,far_z,(unit+0.55)/count)
			var scale := rng.randf_range(0.94,1.11)
			var x: float = side*(10.75+rng.randf_range(-0.24,0.51))
			var z := base_z+rng.randf_range(-0.68,0.39)
			var chapel := _has_chapel(key, side) and unit == 1
			var square := key == Route.TOWN_GATE_TILE + 1 and side < 0 and unit == 1
			var clock := key == Route.TOWN_GATE_TILE + 4 and side > 0 and unit == 1
			var block_type := posmod(key+unit*3+int(side),8)
			if square:
				_town_square(world,tile,ground,side,z)
			elif clock:
				_add(world,tile,"clock_tower",0,Vector3(side*11.62,0.018,z),1.02,facing+side*0.26,0,true)
			elif chapel:
				_add(world,tile,"chapel",0,Vector3(side*12.15,0.019,z),1.03,facing,0,true)
				_add(world,tile,"topiary",0,Vector3(side*7.58,0.025,z+2.87),0.86,facing)
				_add(world,tile,"topiary",0,Vector3(side*7.58,0.025,z-2.87),0.86,facing)
			elif block_type == 1 and not is_gate:
				_add(world,tile,"market",posmod(key,2),Vector3(x-side*0.95,0.027,z),1.10,facing)
				_add(world,tile,"well",0,Vector3(x+side*2.48,0.027,z-3.6),0.84,facing)
			elif block_type in [2,5]:
				_add(world,tile,"terrace_house",posmod(key,2),Vector3(x,0.019,z),scale,facing,0,true)
			elif block_type == 6:
				_add(world,tile,"inn",0,Vector3(x+side*0.66,0.019,z),scale,facing,0,true)
			else:
				_add(world,tile,"row_house",posmod(key+unit*2+int(side),3),Vector3(x,0.019,z),scale,facing,0,true)
			var light_z := z + (3.64 if chapel else 2.15)
			var light_x: float = side * 5.89
			_light_pool(ground,Vector2(light_x,light_z))
			_generic(world,tile,"lantern",0,Vector3(light_x,0.03,light_z),1.22,-side*0.11)
			_generic(world,tile,"bloom",unit%2,Vector3(light_x+side*1.40,0.025,light_z-0.56),0.68)
			if unit == 1 and not chapel and not square:
				_add(world,tile,"topiary",0,Vector3(side*7.99,0.016,z-3.2),0.98,facing)
			if unit == 0:
				_add(world,tile,"flower_box",posmod(key+int(side),2),Vector3(side*7.37,0.019,z-2.6),0.77,facing+side*0.14)
			if not square and not is_gate and posmod(key+unit+int(side),5) != 1:
				_town_residents(world,tile,side,z,key*3+unit*2+int(side)*2,block_type == 1 or chapel)
		if is_gate:
			var z := near_z-2.17
			var x: float = side*6.25
			_add(world,tile,"gate_pier",0,Vector3(x,0.016,z),1.23,-side*0.17,0,true)
			_generic(world,tile,"flag",0 if side<0 else 1,Vector3(x+side*1.18,0,z+2.8),1.43,-side*0.31)

func _town_square(world: Node3D, tile: Node3D, ground: Brush, side: float, z: float) -> void:
	var center := Vector2(side*10.9,z)
	ground.flat(Brush.oval(center,Vector2(4.14,4.29),12),0.009,Color("#a89b89"))
	ground.flat(Brush.oval(center,Vector2(3.60,3.73),12),0.011,Color("#c2b397"))
	for index in 12:
		var at := center+Vector2(0,3.12).rotated(TAU*index/12.0)
		ground.flat(Brush.oval(at,Vector2(0.21,0.19),6),0.013,Color("#897f78"))
	_add(world,tile,"fountain",0,Vector3(center.x,0.02,z),1.28,0.20,0,true)
	_add(world,tile,"plaza_bench",0,Vector3(side*8.04,0.02,z-2.04),0.94,side*1.06,0,true)
	_add(world,tile,"plaza_bench",0,Vector3(side*12.68,0.02,z+2.98),0.91,2.55,0,true)
	_add(world,tile,"flower_box",0,Vector3(side*13.72,0.021,z-1.81),1.0,side*1.40)
	_town_residents(world,tile,side,z+0.52,10,true)
	_add(world,tile,"resident",1,Vector3(side*11.78,0.016,z+2.58),0.93,-side*0.62,0,true)


func _town_residents(world: Node3D, tile: Node3D, side: float, z: float, plot: int, pair: bool) -> void:
	var variant := posmod(plot,5)
	var offset := -0.66+sin(plot*2.67)*0.68
	var frontage := 6.93 + 0.20*cos(plot)
	_add(world,tile,"resident",variant,Vector3(side*frontage,0.013,z+offset),0.95+0.031*sin(plot),
		-side*0.69+sin(plot*1.3)*0.37,0.0,true)
	if pair:
		_add(world,tile,"resident",(variant+3)%5,Vector3(side*(frontage+0.84),0.013,z+offset-0.71),
			0.95,side*0.53,0.0,true)


func _has_chapel(key: int, side: float) -> bool:
	var offset := key - (Route.TOWN_GATE_TILE+3)
	return offset >= 0 and offset%27 == 0 and side == (1.0 if offset%54 == 0 else -1.0)


func _town_backstreets(world: Node3D, tile: Node3D, ground: Brush, key: int, near_z: float,
		far_z: float, side: float, rng: RandomNumberGenerator) -> void:
	var span := near_z-far_z
	var count := 1 if span < 22.0 else 3
	for row in 3:
		var near_x: float = side * (15.8+row*10.76)
		var far_x: float = side * (25.78+row*10.76)
		var color := TOWN_GROUND.lerp(CURB,0.23-float(row)*0.045)
		ground.rect(minf(near_x,far_x),far_z,maxf(near_x,far_x),near_z,-0.035+row*0.001,color)
		for lane in count:
			var z := lerpf(near_z,far_z,(lane+0.56)/count)
			var x: float = side * (20.4+row*10.7+rng.randf_range(-0.95,1.17))
			if row == 0 or posmod(lane+row+key+int(side),4) != 1:
				_add(world,tile,"back_house",posmod(key+int(side)+lane+row,3),Vector3(x,-0.018,z),
					rng.randf_range(0.90,1.23),-side*PI*0.5)
			else:
				for planter in 2:
					_add(world,tile,"topiary",0,Vector3(x+side*(planter-0.5)*2.2,-0.024,z-0.7),0.85)
			var low_lane := z+span/count*0.42
			if low_lane < near_z:
				ground.rect(minf(near_x,far_x),low_lane-0.22,maxf(near_x,far_x),low_lane,-0.028,color.darkened(0.14))


func _street_surface(ground: Brush, key: int, near_z: float, far_z: float, rng: RandomNumberGenerator) -> void:
	ground.rect(-HALF,far_z,HALF,near_z,0.0,STONE.darkened(0.16))
	var rows := ceili((near_z-far_z)/1.46)
	for row in rows:
		var z0 := lerpf(near_z,far_z,float(row+1)/rows)+0.019
		var z1 := lerpf(near_z,far_z,float(row)/rows)-0.019
		var last_x := -HALF
		for col in range(1,9):
			var x := minf(HALF,-HALF+float(col)*1.39 - (0.64 if row%2 else 0.0))
			var ink := STONE.lerp(Props.CREAM,rng.randf_range(0.09,0.27))
			ground.flat(Brush.outline([last_x+0.018,z0+0.08,last_x+0.08,z0,x-0.08,z0,x-0.018,z0+0.09,
				x-0.018,z1-0.09,x-0.073,z1,last_x+0.073,z1,last_x+0.018,z1-0.09]),0.003,ink)
			last_x = x
			if x >= HALF:
				break
	for side in [-1.0,1.0]:
		for panel in 6:
			var z := lerpf(near_z,far_z,float(panel+0.5)/6.0)
			var step := (near_z-far_z)/6.0*0.5
			var x0: float = side * (HALF+0.18)
			var x1: float = side * 15.6
			var paving := CURB.darkened(0.11 + float(panel%3)*0.035)
			ground.rect(minf(x0,x1),z-step+0.020,maxf(x0,x1),z+step-0.020,0.003,paving)
			for joint in 5:
				var seam: float = side * (HALF+1.27+joint*1.94+float(panel%2)*0.51)
				ground.rect(seam-0.028,z-step+0.05,seam+0.028,z+step-0.05,0.008,paving.darkened(0.14))
		var rim: float = side*(HALF+0.07)
		ground.rect(rim-0.079,far_z,rim+0.079,near_z,0.010,STRIPE.darkened(0.19))
	_mark_lanes(ground,key,near_z,far_z,0.012)


func _light_pool(ground: Brush, center: Vector2) -> void:
	for layer in 3:
		var radii := Vector2(1.42,1.67)*(1.0-layer*0.26)
		var ink := CURB.darkened(0.12).lerp(Color("#ead39a"),0.20+layer*0.16)
		ground.flat(Brush.oval(center,radii,14),0.010+0.0013*layer,ink)


func _mark_lanes(ground: Brush, key: int, near_z: float, far_z: float, y: float) -> void:
	for x in [-HALF+0.16,HALF-0.16]:
		ground.rect(x-0.040,far_z,x+0.040,near_z,y,STRIPE)
	# Absolute-distance cadence keeps markings consistent across recycled tiles.
	var origin := key * Route.TILE_LENGTH
	var first := floori((origin-near_z)/1.84)
	var last := ceili((origin-far_z)/1.84)
	for period in range(first,last+1):
		var at := origin-float(period)*1.84
		var near := minf(near_z,at-0.26)
		var far := maxf(far_z,at-0.91)
		if near <= far:
			continue
		for x in [-1.6,1.6]:
			ground.rect(x-0.060,far,x+0.060,near,y,STRIPE.lightened(0.12))


func _add(world: Node3D, tile: Node3D, kind: String, variant: int, position: Vector3, size: float,
		yaw: float = 0.0, wind: float = 0.0, shadow: bool = false) -> void:
	world.place_prop(tile,extra.get_mesh(kind,variant),position,size,yaw,wind,shadow)


func _generic(world: Node3D, tile: Node3D, kind: String, variant: int, position: Vector3, size: float,
		yaw: float = 0.0) -> void:
	world.place_prop(tile,world.props.plant_mesh(kind,variant),position,size,yaw,0.016 if kind == "fern" else 0.0,
		kind in ["fir","maple","lantern"] and absf(position.x)<20)
