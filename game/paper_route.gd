extends RefCounted

const TILE_LENGTH := 34.0
const FIRST_BRIDGE_TILE := 1
const NEAR_BANK := 12.0
const FAR_BANK := 30.0
const ROAD_HALF := 4.8
const APPROACH_TILE := 6
const TOWN_GATE_TILE := 13
const SURFACE_JOIN := 18.0
const RIVER_NEAR := 9.0
const RIVER_FAR := 24.0
const MARSH_BEGIN := APPROACH_TILE * TILE_LENGTH + SURFACE_JOIN
const TOWN_BEGIN := TOWN_GATE_TILE * TILE_LENGTH + RIVER_FAR
const FOREST_TILE := 20
const FOREST_RIVER_TILE := FOREST_TILE - 1
const FORK_TILE := 23
const FORK_START := FORK_TILE * TILE_LENGTH
const FORK_PROMPT := FORK_START - 16.0
const SNOW_PASS_TILE := 26
const SNOWFIELD_TILE := 32
const SNOW_LIP_TILE := 40
const RUINS_TILE := SNOW_LIP_TILE + 1
const ISLAND_COUNT := 4
const ISLAND_TILES := 3
const STARS_TILE := RUINS_TILE + ISLAND_COUNT * ISLAND_TILES
const GATE_TILE := STARS_TILE + 7
const FOREST_BEGIN := FOREST_TILE * TILE_LENGTH
const SNOW_PASS_BEGIN := SNOW_PASS_TILE * TILE_LENGTH
const SNOWFIELD_BEGIN := SNOWFIELD_TILE * TILE_LENGTH
const RUINS_BEGIN := RUINS_TILE * TILE_LENGTH
const SNOW_LIP := SNOW_LIP_TILE * TILE_LENGTH
const STARS_BEGIN := STARS_TILE * TILE_LENGTH
const GATE_DISTANCE := GATE_TILE * TILE_LENGTH + 12.0
const FINISH_CLEARANCE := 44.0
const ISLAND_LEN := ISLAND_TILES * TILE_LENGTH
const ISLAND_DECK := (ISLAND_TILES - 1) * TILE_LENGTH
const SNOW_WING := ISLAND_COUNT
const CROSSINGS := [SNOW_WING, 0, 1, 2, 3]
const SNOW_WING_ROW := SNOW_LIP - 22.0
const CLOUD_X := [0.0,1.8,3.6,11.7,8.8,5.9,-6.6,-4.0,-1.4,10.2,6.8,3.4,0.0]
const SUMMIT_HEIGHT := 45.0
const STAR_HEIGHT := SUMMIT_HEIGHT + 38.0
const LAVA_BASIN_HEIGHT := -29.0
const CLOUD_Y := [0.0,0.0,0.0,3.0,3.0,3.0,0.8,0.8,0.8,3.0,2.0,1.0,0.0]
const QUIET_ZONES := [
	Vector2(FIRST_BRIDGE_TILE * TILE_LENGTH + NEAR_BANK - 9, FIRST_BRIDGE_TILE * TILE_LENGTH + FAR_BANK + 9),
	Vector2(MARSH_BEGIN - 9, MARSH_BEGIN + 12),
	Vector2(TOWN_GATE_TILE * TILE_LENGTH + RIVER_NEAR - 8, TOWN_BEGIN + 10),
	Vector2(FOREST_RIVER_TILE * TILE_LENGTH + RIVER_NEAR - 8, FOREST_BEGIN + 9),
	Vector2(FORK_PROMPT - 20.0, (FORK_TILE + 2) * TILE_LENGTH + 6.0),
	Vector2(SNOW_PASS_BEGIN - 9, SNOW_PASS_BEGIN + 12),
	Vector2(SNOWFIELD_BEGIN - 12, SNOWFIELD_BEGIN + 13),
	Vector2(SNOW_WING_ROW - 30, RUINS_BEGIN + 10),
	Vector2(RUINS_BEGIN + ISLAND_DECK - 10, RUINS_BEGIN + ISLAND_LEN + 9),
	Vector2(RUINS_BEGIN + ISLAND_LEN + ISLAND_DECK - 10, RUINS_BEGIN + ISLAND_LEN * 2 + 9),
	Vector2(RUINS_BEGIN + ISLAND_LEN * 2 + ISLAND_DECK - 10, RUINS_BEGIN + ISLAND_LEN * 3 + 9),
	Vector2(RUINS_BEGIN + ISLAND_LEN * 3 + ISLAND_DECK - 10, STARS_BEGIN + 19),
]

