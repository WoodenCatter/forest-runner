extends RefCounted

var surface := SurfaceTool.new()
var transform := Transform3D.IDENTITY


func _init() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)


static func outline(coords: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(0, coords.size(), 2):
		points.append(Vector2(coords[index], coords[index + 1]))
	return points


static func oval(center: Vector2, radii: Vector2, sides: int = 12) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in sides:
		var angle := TAU * index / sides
		points.append(center + Vector2(cos(angle), sin(angle)) * radii)
	return points


func _triangle(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, ink: Color) -> void:
	for point in [a, b, c]:
		surface.set_color(ink.srgb_to_linear())
		surface.set_normal((transform.basis * normal).normalized())
		surface.add_vertex(transform * point)

func facet(a: Vector3, b: Vector3, c: Vector3, ink: Color) -> void:
	_triangle(a, b, c, (c - a).cross(b - a).normalized(), ink)

func gradient_strip(left: float, right: float, near_z: float, far_z: float, y: float,
		near_ink: Color, far_ink: Color, across: bool = false) -> void:
	for corner: Vector2 in [Vector2(left, far_z), Vector2(right, far_z), Vector2(right, near_z),
			Vector2(left, far_z), Vector2(right, near_z), Vector2(left, near_z)]:
		var first := is_equal_approx(corner.x,left) if across else is_equal_approx(corner.y,near_z)
		surface.set_color((near_ink if first else far_ink).srgb_to_linear())
		surface.set_normal(Vector3.UP)
		surface.add_vertex(Vector3(corner.x, y, corner.y))


func face(points: PackedVector2Array, depth: float, ink: Color, back: bool = false,
		taper_from: float = INF, tip: float = INF, hinge: float = 0.0) -> void:
	var triangles := Geometry2D.triangulate_polygon(points)
	var normal := Vector3.FORWARD if back else Vector3.BACK
	# Triangulation is counterclockwise. Godot uses clockwise front faces.
	for index in range(0, triangles.size(), 3):
		var a := points[triangles[index]]
		var b := points[triangles[index + (1 if back else 2)]]
		var c := points[triangles[index + (2 if back else 1)]]
		_triangle(_sheet_vertex(a, depth, taper_from, tip, hinge), _sheet_vertex(b, depth, taper_from, tip, hinge),
			_sheet_vertex(c, depth, taper_from, tip, hinge), normal, ink)


func _sheet_vertex(point: Vector2, depth: float, taper_from: float, tip: float, hinge: float) -> Vector3:
	var z := depth
	if point.y > taper_from:
		z = lerpf(hinge, depth, clampf((tip - point.y) / (tip - taper_from), 0.04, 1.0))
	return Vector3(point.x, point.y, z)


func card(points: PackedVector2Array, front: float, thickness: float, ink: Color, rim: Color,
		taper_from: float = INF, tip: float = INF) -> void:
	var back := front - thickness
	var hinge := (front + back) * 0.5
	face(points, front, ink, false, taper_from, tip, hinge)
	face(points, back, ink.darkened(0.07), true, taper_from, tip, hinge)
	var winding := -1.0 if Geometry2D.is_polygon_clockwise(points) else 1.0
	for index in points.size():
		var a := points[index]
		var b := points[(index + 1) % points.size()]
		var edge := b - a
		var normal := Vector3(edge.y, -edge.x, 0.0).normalized() * winding
		var color := rim.lerp(ink.lightened(0.45), clampf(normal.dot(Vector3(-0.65, 0.7, 0.0)), 0, 1) * 0.63)
		var q := _sheet_vertex(a, front, taper_from, tip, hinge)
		var r := _sheet_vertex(b, front, taper_from, tip, hinge)
		var s := _sheet_vertex(b, back, taper_from, tip, hinge)
		var t := _sheet_vertex(a, back, taper_from, tip, hinge)
		if winding > 0:
			_triangle(q, r, s, normal, color)
			_triangle(q, s, t, normal, color)
		else:
			_triangle(q, s, r, normal, color)
			_triangle(q, t, s, normal, color)


func laminate(points: PackedVector2Array, depth: float, thickness: float, ink: Color) -> void:
	card(points, depth, thickness, ink, ink.darkened(0.44))


func box(center: Vector3, size: Vector3, ink: Color) -> void:
	var half := size * 0.5
	var border := outline([
		center.x-half.x, center.y-half.y, center.x+half.x, center.y-half.y,
		center.x+half.x, center.y+half.y, center.x-half.x, center.y+half.y,
	])
	card(border, center.z + half.z, size.z, ink, ink.darkened(0.15))


func flat(points: PackedVector2Array, height: float, ink: Color) -> void:
	var triangles := Geometry2D.triangulate_polygon(points)
	for index in range(0, triangles.size(), 3):
		var a := points[triangles[index]]
		var b := points[triangles[index + 1]]
		var c := points[triangles[index + 2]]
		_triangle(Vector3(a.x, height, a.y), Vector3(b.x, height, b.y), Vector3(c.x, height, c.y), Vector3.UP, ink)


func rect(x0: float, z0: float, x1: float, z1: float, height: float, ink: Color) -> void:
	flat(outline([x0, z0, x1, z0, x1, z1, x0, z1]), height, ink)


func line(a: Vector2, b: Vector2, width: float, depth: float, ink: Color, back: bool = false) -> void:
	var normal := (b-a).orthogonal().normalized() * width * 0.5
	face(PackedVector2Array([a+normal, b+normal, b-normal, a-normal]), depth, ink, back)


func mesh(material: Material) -> ArrayMesh:
	surface.index()
	surface.set_material(material)
	return surface.commit()
