extends RefCounted

const Brush = preload("res://game/paper_brush.gd")
const DEEP := Color("#224a42")
const FIR := Color("#38685a")
const MOSS := Color("#6b8e64")
const LIME := Color("#a5ab68")
const GOLD := Color("#dca654")
const RUST := Color("#ac543a")
const CREAM := Color("#f4d9a1")
const BARK := Color("#85573d")
const INK := Color("#352b27")

var material: ShaderMaterial
var meshes: Dictionary = {}


func _init() -> void:
	material = ShaderMaterial.new()
	material.shader = preload("res://game/paper.gdshader")


func plant_mesh(kind: String, variant: int) -> ArrayMesh:
	var key := "%s%d" % [kind, variant]
	if meshes.has(key):
		return meshes[key]
	var brush := Brush.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1273 + variant * 619
	match kind:
		"fir":
			_fir_plane(brush, rng, variant)
			brush.transform = Transform3D(Basis(Vector3.UP, PI / 2.0).scaled_local(Vector3(0.84, 0.89, 1)), Vector3.ZERO)
			_fir_plane(brush, rng, variant, false)
		"maple":
			_maple_plane(brush, rng, variant)
			brush.transform = Transform3D(Basis(Vector3.UP, PI / 2.0).scaled(Vector3(0.89, 0.97, 1)), Vector3.ZERO)
			_maple_plane(brush, rng, variant)
		"fern":
			_fern(brush, variant)
		"fungi":
			_fungi(brush, variant)
		"bloom":
			_bloom(brush, variant)
		"stone":
			_stone(brush, variant, false)
		"hazard":
			_stone(brush, variant, true)
		"log":
			_log(brush)
		"coin":
			_coin(brush)
		"lantern":
			_lantern(brush)
		"cabin":
			_cabin(brush)
		"flag":
			_flag(brush, variant)
	meshes[key] = brush.mesh(material)
	return meshes[key]


func _on_both(brush: Brush, points: PackedVector2Array, ink: Color, front: float = 0.096, back: float = -0.097) -> void:
	brush.face(points, front, ink)
	brush.face(points, back, ink.darkened(0.055), true)


func _fir_plane(brush: Brush, rng: RandomNumberGenerator, variant: int, crown: bool = true) -> void:
	var shades := [FIR, Color("#428276"), Color("#526f50"), Color("#346555")]
	var tone: Color = shades[variant % shades.size()]
	var bark := Brush.outline([-0.20,0, 0.21,0, 0.10,3.08, -0.08,3.12])
	brush.card(bark, 0.061, 0.125, BARK, INK)
	_on_both(brush, Brush.outline([-0.145,0.07, -0.054,0.13, -0.04,2.65, -0.09,2.53]), CREAM.darkened(0.22))
	for layer in (5 if crown else 4):
		var height := 1.0 + layer * 0.66
		var width := (2.30 - layer * 0.32) * rng.randf_range(0.93, 1.07)
		var rise := 1.56 - layer * 0.087
		var tip := rng.randf_range(-0.09, 0.09)
		var outline := Brush.outline([
			-width * 0.55,height + 0.04, -width * 0.33,height + 0.54,
			tip,height + rise, width * 0.31,height + 0.55, width * 0.53,height + 0.10,
			width * 0.43,height - 0.08, width * 0.19,height + 0.01, width * 0.11,height - 0.13,
			-width * 0.12,height - 0.075, -width * 0.35,height - 0.14,
		])
		var depth := 0.046 + layer * 0.009
		var layer_ink: Color = tone.lightened(layer * 0.045)
		brush.card(outline, depth, depth * 2.0, layer_ink.darkened(0.13), DEEP,
			height + 0.59 if layer == 4 else INF, height + rise)
		var inset := Transform2D(0, Vector2(0.91, 0.91), 0, Vector2(0.0, height * 0.09 + 0.025))
		if layer == 4:
			brush.face(inset * outline, depth + 0.003, layer_ink, false, height + 0.56, height + rise, 0.003)
			brush.face(inset * outline, -depth - 0.003, layer_ink.darkened(0.055), true, height + 0.56, height + rise, -0.003)
		else:
			_on_both(brush, inset * outline, layer_ink, depth + 0.003, -depth - 0.003)
		for twig in (2 if layer == 4 else 3):
			var y := height + 0.20 + 0.23 * twig
			var spread := width * (0.32 - twig * 0.067)
			for side in [-1, 1]:
				var branch := Brush.outline([0,y - 0.14, spread * side,y, (spread * 0.73) * side,y - 0.14, 0,y - 0.21])
				var motif := layer_ink.lerp(LIME, 0.56 if side == -1 else 0.30)
				_on_both(brush, branch, motif, depth + 0.008, -depth - 0.008)