enum Branch { UNCHOSEN, SNOW, VOLCANO }
enum Section { VILLAGE, MARSH_APPROACH, MARSH, TOWN_GATE, TOWN, FOREST_RIVER, FOREST, SNOW_PASS, SNOWFIELD, RUINS, STARS, ASH_PASS, LAVA_PLATEAU, MAGMA_LAKE, REBIRTH }
enum Habitat { VILLAGE, MARSH, TOWN, FOREST, SNOW_PASS, SNOWFIELD, RUINS, STARS, ASH_PASS, LAVA_PLATEAU, MAGMA_LAKE, REBIRTH }


static func habitat_at(distance: float, branch: int = Branch.SNOW) -> Habitat:
	if distance < MARSH_BEGIN:
		return Habitat.VILLAGE
	if distance < TOWN_BEGIN:
		return Habitat.MARSH
	if distance < FOREST_BEGIN:
		return Habitat.TOWN
	if distance < SNOW_PASS_BEGIN:
		return Habitat.FOREST
	if branch == Branch.VOLCANO:
		if distance < SNOWFIELD_BEGIN: return Habitat.ASH_PASS
		if distance < SNOW_LIP: return Habitat.LAVA_PLATEAU
		if distance < STARS_BEGIN: return Habitat.MAGMA_LAKE
		return Habitat.REBIRTH
	if distance < SNOWFIELD_BEGIN:
		return Habitat.SNOW_PASS
	if distance < SNOW_LIP:
		return Habitat.SNOWFIELD
	if distance < STARS_BEGIN:
		return Habitat.RUINS
	return Habitat.STARS


static func is_cold(distance: float, branch: int = Branch.SNOW) -> bool:
	return branch != Branch.VOLCANO and distance >= SNOW_PASS_BEGIN and distance < SNOW_LIP


static func is_hot(distance: float, branch: int) -> bool:
	return branch == Branch.VOLCANO and distance >= SNOW_PASS_BEGIN and distance < STARS_BEGIN


static func island_at(distance: float) -> int:
	return floori((distance - RUINS_BEGIN) / ISLAND_LEN) if distance >= RUINS_BEGIN and distance < STARS_BEGIN else -1


static func launch_at(island: int) -> float:
	if island == SNOW_WING:
		return SNOW_LIP
	return RUINS_BEGIN + island * ISLAND_LEN + ISLAND_DECK


static func landing_at(island: int) -> float:
	return launch_at(island) + TILE_LENGTH


static func gap_tile(key: int) -> bool:
	return key == SNOW_LIP_TILE or (key >= RUINS_TILE and key < STARS_TILE and (key - RUINS_TILE) % ISLAND_TILES == ISLAND_TILES - 1)


static func wing_zone(at: float) -> int:
	return SNOW_WING if at >= SNOW_WING_ROW - 16.0 and at < RUINS_BEGIN else island_at(at)


static func wing_retry_at(island: int) -> float:
	return SNOW_WING_ROW - 13.0 if island == SNOW_WING else launch_at(island) - ISLAND_DECK + 8.0


static func wings(island: int, difficulty: int, seed: int, branch: int = Branch.SNOW) -> Array[Dictionary]:
	var lip := launch_at(island)
	var result: Array[Dictionary] = []
	if island == SNOW_WING:
		for lane in 3:
			result.append({"id":island*4+lane,"island":island,"lane":lane,"distance":SNOW_WING_ROW})
		return result
	var landing := lip - ISLAND_DECK
	var side := posmod(seed % 2 + island, 2) * 2
	var shift := float(posmod(seed % 9 + island * 5, 7) - 3)
	var early := 25.0 if branch == Branch.VOLCANO else 18.0
	var late := 41.0 if branch == Branch.VOLCANO else 51.0
	if difficulty < 3:
		result.append({"id":island*4,"island":island,"lane":2-side,"distance":landing+early+shift})
	result.append({"id":island*4+1,"island":island,"lane":side,"distance":landing+late+shift})
	return result


static func tile_xy(key: int, branch: int = Branch.SNOW) -> Vector2:
	if key < FOREST_TILE:
		return Vector2.ZERO
	var at := key * TILE_LENGTH
	var turn := 13.0 * smoothstep(FORK_START, FORK_START+2*TILE_LENGTH, at)
	if branch != Branch.VOLCANO:
		turn = -turn
	if branch == Branch.VOLCANO and key > FORK_TILE:
		if key <= SNOW_LIP_TILE:
			var descent := 12.0 * smoothstep(FORK_START,SNOWFIELD_BEGIN,at) + 21.0 * smoothstep(SNOW_PASS_BEGIN,SNOW_LIP,at)
			return Vector2(turn, _snow_height(FORK_START)-descent)
		if key < STARS_TILE:
			return Vector2(turn+CLOUD_X[key-RUINS_TILE], LAVA_BASIN_HEIGHT+CLOUD_Y[key-RUINS_TILE]*0.55)
		return Vector2(turn, LAVA_BASIN_HEIGHT)
	if key <= SNOW_LIP_TILE:
		return Vector2(turn, _snow_height(at))
	if key < STARS_TILE:
		return Vector2(turn+CLOUD_X[key - RUINS_TILE], SUMMIT_HEIGHT+CLOUD_Y[key - RUINS_TILE])
	return Vector2(turn, STAR_HEIGHT)


