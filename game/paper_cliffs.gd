extends RefCounted

const Route = preload("res://game/paper_route.gd")
const STEP := Route.TILE_LENGTH
const FIRST_TILE := Route.SNOW_LIP_TILE - 2


static func bank(key: int, side: float) -> PackedVector2Array:
	if key == FIRST_TILE:
		if side < 0.0:
			return PackedVector2Array([Vector2(57,0),Vector2(55,-5),Vector2(47,-11),Vector2(40,-15),
				Vector2(42,-20),Vector2(32,-25),Vector2(28,-29),Vector2(24,-STEP)])
		return PackedVector2Array([Vector2(57,0),Vector2(51,-6),Vector2(46,-11),Vector2(35,-16),
			Vector2(30,-22),Vector2(33,-26),Vector2(29,-30),Vector2(25,-STEP)])
	if side < 0.0:
		return PackedVector2Array([Vector2(24,0),Vector2(20,-5),Vector2(21.4,-9),Vector2(16.4,-14),
			Vector2(17.5,-18),Vector2(13.1,-23),Vector2(9,-27),Vector2(10.2,-29),
			Vector2(7.8,-32),Vector2(5.5,-STEP)])
	return PackedVector2Array([Vector2(25,0),Vector2(22,-4),Vector2(24,-8),Vector2(17.5,-13),
		Vector2(15,-18),Vector2(10.9,-23),Vector2(13.0,-26),Vector2(10,-29),
		Vector2(7.6,-32),Vector2(5.5,-STEP)])


static func outline(key: int, mirrored: bool = false) -> PackedVector2Array:
	var flip := -1.0 if mirrored else 1.0
	var left := bank(key,-flip)
	var border := bank(key,flip)
	for index in range(left.size()-1,-1,-1):
		border.append(Vector2(-left[index].x,left[index].y))
	return border


static func width_at(profile: PackedVector2Array, z: float) -> float:
	for i in range(1,profile.size()):
		if z >= profile[i].y:
			var blend := inverse_lerp(profile[i-1].y,profile[i].y,z)
			return lerpf(profile[i-1].x,profile[i].x,blend)
	return profile[-1].x


static func clear_width(profile: PackedVector2Array, z: float, depth: float) -> float:
	var width := minf(width_at(profile,z+depth),width_at(profile,z-depth))
	for point in profile:
		if absf(point.y-z) < depth:
			width = minf(width,point.x)
	return width
