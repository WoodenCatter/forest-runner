extends RefCounted

const Brush = preload("res://game/paper_brush.gd")
const Route = preload("res://game/paper_route.gd")
const STEP := Route.TILE_LENGTH
const HALF := Route.ROAD_HALF
const LIMESTONE := Color("#b9afa0")
const MORTAR := Color("#776d7b")
const BRONZE := Color("#c49a62")
const VERDIGRIS := Color("#688f8a")
const CLOUD_TOP := Color("#cadbdc")
const CLOUD_SHADE := Color("#9aaec1")
const TWILIGHT := Color("#4c567e")
const NIGHT := Color("#252d57")
const MOON := Color("#f5dca2")
const MEADOW := Color("#344466")
const LIGHT_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
void fragment() { ALBEDO = COLOR.rgb; }
"""
const CLOUD_FADE_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert_wrap, specular_disabled;
void fragment() {
	ALBEDO = COLOR.rgb * 0.95;
	ALPHA = COLOR.a;
}
"""
const MEADOW_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_back, diffuse_lambert_wrap, specular_disabled;
varying vec3 paper;
void vertex() { paper = VERTEX; }
void fragment() {
	float near_track = 1.0 - smoothstep(3.4, 13.0, abs(paper.x));
	float edge = 1.0 - smoothstep(10.0, 51.0, abs(paper.x));
	float tooth = fract(sin(dot(floor(paper.xz * 112.0), vec2(14.6, 31.9))) * 21164.13);
	ALBEDO = COLOR.rgb * (mix(0.67,1.16,near_track) + (tooth - 0.5) * 0.07);
	ALPHA = edge * COLOR.a;
}
"""

var material: Material
var light_paper := ShaderMaterial.new()
var meadow_paper := ShaderMaterial.new()
var cloud_fade_paper := ShaderMaterial.new()
var meshes: Dictionary = {}


func _init(paper: Material) -> void:
	material = paper
	var shader := Shader.new()
	shader.code = LIGHT_SHADER
	light_paper.shader = shader
	var meadow := Shader.new()
	meadow.code = MEADOW_SHADER
	meadow_paper.shader = meadow
	var cloud_fade := Shader.new()
	cloud_fade.code = CLOUD_FADE_SHADER
	cloud_fade_paper.shader = cloud_fade


func section(world: Node3D, tile: Node3D, ground: Brush, key: int, rng: RandomNumberGenerator,
		stars: bool) -> void:
	var dusk := 1.0 if stars else smoothstep(Route.STARS_TILE - 4.0, Route.STARS_TILE - 0.35, key)
	if stars:
		_star_meadow(world, tile, ground, key, rng)
		_star_field(world, tile, ground, key, rng)
	else:
		var ascending := key == Route.STARS_TILE - 1
		if ascending:
			# Keep the cloud sea low as the player climbs to the stars.
			var grade := (Route.tile_xy(key+1).y - Route.tile_xy(key).y) / STEP
			ground.transform = Transform3D(Basis(Vector3.RIGHT,Vector3.UP,Vector3(0,grade,1)),Vector3.ZERO)
			var sea := Brush.new()
			sea.transform = ground.transform
			var ink := CLOUD_SHADE.lerp(NIGHT,dusk)
			sea.gradient_strip(-92,92,0,-STEP,-13.0,ink,Color(ink,0.0))
			world.paper_instance(tile,sea.mesh(cloud_fade_paper),Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cloud_bed(ground, dusk, rng, not ascending)
		ground.transform = Transform3D.IDENTITY
		if ascending:
			_ascent(world,tile,key)
		if not Route.gap_tile(key):
			_island_ground(ground,key,rng)
			_deck(ground, key)
			_islands(world, tile, key, rng)


func cloud_approach(ground: Brush, rng: RandomNumberGenerator) -> void:
	_cloud_bed(ground, 0.0, rng)


func _deck_ink(at: float) -> Color:
	var rise := smoothstep(Route.RUINS_BEGIN, Route.RUINS_BEGIN + 34.0, at)
	var dusk := smoothstep(Route.STARS_BEGIN - 78.0, Route.STARS_BEGIN + 34.0, at)
	return Color("#abc4cf").lerp(Color("#baaea4"), rise).lerp(Color("#978f9f"), dusk)


func _deck(art: Brush, key: int) -> void:
	var start := key * STEP
	var near_ink := _deck_ink(start)
	var far_ink := _deck_ink(start + STEP)
	var stroke := near_ink.lerp(MOON, 0.57)
	art.gradient_strip(-HALF, HALF, 0, -STEP, 0.0, near_ink, far_ink)
	for side: float in [-1, 1]:
		var edge := side * (HALF + 0.36)
		var cap := near_ink.lightened(0.25)
		art.box(Vector3(edge, -0.29, -STEP*0.5), Vector3(0.76, 0.56, STEP), near_ink.darkened(0.22))
		art.box(Vector3(edge, -0.045, -STEP*0.5), Vector3(0.76, 0.10, STEP), cap)
		art.box(Vector3(edge + side*0.13, -0.57, -STEP*0.5), Vector3(0.50, 0.13, STEP), near_ink.darkened(0.42))
		for section_index in 4:
			var depth := -3.0 - section_index * 8.2
			art.box(Vector3(edge + side*0.09, -0.49, depth), Vector3(0.81, 0.57, 0.74), cap.darkened(0.15))
			art.flat(_diamond(Vector2(edge, depth), Vector2(0.18, 0.45)), 0.012, BRONZE)
	for divider: float in [-1.6, 1.6]:
		for mark in 12:
			var z := -0.70 - 2.82 * mark
			art.rect(divider - 0.051, z - 0.59, divider + 0.051, z, 0.006, stroke)
	for row in 11:
		var z := -1.42 - row * 3.06
		art.rect(-HALF + 0.14, z - 0.027, HALF - 0.14, z + 0.027, 0.003, near_ink.darkened(0.123))
		for lane: float in [-3.2, 0, 3.2]:
			art.rect(lane - 0.42, z - 0.44, lane + 0.29, z - 0.39, 0.004, near_ink.lightened(0.16))


func _island_ground(ground: Brush, key: int, rng: RandomNumberGenerator) -> void:
	var shore := Color("#889787").lerp(Color("#ae9b88"), float((key-Route.RUINS_TILE)/Route.ISLAND_TILES)*0.15)
	var leading := posmod(key-Route.RUINS_TILE,Route.ISLAND_TILES) == 0
	for side: float in [-1, 1]:
		var edge := PackedVector2Array()
		var profile := [10.40,12.3,14.4,13.6,14.1] if leading else [14.1,15.4,13.7,11.5,9.2]
		for point in 5:
			var jitter := rng.randf_range(-0.62,0.62) if point in [1,2,3] else 0.0
			edge.append(Vector2(side * (profile[point]+jitter),-STEP*point/4.0))
		var top := PackedVector2Array([Vector2(0,0)])
		top.append_array(edge)
		top.append(Vector2(0,-STEP))
		ground.flat(top,-0.024,shore)
		for i in range(edge.size()-1):
			_ledge(ground,edge[i],edge[i+1],side<0,shore,4.6)
		if leading:
			_ledge(ground,Vector2(0,0),edge[0],side>0,shore,4.2)
		else:
			_ledge(ground,edge[-1],Vector2(0,-STEP),side>0,shore,5.2)
		for patch in 8:
			var x := side * rng.randf_range(6.05,8.32)
			var z := rng.randf_range(-STEP+2.8,-2.8)
			var ink := shore.lerp(Color("#b2b694") if patch%2 else VERDIGRIS,rng.randf_range(0.17,0.60))
			ground.flat(_scallops(Vector2(x,z),Vector2(rng.randf_range(0.66,1.13),rng.randf_range(1.0,2.5)),patch),-0.020+patch*0.001,ink)


func _ledge(art: Brush, a: Vector2, b: Vector2, reverse: bool, surface_ink: Color, depth: float) -> void:
	var top_a := Vector3(a.x,-0.024,a.y)
	var top_b := Vector3(b.x,-0.024,b.y)
	if reverse:
		var swap := top_a
		top_a = top_b
		top_b = swap
	var low_a := Vector3(top_a.x*0.83,-1.12,lerpf(top_a.z,-STEP*0.5,0.12))
	var low_b := Vector3(top_b.x*0.83,-1.12,lerpf(top_b.z,-STEP*0.5,0.12))
	var foot_a := Vector3(top_a.x*0.50,-depth,lerpf(top_a.z,-STEP*0.5,0.28))
	var foot_b := Vector3(top_b.x*0.50,-depth,lerpf(top_b.z,-STEP*0.5,0.28))
	art.facet(top_a,low_a,low_b,surface_ink.darkened(0.17))
	art.facet(top_a,low_b,top_b,surface_ink.lightened(0.12))
	art.facet(low_a,foot_a,foot_b,MORTAR.darkened(0.13))
	art.facet(low_a,foot_b,low_b,MORTAR)


func _cloud_bed(art: Brush, dusk: float, rng: RandomNumberGenerator, floor: bool = true) -> void:
	var floor_ink := CLOUD_SHADE.lerp(NIGHT, dusk)
	if floor:
		art.rect(-92, -STEP, 92, 0, -13.0, floor_ink)
	for side: float in [-1, 1]:
		for patch in 10:
			var width := rng.randf_range(4.4, 15.6)
			var length := rng.randf_range(3.2, 9.7)
			var x := side * rng.randf_range(5.0, 66.0)
			var z := rng.randf_range(-STEP, 0.0)
			var ink := CLOUD_TOP.lerp(floor_ink, rng.randf_range(0.04, 0.31)).lerp(TWILIGHT, dusk * 0.88)
			if dusk > 0.50:
				ink = ink.lerp(Color("#555374") if patch % 3 == 0 else NIGHT, (dusk-0.5) * 1.24)
			# Different heights let neighbouring tiles overlap like shuffled paper.
			var y := -10.9 + rng.randf_range(0.0, 1.85) - dusk * 0.50
			art.flat(_scallops(Vector2(x, z), Vector2(width, length), patch), y, ink.darkened(0.15))
			art.flat(_scallops(Vector2(x - width*0.06, z - 0.25), Vector2(width*0.92, length*0.91), patch), y + 0.035, ink)
			if patch % 2 == 0:
				art.flat(_scallops(Vector2(x - width*0.16, z - 0.31), Vector2(width*0.54, length*0.48), patch), y + 0.052, ink.lightened(0.14))

func _ascent(world: Node3D, tile: Node3D, key: int) -> void:
	var from := Route.tile_xy(key).y
	var to := Route.tile_xy(key+1).y
	for side: float in [-1,1]:
		for i in 5:
			var t := (2.4 + i*7.0 + 1.15*side)/STEP
			var lift := lerpf(from,to,smoothstep(0.0,1.0,t))-lerpf(from,to,t)
			var x := side*(10.3 + float((i+int(side)+5)%3)*3.1)
			var z := -STEP*t
			var drift := 1.08 + (i%3)*0.22
			_place(world,tile,"climb_cloud",Vector3(x,lift-3.7+(i%2)*1.4,z),Vector3(drift,drift*0.86,drift),side*0.24)
			_place(world,tile,"spark",Vector3(side*(4.7+(i%2)*1.2),lift+0.65,z-0.9),Vector3.ONE*(0.24+(i%3)*0.09),side*0.27)

func _climb_cloud(art: Brush) -> void:
	var body := Brush.outline([-3.7,0.07,-3.15,0.49,-2.30,0.67,-1.66,1.02,-0.72,1.09,-0.02,0.86,
		0.68,1.30,1.75,1.21,2.44,0.79,3.16,0.72,3.62,0.34,3.36,0.05,2.81,-0.18,1.0,-0.19,-0.58,-0.26,-2.74,-0.14])
	art.card(body,0.08,0.15,Color("#a9aeca"),Color("#7b87aa"))
	art.laminate(Brush.outline([-3.18,0.28,-2.25,0.49,-1.69,0.88,-0.87,0.92,-0.09,0.71,0.68,1.11,1.56,1.04,
		2.20,0.72,2.92,0.56,2.27,0.44,1.16,0.56,0,0.37,-1.29,0.53,-2.08,0.30]),0.112,0.065,Color("#c5c8de"))

func _islands(world: Node3D, tile: Node3D, key: int, rng: RandomNumberGenerator) -> void:
	var landing := posmod(key-Route.RUINS_TILE,Route.ISLAND_TILES) == 0
	for side: float in [-1, 1]:
		var buildings := ["shrine", "arch", "broken_arch", "arch"]
		var building: String = buildings[posmod(key + int(side), buildings.size())]
		var local := Vector3(side*rng.randf_range(8.2,9.0),0.01,rng.randf_range(-21.4,-13.0))
		_place(world, tile, building, local, Vector3.ONE * rng.randf_range(0.92,1.28), -side*0.47, true)
		_place(world, tile, "pillar", local + Vector3(side*1.65,0,2.9), Vector3.ONE * 0.62, side*0.52, true)
		_place(world, tile, "rubble", local + Vector3(-side*1.30,0,3.4), Vector3.ONE * 0.58, -side*0.72)
		var shelf := Vector3(side*rng.randf_range(20.0,27.0), rng.randf_range(-4.2,-0.6), -24.0 + side*3.7)
		_place(world, tile, "stepped_island", shelf, Vector3(2.6, 2.32, 2.35), -side*0.38)
		_place(world, tile, "shrine", shelf + Vector3(side*1.05,0,1.20), Vector3.ONE * 1.18, side*0.69)
		var lip := -3.0 if landing else -30.9
		_place(world, tile, "lamppost",Vector3(side*5.56,0.002,lip),Vector3.ONE*1.18,0,true)
		var garden := -6.8 if side>0 else -25.7
		_place(world,tile,"cloud_blooms",Vector3(side*6.65,0.012,garden),Vector3.ONE*1.16,side*0.28)
		_place(world,tile,"cloud_blooms",Vector3(side*9.19,0.012,garden-2.65),Vector3.ONE*0.91,-side*0.59)
		if posmod(key+int(side),4) == 1:
			_place(world,tile,"ruin_screen",Vector3(side*10.87,0.012,-7.85),Vector3.ONE*1.04,side*0.81,true)
		else:
			_place(world,tile,"mosaic",Vector3(side*7.47,0.012,-10.6),Vector3.ONE*1.10,side*0.24)


func _star_meadow(world: Node3D, tile: Node3D, ground: Brush, key: int, rng: RandomNumberGenerator) -> void:
	var path := MEADOW.lightened(0.085)
	var floor := Brush.new()
	if key == Route.STARS_TILE:
		var mist := Color(path,0.0)
		floor.gradient_strip(-52,52,0,-8.0,0.0,mist,Color(path,0.54))
		floor.gradient_strip(-52,52,-8.0,-22.0,0.0,Color(path,0.54),path)
		floor.rect(-52,-STEP,52,-22.0,0.0,path)
	else:
		floor.rect(-52,-STEP,52,0,0.0,path)
	world.paper_instance(tile,floor.mesh(meadow_paper),Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side: float in [-1,1]:
		var x := side * HALF
		for index in 14:
			var z := -1.3-index*2.4
			if key > Route.STARS_TILE or z < -11.0:
				ground.flat(_diamond(Vector2(x,z),Vector2(0.13,0.34)),0.007,Color("#8398b4"))
	for divider: float in [-1.6,1.6]:
		for index in 12:
			var z := -0.64-index*2.83
			if key > Route.STARS_TILE or z < -11.0:
				ground.rect(divider-0.035,z-0.56,divider+0.035,z,0.008,path.lightened(0.30))
	var tips := Brush.new()
	for index in 645:
		var x := rng.randf_range(-13.0,13.0) if index<558 else rng.randf_range(-28.0,28.0)
		var z := rng.randf_range(-STEP+0.19,-0.19)
		if key == Route.STARS_TILE and z > -8.0 and (index % 3 != 0 or absf(x)>6.7):
			continue
		if absf(x) < 4.6 and absf(absf(x)-1.6)<0.14:
			continue
		var y := rng.randf_range(0.046,0.145)
		var stem := rng.randf_range(-0.075,0.075)
		var radii := rng.randf_range(0.028,0.100)
		var color := Color("#c6daff").lerp(Color("#fff0c9") if index%5==0 else Color("#e8f5ff"),rng.randf_range(0.33,0.90))
		var bud := Vector3(x+stem,y,z-0.025)
		ground.facet(Vector3(x-0.027,0.008,z),bud,Vector3(x+0.027,0.008,z),Color("#8c9ab3"))
		if index%5 == 0 and absf(x)<10.5:
			ground.flat(Brush.oval(Vector2(x,z),Vector2(radii*2.1,radii*1.75),8),0.006,path.lightened(0.17))
		var a := bud+Vector3(-radii,0,0)
		var b := bud+Vector3(radii,0,0)
		var high := bud+Vector3(0,radii*0.90,-radii*0.44)
		var low := bud+Vector3(0,-radii*0.54,radii*0.36)
		tips.facet(a,high,b,color)
		tips.facet(a,b,low,color.darkened(0.11))
	world.paper_instance(tile,tips.mesh(light_paper),Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if key == Route.GATE_TILE:
		var gate: MeshInstance3D = world.paper_instance(tile,mesh_for("gate"),Vector3(0,0,-12.0))
		gate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for side: float in [-1,1]:
			_place(world,tile,"star_lantern",Vector3(side*6.65,0.01,-6),Vector3.ONE*1.8,0.0)


func _star_field(world: Node3D, tile: Node3D, ground: Brush, key: int, rng: RandomNumberGenerator) -> void:
	for side: float in [-1, 1]:
		for index in 35:
			var x := side * rng.randf_range(6.5, 67.0)
			var z := rng.randf_range(-STEP + 0.66, -0.66)
			var radius := rng.randf_range(0.08, 0.24) if index % 6 else rng.randf_range(0.20, 0.46)
			var ink := Color("#8a94b6").lerp(MOON if index % 3 == 0 else Color("#c5d7e4"), rng.randf_range(0.15, 0.56))
			ground.flat(_diamond(Vector2(x,z),Vector2(radius,radius*1.25)), -8.55 + index * 0.001, ink)
		for index in 3:
			var x := side * rng.randf_range(8.8, 32.0)
			var z := -5.0 - index * 10.1 + rng.randf_range(-1.4, 1.4)
			var kind := "satellite" if index == 1 else "spark"
			var scale_value := rng.randf_range(0.33, 0.68)
			_place(world, tile, kind, Vector3(x, rng.randf_range(-1.7, 2.0), z), Vector3.ONE * scale_value, side*0.26)
		for index in 4:
			var x := side * rng.randf_range(13.0, 32.0)
			var z := -1.0 - index * 9.3
			_place(world, tile, "satellite", Vector3(x, rng.randf_range(3.8, 7.8), z), Vector3.ONE * rng.randf_range(0.12, 0.24), side*0.16)
		var lamp_z := (-19.0 if key == Route.STARS_TILE else -10.4) - 12.1 * int(side > 0)
		_place(world, tile, "star_lantern", Vector3(side*5.37, 0.0, lamp_z), Vector3.ONE * 0.91, side*0.06)
		for cluster in 3:
			var x: float = side*(7.2+cluster*1.74)
			var z := -12.5 - cluster*6.1 + (3.5*side if key > Route.STARS_TILE else 0.0)
			_place(world,tile,"moonflowers",Vector3(x,0.01,z),Vector3.ONE*(0.86+cluster*0.14),side*0.29)
		if key != Route.GATE_TILE and posmod(key+int(side),5) == 2:
			_place(world,tile,"armillary",Vector3(side*13.37,0,-26.0),Vector3.ONE*1.15,side*0.34)
	match posmod(key - Route.STARS_TILE, 7):
		0:
			_place(world, tile, "moon", Vector3(13.6, 2.7, -32.8), Vector3.ONE * 1.40, -0.16)
			_place(world, tile, "constellation", Vector3(-14.3, 3.0, -30.0), Vector3.ONE * 0.80, 0.16)
		2:
			_place(world, tile, "planet", Vector3(-15.6, 0.8, -30.3), Vector3.ONE * 1.27, 0.16)
		4:
			_place(world, tile, "constellation", Vector3(17.8,-0.56,-16.0), Vector3.ONE * 1.10, -0.23)
		6:
			_place(world, tile, "constellation", Vector3(-18.2,1.2,-24.3), Vector3(-1.27,1.27,1.27), 0.16)


func _place(world: Node3D, tile: Node3D, kind: String, point: Vector3, dimensions: Vector3,
		yaw: float, shadow: bool = false) -> void:
	var node: MeshInstance3D = world.paper_instance(tile, mesh_for(kind), point, dimensions, yaw)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func mesh_for(kind: String) -> ArrayMesh:
	if meshes.has(kind):
		return meshes[kind]
	var art := Brush.new()
	match kind:
		"island", "stepped_island": _island(art, kind == "stepped_island")
		"arch", "broken_arch": _arch(art, kind == "broken_arch")
		"pillar": _pillar(art)
		"shrine": _shrine(art)
		"lamppost", "star_lantern": _beacon(art, kind == "star_lantern")
		"fallen_column": _fallen_column(art)
		"rubble": _rubble(art)
		"starstone": _obstacle_planet(art)
		"star_beam": _star_beam(art)
		"stardust": _stardust(art)
		"satellite", "spark": _spark(art, kind == "satellite")
		"moon": _moon(art)
		"planet": _planet(art)
		"constellation": _constellation(art)
		"climb_cloud": _climb_cloud(art)
		"cloud_blooms": _cloud_blooms(art)
		"ruin_screen": _ruin_screen(art)
		"mosaic": _mosaic(art)
		"moonflowers": _moonflowers(art)
		"armillary": _armillary(art)
		"gate": _gate(art)
	var mesh := art.mesh(light_paper if kind == "gate" else material)
	meshes[kind] = mesh
	return mesh

func _cloud_blooms(art: Brush) -> void:
	for index in 5:
		var x := -0.74+index*0.36
		var y := 0.32+sin(index*1.14)*0.18
		var d := sin(index*1.86)*0.13
		art.laminate(Brush.outline([x-0.06,0,x-0.31,y*0.46,x-0.13,y*0.43,x-0.012,y*0.68,x+0.04,y+0.10,
			x+0.10,y*0.62,x+0.29,y*0.72,x+0.16,y*0.31,x+0.10,0]),0.05+d,0.075,VERDIGRIS)
		art.laminate(Brush.oval(Vector2(x+0.05,y+0.09),Vector2(0.125,0.092),7),
			0.09+d,0.055,BRONZE.lerp(MOON,float(index%3)*0.18))
		art.laminate(Brush.oval(Vector2(x+0.04,y+0.09),Vector2(0.042,0.037),7),0.111+d,0.031,Color("#e5cfa5"))

func _ruin_screen(art: Brush) -> void:
	var plaster := LIMESTONE.lerp(VERDIGRIS,0.28)
	for i in 3:
		art.box(Vector3(0,0.10+i*0.12,i*0.13),Vector3(2.98-0.46*i,0.18,1.54-0.24*i),MORTAR.lightened(0.09+0.10*i))
	for x: float in [-0.93,0.92]:
		_column(art,Vector3(x,0.32,0.10),2.37,0.43)
	art.card(Brush.outline([-1.34,2.35,-1.33,2.72,-0.81,2.82,-0.29,2.68,0.30,2.91,1.19,2.81,1.31,2.35]),
		0.42,0.64,plaster,MORTAR)
	art.laminate(Brush.outline([-1.22,2.45,-0.79,2.51,0.93,2.52,1.14,2.60,1.15,2.47,-1.22,2.39]),
		0.451,0.051,VERDIGRIS)
	for index in 4:
		art.laminate(_diamond(Vector2(-0.68+0.46*index,2.62),Vector2(0.067,0.091)),0.467,0.040,BRONZE)
	art.card(Brush.outline([-0.61,0.40,-0.59,1.57,-0.38,1.74,-0.15,1.54,0.07,1.70,0.29,1.47,0.59,1.51,0.59,0.40]),
		0.36,0.45,plaster,MORTAR)
	for x: float in [-0.36,0.0,0.36]:
		art.laminate(_diamond(Vector2(x,1.07),Vector2(0.082,0.16)),0.39,0.052,BRONZE)

func _mosaic(art: Brush) -> void:
	art.flat(Brush.oval(Vector2.ZERO,Vector2(1.19,1.48),12),0.004,MORTAR)
	art.flat(Brush.oval(Vector2.ZERO,Vector2(1.04,1.30),12),0.008,LIMESTONE)
	for i in 8:
		var point := Vector2(0.82,0).rotated(TAU*i/8.0)
		point.y *= 1.26
		art.flat(_diamond(point,Vector2(0.17,0.21)),0.012,BRONZE if i%2==0 else VERDIGRIS)
	art.flat(_star(Vector2.ZERO,0.60,4,0.53),0.014,VERDIGRIS)
	art.flat(_diamond(Vector2.ZERO,Vector2(0.19,0.24)),0.017,MOON)

func _moonflowers(art: Brush) -> void:
	for i in 5:
		var x := -0.60+0.29*i
		var z := cos(i*1.87)*0.24
		var y := 0.38+sin(i*1.55)*0.21
		var tint := Color("#748bb0").lerp(Color("#a398be"),float(i%3)*0.21)
		art.laminate(Brush.outline([x-0.052,0,x-0.21,y*0.44,x-0.066,y*0.34,x+0.02,y+0.02,
			x+0.075,y*0.76,x+0.20,y*0.67,x+0.10,y*0.43,x+0.04,0]),z+0.062,0.081,tint)
		var at := Vector2(x+0.035,y+0.042)
		art.laminate(_star(at,0.157+float(i%2)*0.035,5,0.55),z+0.092,0.070,MOON.lerp(Color("#c9d8ec"),0.34+float(i%3)*0.19))
		art.laminate(Brush.oval(at,Vector2(0.048,0.043),8),z+0.134,0.049,Color("#eee8cc"))

func _armillary(art: Brush) -> void:
	var stand := TWILIGHT.lightened(0.19)
	var ring := Color("#c2a482")
	art.box(Vector3(0,0.13,0),Vector3(1.24,0.27,1.11),stand)
	art.box(Vector3(0,0.63,0),Vector3(0.39,0.82,0.40),stand.lightened(0.15))
	art.box(Vector3(0,1.07,0),Vector3(0.70,0.15,0.57),ring.darkened(0.14))
	for angle: float in [0.20,1.34]:
		art.transform = Transform3D(Basis(Vector3.UP,angle),Vector3(0,2.17,0))
		for half in 2:
			var track := _ring_arc(half*PI,(half+1)*PI,0.49)
			for index in track.size():
				track[index] *= Vector2(0.39,0.79)
			art.card(track,0.062,0.13,ring,ring.darkened(0.24))
	art.transform = Transform3D.IDENTITY
	art.laminate(_star(Vector2(0,2.17),0.48,4,0.45),0.103,0.13,MOON)
	art.laminate(_diamond(Vector2(0,2.17),Vector2(0.11,0.21)),0.143,0.071,Color("#e9d5a2"))


func _island(art: Brush, stepped: bool) -> void:
	var top := _scallops(Vector2.ZERO, Vector2(2.96, 2.13) if stepped else Vector2(2.80, 2.36), 4 if stepped else 1)
	art.flat(top, 0, Color("#a7b5a5"))
	art.flat(_scallops(Vector2(-0.30, 0.0), Vector2(2.17, 1.85), 3), 0.009, Color("#c7c3a8"))
	art.flat(_scallops(Vector2(0.32, 0.60), Vector2(1.40, 0.68), 7), 0.015, Color("#879c96"))
	for index in top.size():
		var next := (index + 1) % top.size()
		var a := Vector3(top[index].x, 0, top[index].y)
		var b := Vector3(top[next].x, 0, top[next].y)
		var low_a := a * 0.66 + Vector3(0.13,-0.69-0.10*cos(index*1.8),0)
		var low_b := b * 0.66 + Vector3(0.13,-0.69-0.10*cos(next*1.8),0)
		var tip := Vector3(-0.84,-1.94,0.25) if stepped else Vector3(0.34,-2.39,-0.18)
		var stone := MORTAR.lerp(VERDIGRIS, float(index%3) * 0.18)
		art.facet(a, low_b, b, LIMESTONE.darkened(0.12+float(index%3)*0.08))
		art.facet(a, low_a, low_b, stone.lightened(0.10))
		art.facet(low_a, tip, low_b, stone)


func _column(art: Brush, at: Vector3, height: float, width: float) -> void:
	art.box(at + Vector3(0,0.12,0), Vector3(width*1.45,0.24,width*1.40), MORTAR)
	art.box(at + Vector3(0,0.32,0), Vector3(width*1.27,0.20,width*1.21), LIMESTONE)
	for segment in 3:
		var shaft := (height-0.64)/3.0
		var y := 0.42 + (segment+0.5)*shaft
		art.box(at + Vector3(0,y,0), Vector3(width,shaft-0.025,width*0.90), LIMESTONE.lerp(MORTAR, float(segment%2)*0.20))
		for flute: float in [-0.24, 0.0, 0.24]:
			art.box(at + Vector3(width*flute,y,width*0.458), Vector3(width*0.047,shaft*0.80,0.02), LIMESTONE.darkened(0.18))
	art.box(at + Vector3(0,height-0.145,0), Vector3(width*1.15,0.16,width*1.12), VERDIGRIS)
	art.box(at + Vector3(0,height-0.041,0), Vector3(width*1.29,0.10,width*1.19), LIMESTONE.lightened(0.15))


func _arch(art: Brush, broken: bool) -> void:
	for side: float in [-1, 1]:
		_column(art, Vector3(side*1.29,0,0), 1.35 if broken and side == 1 else 2.52, 0.53)
	# Wedge-shaped cards follow the real open span.
	for piece in range(6 if broken else 0, 11):
		var a := PI * piece / 11.0 + 0.013
		var b := PI * (piece+1) / 11.0 - 0.013
		var aa := Vector2(cos(a),sin(a))
		var bb := Vector2(cos(b),sin(b))
		var center := Vector2(0,2.31)
		var cap := 1.61 if piece != 5 else 1.72
		art.card(PackedVector2Array([center+aa*1.00,center+aa*cap,center+bb*cap,center+bb*1.00]),
			0.29,0.58,LIMESTONE.lightened(float(piece%3)*0.09),MORTAR)
	if not broken:
		var emblem := _diamond(Vector2(0,3.66),Vector2(0.14,0.23))
		art.laminate(emblem,0.32,0.054,BRONZE)


func _pillar(art: Brush) -> void:
	_column(art, Vector3.ZERO, 2.73, 0.73)
	art.laminate(Brush.outline([-0.36,2.69,-0.32,3.07,-0.07,2.97,0.13,3.13,0.35,2.86,0.32,2.70]),0.31,0.57,LIMESTONE)


func _shrine(art: Brush) -> void:
	for layer in 3:
		art.box(Vector3(0,0.09+layer*0.17,0),Vector3(3.14-layer*0.33,0.17,2.30-layer*0.25),LIMESTONE.lerp(MORTAR,float(2-layer)*0.15))
	for x: float in [-1.08, 1.08]:
		for z: float in [-0.63, 0.63]:
			_column(art, Vector3(x,0.47,z), 2.40, 0.37)
	art.box(Vector3(0,2.94,0),Vector3(2.92,0.29,1.90),VERDIGRIS)
	art.card(Brush.outline([-1.49,3.04,0.12,3.73,1.47,3.04]),0.96,1.91,LIMESTONE,MORTAR)
	art.laminate(Brush.outline([-1.18,3.10,0.12,3.59,1.16,3.10]),0.981,0.048,VERDIGRIS)
	art.laminate(_diamond(Vector2(0.12,3.32),Vector2(0.13,0.145)),0.998,0.061,BRONZE)


func _beacon(art: Brush, stars: bool) -> void:
	var ink := Color("#8795b5") if stars else LIMESTONE
	art.box(Vector3(0,0.10,0),Vector3(0.59,0.21,0.57),ink.darkened(0.18))
	art.box(Vector3(0,0.52,0),Vector3(0.33,0.72,0.31),ink)
	art.box(Vector3(0,0.92,0),Vector3(0.51,0.14,0.50),BRONZE)
	for angle: float in [0,PI*0.5]:
		art.transform = Transform3D(Basis(Vector3.UP,angle),Vector3.ZERO)
		art.laminate(_star(Vector2(0,1.28),0.35,4,0.45),0.069,0.11,MOON)
	art.transform = Transform3D.IDENTITY


func _fallen_column(art: Brush) -> void:
	art.transform = Transform3D(Basis(Vector3.BACK, -PI*0.5), Vector3(-2.17,0.49,0))
	_column(art, Vector3.ZERO, 3.22, 0.77)
	art.transform = Transform3D.IDENTITY
	art.card(Brush.outline([0.69,0.10,0.64,0.46,0.93,0.87,1.69,0.91,2.33,0.60,2.43,0.26,1.81,0.12]),
		0.40,0.65,LIMESTONE,MORTAR)
	art.laminate(Brush.outline([1.12,0.69,1.37,0.49,2.21,0.40,2.14,0.59,1.48,0.58,1.28,0.81]),0.43,0.05,VERDIGRIS)


func _rubble(art: Brush) -> void:
	art.box(Vector3(-0.38,0.13,0.01),Vector3(1.04,0.26,0.66),MORTAR)
	art.box(Vector3(0.50,0.22,-0.14),Vector3(0.69,0.44,0.55),LIMESTONE)
	art.card(Brush.outline([-0.94,0.23,-0.72,0.55,-0.31,0.70,-0.08,0.94,0.62,0.76,0.88,0.34,0.55,0.24]),
		0.36,0.60,LIMESTONE,MORTAR)
	art.laminate(Brush.outline([-0.62,0.40,-0.20,0.62,0.39,0.72,0.66,0.49,0.39,0.43,0.06,0.52]),0.385,0.05,VERDIGRIS)


func _spark(art: Brush, diamond: bool) -> void:
	var ink := Color("#b7c5dd") if diamond else MOON
	art.card(_star(Vector2.ZERO,1.10,4,0.44 if diamond else 0.38),0.08,0.16,ink,ink.darkened(0.28))
	art.laminate(_diamond(Vector2.ZERO,Vector2(0.30,0.58)),0.11,0.045,ink.lightened(0.34))


func _obstacle_planet(art: Brush) -> void:
	var ink := Color("#d29a93")
	var orbit := Color("#f1cc93")
	art.card(_ring_arc(0,PI,-0.27),0.16,0.24,orbit.darkened(0.21),NIGHT)
	art.card(Brush.oval(Vector2.ZERO,Vector2(2.12,2.04),24),0.48,0.96,ink,TWILIGHT)
	art.laminate(Brush.outline([-1.94,-0.14,-0.95,0.19,0.36,0.33,1.95,0.61,1.62,1.23,0.55,1.07,-0.86,0.89,-2.02,0.37]),
		0.51,0.065,ink.lightened(0.36))
	art.card(_ring_arc(PI,TAU,-0.27),0.64,0.14,orbit,NIGHT)


func _star_beam(art: Brush) -> void:
	art.box(Vector3(0,0.14,-0.09),Vector3(4.62,0.22,0.33),TWILIGHT)
	for index in 5:
		var x := -1.87+index*0.93
		var y := 0.46+0.14*cos(index*1.84)
		art.card(_star(Vector2(x,y),0.54,4,0.52),0.20,0.42,Color("#b7bad7"),TWILIGHT)
		art.laminate(_diamond(Vector2(x,y),Vector2(0.19,0.23)),0.24,0.073,MOON)


func _stardust(art: Brush) -> void:
	for x: float in [-0.68,0.11,0.76]:
		var y := 0.23 + 0.34 * (1.0-absf(x))
		art.box(Vector3(x,0.10,0),Vector3(0.59,0.20,0.58),TWILIGHT)
		art.laminate(_star(Vector2(x,y),0.30+0.18*(1.0-absf(x)),4,0.47),0.24,0.26,Color("#d4b882"))


func _moon(art: Brush) -> void:
	const RADIUS := 2.62
	var crescent := PackedVector2Array()
	for index in 25:
		var angle := lerpf(PI*0.5,PI*1.5,index/24.0)
		crescent.append(Vector2(cos(angle),sin(angle))*RADIUS)
	for index in range(1,24):
		var angle := lerpf(PI*1.5,PI*0.5,index/24.0)
		crescent.append(Vector2(cos(angle)*0.51,sin(angle))*RADIUS)
	art.card(crescent,0.13,0.22,MOON,Color("#a78562"))
	art.laminate(Brush.oval(Vector2(-1.99,0.36),Vector2(0.28,0.20),10),0.158,0.063,MOON.darkened(0.18))
	art.laminate(Brush.oval(Vector2(-1.82,-0.89),Vector2(0.22,0.16),10),0.158,0.063,MOON.darkened(0.12))
	art.laminate(_star(Vector2(0.71,0.42),0.45,4,0.37),0.127,0.16,Color("#d9e2e4"))


func _gate(art: Brush) -> void:
	var frame := Brush.outline([-7.22,0,-7.22,7.35,-6.73,9.90,-5.09,11.71,-2.72,12.65,0,13.90,
		2.72,12.65,5.09,11.71,6.73,9.90,7.22,7.35,7.22,0])
	var lining := Brush.outline([-6.55,0,-6.55,7.35,-6.04,9.70,-4.39,11.27,-2.01,12.19,0,13.05,
		2.01,12.19,4.39,11.27,6.04,9.70,6.55,7.35,6.55,0])
	var light := Brush.outline([-5.94,0,-5.94,7.37,-5.35,9.53,-3.83,10.84,-1.68,11.67,0,12.45,
		1.68,11.67,3.83,10.84,5.35,9.53,5.94,7.37,5.94,0])
	art.card(frame,0.30,0.62,Color("#a6abc7"),Color("#76789b"))
	art.card(lining,0.37,0.20,Color("#e7e6f0"),Color("#b9c0dc"))
	art.card(light,0.425,0.17,Color("#fffdf6"),Color("#e6e7f7"))
	for side: float in [-1,1]:
		var x := side*6.81
		art.box(Vector3(x,0.36,0.22),Vector3(1.9,0.74,1.27),Color("#a2aac5"))
		for y: float in [1.54,3.84,6.14]:
			art.laminate(_diamond(Vector2(x,y),Vector2(0.15,0.33)),0.443,0.063,Color("#f9e5ba"))
	art.laminate(_star(Vector2(0,13.15),0.69,4,0.44),0.48,0.11,Color("#fff5cf"))


func _planet(art: Brush) -> void:
	var band := Color("#d1ac76")
	var angle := -0.32
	var core := Color("#a6b6d9")
	art.card(_ring_arc(0.0, PI, angle),0.16,0.14,band.darkened(0.16),MORTAR)
	art.card(Brush.oval(Vector2.ZERO,Vector2(2.32,2.24),26),0.34,0.38,core,TWILIGHT)
	art.laminate(Brush.outline([-2.20,-0.57,-0.83,-0.06,0.66,0.25,2.25,0.59,1.94,1.19,0.56,0.78,-1.13,0.59,-2.21,0.20]),
		0.374,0.050,Color("#c5c0d3"))
	art.laminate(Brush.outline([-1.79,-1.17,0.38,-0.72,2.17,-0.42,2.03,-0.86,0.33,-1.22,-1.25,-1.68]),0.386,0.063,TWILIGHT.lightened(0.22))
	art.card(_ring_arc(PI, TAU, angle),0.49,0.14,band,MORTAR)


func _ring_arc(start: float, end: float, tilt: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in 19:
		var a := lerpf(start,end,index/18.0)
		points.append(Vector2(cos(a)*3.66,sin(a)*1.09).rotated(tilt))
	for index in range(18,-1,-1):
		var a := lerpf(start,end,index/18.0)
		points.append(Vector2(cos(a)*3.22,sin(a)*0.82).rotated(tilt))
	return points


func _constellation(art: Brush) -> void:
	var vertices := [Vector2(-2.7,-1.1),Vector2(-1.50,0.36),Vector2(-0.26,0.75),Vector2(0.57,2.0),
		Vector2(1.20,0.30),Vector2(2.53,-0.40),Vector2(0.40,-0.64)]
	for link: Vector2i in [Vector2i(0,1),Vector2i(1,2),Vector2i(2,3),Vector2i(3,4),Vector2i(4,5),Vector2i(4,6),Vector2i(6,2)]:
		art.line(vertices[link.x],vertices[link.y],0.09,0.0,Color("#b2b0cb"))
	for index in vertices.size():
		art.laminate(_star(vertices[index],0.30 if index % 2 == 0 else 0.24,4,0.40),0.067,0.09,MOON)


func _scallops(center: Vector2, radii: Vector2, motif: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in 22:
		var angle := TAU*index/22.0
		var ripple := 0.91 + sin(angle*5.0+motif*1.13)*0.08 + cos(angle*3.0+motif*0.64)*0.12
		points.append(center + Vector2(cos(angle),sin(angle)) * radii * ripple)
	return points


func _diamond(center: Vector2, radii: Vector2) -> PackedVector2Array:
	return PackedVector2Array([center+Vector2(0,-radii.y),center+Vector2(radii.x,0),
		center+Vector2(0,radii.y),center+Vector2(-radii.x,0)])


func _star(center: Vector2, radius: float, rays: int, inner: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in rays*2:
		var a := TAU*index/(rays*2.0) + PI*0.5
		var reach := radius if index%2 == 0 else radius*inner
		points.append(center + Vector2(cos(a),sin(a))*reach)
	return points