static func _snow_height(at: float) -> float:
	var forest_rise := smoothstep(FOREST_BEGIN, SNOW_PASS_BEGIN, at) * 9.0
	var pass_rise := smoothstep(SNOW_PASS_BEGIN - 58.0, SNOWFIELD_BEGIN + 25.0, at) * 23.0
	var high_rise := smoothstep(SNOWFIELD_BEGIN - 60.0, SNOW_LIP, at) * (SUMMIT_HEIGHT-32.0)
	return forest_rise + pass_rise + high_rise


static func course_xy(at: float, branch: int = Branch.SNOW) -> Vector2:
	var key := floori(at / TILE_LENGTH)
	var portion := (at - key * TILE_LENGTH) / TILE_LENGTH
	var start := tile_xy(key,branch)
	var finish := tile_xy(key+1,branch)
	var point := start.lerp(finish, portion)
	if key == STARS_TILE - 1 and branch != Branch.VOLCANO:
		point.y = lerpf(start.y, finish.y, smoothstep(0.0, 1.0, portion))
	return point


static func relative_point(origin: float, at: float, x: float = 0.0, y: float = 0.0, branch: int = Branch.SNOW) -> Vector3:
	var slope := course_xy(at,branch) - course_xy(origin,branch)
	return Vector3(x+slope.x, y+slope.y, origin-at)

static func tile_basis(key: int, branch: int = Branch.SNOW) -> Basis:
	var slope := (tile_xy(key,branch) - tile_xy(key + 1,branch)) / TILE_LENGTH
	return Basis(Vector3.RIGHT, Vector3.UP, Vector3(slope.x, slope.y, 1.0))

static func ground_frame(origin: float, at: float, x: float = 0.0, y: float = 0.0, branch: int = Branch.SNOW) -> Transform3D:
	return Transform3D(tile_basis(floori(at / TILE_LENGTH),branch), relative_point(origin, at, x, y,branch))


static func course_yaw(at: float, branch: int = Branch.SNOW) -> float:
	return -atan2(course_xy(at + 4.0,branch).x - course_xy(at - 4.0,branch).x, 8.0)


static func barrier_name(distance: float, branch: int = Branch.SNOW) -> String:
	match habitat_at(distance,branch):
		Habitat.TOWN, Habitat.SNOW_PASS: return "横杆"
		Habitat.SNOWFIELD: return "冰脊"
		Habitat.RUINS: return "断柱"
		Habitat.STARS: return "连星"
		Habitat.ASH_PASS, Habitat.LAVA_PLATEAU, Habitat.MAGMA_LAKE: return "熔岩脊"
		Habitat.REBIRTH: return "火羽横梁"
	return "树干"


static func section_for_tile(tile_index: int, branch: int = Branch.SNOW) -> Section:
	if tile_index < APPROACH_TILE:
		return Section.VILLAGE
	if tile_index == APPROACH_TILE:
		return Section.MARSH_APPROACH
	if tile_index < TOWN_GATE_TILE:
		return Section.MARSH
	if tile_index == TOWN_GATE_TILE:
		return Section.TOWN_GATE
	if tile_index == FOREST_RIVER_TILE:
		return Section.FOREST_RIVER
	if tile_index < FOREST_TILE:
		return Section.TOWN
	if tile_index < SNOW_PASS_TILE:
		return Section.FOREST
	if branch == Branch.VOLCANO:
		if tile_index < SNOWFIELD_TILE: return Section.ASH_PASS
		if tile_index < SNOW_LIP_TILE: return Section.LAVA_PLATEAU
		if tile_index < STARS_TILE: return Section.MAGMA_LAKE
		return Section.REBIRTH
	if tile_index < SNOWFIELD_TILE:
		return Section.SNOW_PASS
	if tile_index < SNOW_LIP_TILE:
		return Section.SNOWFIELD
	if tile_index < STARS_TILE:
		return Section.RUINS
	return Section.STARS


static func safe_obstacle_center(center: float, half_depth: float, additional: Array[Vector2] = []) -> float:
	var zones := QUIET_ZONES
	if not additional.is_empty():
		zones = QUIET_ZONES + additional
		zones.sort_custom(func(a: Vector2,b: Vector2): return a.x < b.x)
	for zone: Vector2 in zones:
		if center + half_depth >= zone.x and center - half_depth <= zone.y:
			center = zone.y + half_depth + 0.01
	return center