func _maple_plane(brush: Brush, rng: RandomNumberGenerator, variant: int) -> void:
	var options := [GOLD, Color("#c77646"), Color("#b5aa5e"), Color("#aa5b43")]
	var tint: Color = options[variant % options.size()]
	brush.card(Brush.outline([-0.23,0, 0.27,0, 0.13,3.65, -0.1,3.55]), 0.09, 0.18, BARK, INK)
	var silhouettes := [
		Brush.outline([-1.63,1.5,-2.12,2.0,-1.78,2.67,-2.01,3.12,-1.43,3.42,-1.41,3.95,-0.81,3.86,-0.45,4.53,0.15,4.7,0.57,4.2,1.21,4.31,1.41,3.73,1.97,3.45,1.81,2.9,2.07,2.54,1.79,2.08,1.26,1.64,0.67,1.69,0.18,1.38,-0.36,1.76,-0.96,1.4]),
		Brush.outline([-1.48,1.8,-1.71,2.23,-1.45,2.74,-1.52,3.21,-1.08,3.51,-0.82,3.93,-0.31,3.92,0.08,4.41,0.55,3.91,1.06,4.02,1.2,3.50,1.58,3.24,1.52,2.72,1.68,2.27,1.21,1.84,0.57,1.99,0.07,1.68,-0.51,1.9,-0.98,1.65]),
	]
	brush.card(silhouettes[0], 0.067, 0.134, tint.darkened(0.19), RUST.darkened(0.3))
	brush.card(silhouettes[1], 0.111, 0.222, tint, tint.darkened(0.21))
	for back in [false, true]:
		var z := -0.118 if back else 0.118
		brush.line(Vector2(0,0.3), Vector2(-0.03,3.92), 0.15, z, BARK.darkened(0.11), back)
		for side in [-1, 1]:
			for tier in 3:
				var base := Vector2(0.02, 1.88 + 0.48 * tier)
				var end := Vector2(side * (1.25 - 0.22 * tier), base.y + 0.52)
				brush.line(base, end, 0.085, z, BARK.darkened(0.11), back)
				for dot in 3:
					var center := base.lerp(end, 0.35 + 0.31 * dot)
					center.y += 0.26 + rng.randf_range(-0.10, 0.16)
					var leaf := Brush.oval(center, Vector2(0.20, 0.11), 7)
					var ink := tint.lerp(CREAM if dot != 2 else RUST, 0.55)
					brush.face(leaf, z, ink, back)
		for seam in 3:
			var motif := Brush.oval(Vector2(-0.44 + 0.39 * seam, 3.61 + (seam % 2) * 0.34), Vector2(0.17, 0.10), 6)
			brush.face(motif, z, CREAM.lerp(tint, 0.42), back)


func _fern(brush: Brush, variant: int) -> void:
	var tone := ([MOSS, LIME, FIR, Color("#568575")][variant % 4]) as Color
	for stalk in range(-2, 3):
		var x := stalk * 0.45
		var y := 1.04 - absf(stalk) * 0.19
		var depth := 0.06 + stalk * 0.023
		var base := Vector2(stalk * 0.055, 0)
		var tip := Vector2(x, y)
		var side := (tip - base).orthogonal().normalized() * 0.12
		var leaf := PackedVector2Array([
			base + side * 0.26, base.lerp(tip, 0.32) + side, base.lerp(tip, 0.66) + side * 1.04,
			tip, base.lerp(tip, 0.62) - side * 0.80, base.lerp(tip, 0.30) - side * 0.65, base - side * 0.23,
		])
		brush.card(leaf, depth, 0.045, tone.lightened(0.065 * (stalk + 2)), DEEP)
		brush.line(Vector2(stalk * 0.05,0.06), Vector2(x,y * 0.79), 0.036, depth + 0.003, CREAM.lerp(tone, 0.48))


func _fungi(brush: Brush, variant: int) -> void:
	for index in 3:
		var x := (index - 1) * 0.50
		var y := 0.7 + (0.39 if index == 1 else 0.0)
		var width := y * 0.55
		var z := 0.05 - index * 0.09
		brush.card(Brush.outline([x-0.1,0,x+0.12,0,x+0.11,y-0.09,x-0.10,y-0.12]), z, 0.08, CREAM, BARK)
		var canopy := Brush.outline([x-width,y-0.11,x-width*0.72,y+0.19,x-width*0.1,y+0.29,x+width*0.52,y+0.24,x+width,y-0.04,x+width*0.75,y-0.14,x-width*0.55,y-0.21])
		brush.card(canopy, z + 0.037, 0.09, RUST.lightened(variant * 0.08), RUST.darkened(0.47))
		for dot in 3:
			_on_both(brush, Brush.oval(Vector2(x + (dot - 1) * width * 0.43, y + 0.02 + (dot % 2) * 0.09), Vector2(width * 0.13, 0.052), 6), CREAM, z + 0.041, z - 0.059)


func _bloom(brush: Brush, variant: int) -> void:
	for index in 4:
		var x := (index - 1.5) * 0.29
		var y := 0.48 + (index % 3) * 0.17
		brush.line(Vector2(x * 0.4,0.02), Vector2(x,y), 0.05, 0.04, FIR)
		var color := CREAM if variant % 2 == 0 else GOLD
		for petal in 5:
			var angle := petal * TAU / 5.0
			brush.laminate(Brush.oval(Vector2(x,y) + Vector2(cos(angle), sin(angle)) * 0.10, Vector2(0.09,0.09), 7), 0.08, 0.026, color)
		brush.laminate(Brush.oval(Vector2(x,y), Vector2(0.062,0.06), 8), 0.09, 0.033, RUST if variant % 2 else GOLD)


func _stone(brush: Brush, variant: int, hazard: bool) -> void:
	var color := Color("#a07869") if hazard else Color("#71807a")
	color = color.lightened(0.07 * (variant % 4))
	for i in 3:
		var scale_x := 1.0 - i * 0.13
		var scale_y := 1.0 - absf(i - 1) * 0.11
		var shape := Brush.outline([-1.13,0, -1.04,0.46, -0.61,1.02, 0.05,1.25, 0.73,1.06, 1.09,0.49, 1.23,0])
		shape = Transform2D(0, Vector2(scale_x, scale_y), 0, Vector2(-i * 0.025, 0)) * shape
		brush.card(shape, -0.52 + i * 0.38, 0.44, color.lightened(i * 0.07), color.darkened(0.42))
		if i == 2:
			var top := Brush.outline([-0.65,0.54,-0.41,0.92,0.03,1.06,0.55,0.86,0.68,0.61,0.17,0.65,-0.13,0.50])
			brush.face(top, 0.246, CREAM.lerp(color, 0.56))
			brush.face(Brush.outline([-0.9,0.09,-0.59,0.51,-0.29,0.41,-0.42,0.15,0.25,0.18,0.42,0.07]), 0.248, MOSS if not hazard else RUST.darkened(0.12))


func _log(brush: Brush) -> void:
	var ring := Brush.outline([-0.48,0,-0.63,0.38,-0.4,0.88,0.12,0.97,0.54,0.72,0.65,0.36,0.42,0])
	brush.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	brush.card(ring, 1.21, 2.42, BARK, RUST.darkened(0.06))
	for side in [-1, 1]:
		var depth: float = 1.216 * side
		brush.face(Brush.oval(Vector2(0.0,0.46), Vector2(0.43,0.39), 10), depth, CREAM.darkened(0.14), side == -1)
		brush.face(Brush.oval(Vector2(0.04,0.45), Vector2(0.30,0.27), 9), depth * 1.004, BARK.lightened(0.27), side == -1)
		brush.face(Brush.oval(Vector2(0.04,0.43), Vector2(0.21,0.19), 9), depth * 1.008, CREAM.darkened(0.14), side == -1)
		brush.face(Brush.oval(Vector2(0.08,0.42), Vector2(0.085,0.075), 7), depth * 1.012, BARK, side == -1)
	brush.transform = Transform3D.IDENTITY
	brush.card(Brush.outline([-1.08,0.68,-0.73,0.87,-0.40,0.83,-0.08,0.98,0.26,0.89,0.62,0.93,0.9,0.77,0.73,0.65,0.3,0.68,-0.19,0.61,-0.7,0.68]), 0.48, 0.15, MOSS, DEEP)
	brush.line(Vector2(-1.00,0.49), Vector2(0.98,0.45), 0.08, 0.60, INK.lerp(RUST, 0.53))


func _coin(brush: Brush) -> void:
	brush.card(Brush.oval(Vector2.ZERO, Vector2(0.39,0.39), 14), 0.06, 0.12, GOLD, BARK)
	brush.card(Brush.oval(Vector2.ZERO, Vector2(0.32,0.32), 14), 0.073, 0.146, CREAM, BARK.lightened(0.22))
	brush.card(Brush.oval(Vector2.ZERO, Vector2(0.248,0.248), 14), 0.085, 0.17, GOLD, BARK)
	_on_both(brush, Brush.outline([0,0.19,0.056,0.052,0.156,0,0.049,-0.055,0,-0.18,-0.048,-0.055,-0.158,0,-0.06,0.05]), CREAM, 0.092, -0.092)


func _lantern(brush: Brush) -> void:
	brush.box(Vector3(0,0.72,0), Vector3(0.17,1.44,0.17), BARK)
	brush.box(Vector3(0,0.12,0), Vector3(0.32,0.24,0.29), RUST.darkened(0.16))
	brush.box(Vector3(0,1.57,0), Vector3(0.40,0.45,0.39), DEEP)
	brush.box(Vector3(0,1.57,0), Vector3(0.27,0.29,0.40), GOLD.lightened(0.32))
	brush.box(Vector3(0,1.57,0), Vector3(0.401,0.29,0.24), GOLD.lightened(0.22))
	brush.box(Vector3(0,1.79,0), Vector3(0.50,0.09,0.50), DEEP)
	brush.box(Vector3(0,1.90,0), Vector3(0.30,0.16,0.30), DEEP)


func _cabin(brush: Brush) -> void:
	var depth := 1.9
	brush.box(Vector3(0,1.09,0), Vector3(3.25,2.18,depth * 2), BARK.lightened(0.20))
	brush.card(Brush.outline([-1.64,2.15,0.0,3.55,1.64,2.15]), depth, depth * 2, CREAM.darkened(0.18), BARK)
	var ridge := Vector2(0,3.62)
	var roof_depth := depth * 2.31
	for side in [-1, 1]:
		var eave := Vector2(1.92 * side,1.982)
		var beam := (eave - ridge) if side == 1 else (ridge - eave)
		var center := (ridge + eave) * 0.5
		brush.transform = Transform3D(Basis(Vector3.BACK,beam.angle()), Vector3(center.x,center.y,0))
		brush.box(Vector3(0,-0.093,0), Vector3(beam.length(),0.20,roof_depth), RUST.darkened(0.12))
		for course in 4:
			var pitch := beam.length() / 4.0
			var x := float(side) * ((course + 0.5) * pitch - beam.length() / 2.0)
			brush.box(Vector3(x,0.021,0), Vector3(pitch - 0.028,0.030,roof_depth + 0.016), RUST.lightened(0.045 * (3 - course)))
	brush.transform = Transform3D.IDENTITY
	var cap := Brush.outline([-0.24,3.445, 0,3.655, 0.24,3.445, 0.205,3.403, 0,3.577, -0.205,3.403])
	brush.card(cap, roof_depth * 0.5 + 0.030, roof_depth + 0.060, RUST.lightened(0.20), BARK)
	var door := Brush.outline([-0.44,0,-0.44,1.43,-0.18,1.61,0.21,1.61,0.46,1.43,0.46,0])
	brush.card(door, depth+0.07, 0.09, DEEP, INK)
	brush.line(Vector2(-0.34,0.22),Vector2(0.34,1.44),0.045,depth+0.08,FIR)
	brush.face(Brush.oval(Vector2(0.25,0.70),Vector2(0.055,0.055),8),depth+0.086,GOLD)
	for x in [-1.02,1.02]:
		brush.box(Vector3(x,1.32,depth+0.06),Vector3(0.65,0.68,0.14),DEEP)
		brush.box(Vector3(x,1.32,depth+0.14),Vector3(0.51,0.53,0.045),GOLD.lightened(0.28))
		brush.box(Vector3(x,1.32,depth+0.17),Vector3(0.043,0.51,0.045),DEEP)
		brush.box(Vector3(x,1.32,depth+0.17),Vector3(0.49,0.043,0.045),DEEP)
	brush.box(Vector3(0,0.13,depth+0.35),Vector3(1.6,0.24,0.74),CREAM.darkened(0.16))
	brush.box(Vector3(-0.86,3.06,-0.62),Vector3(0.39,1.67,0.42),RUST.darkened(0.22))


func _flag(brush: Brush, variant: int) -> void:
	brush.box(Vector3(0,1.23,0), Vector3(0.13,2.46,0.13), BARK)
	var tip := 1 if variant % 2 == 0 else -1
	brush.card(Brush.outline([0,2.42,tip*0.87,2.38,tip*0.71,2.13,tip*0.88,1.91,0,1.93]), 0.07, 0.12, RUST, BARK)
	_on_both(brush, Brush.oval(Vector2(tip*0.35,2.17),Vector2(0.13,0.126),8), CREAM, 0.078, -0.058)
