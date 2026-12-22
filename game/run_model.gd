extends RefCounted
## Obstacle scheduling and contact simulation, independent of rendering/menus.
signal collision(kind: String)
signal damage_requested(amount: int, source: String)
signal died
signal effect_changed(kind: String)
signal fire_collected
signal water_collected
signal wing_changed(state: String)
signal fork_changed
const ThornLayout = preload("res://game/thorn_layout.gd")
const Route = preload("res://game/paper_route.gd")
const DIFFICULTY_NAMES := ["无敌", "简单", "普通", "困难", "极限"]
const DIFFICULTY_HEARTS := [-1, 10, 6, 3, 1]

const LANE_WIDTH := 3.2
# First-lap running speed in metres per second. Adjust this to tune gameplay pace.
const SPEED := 10
const LEGACY_COURSE_SPEED := 7.5
const LANE_CHANGE_SPEED := 9.5
const FIRST_OBSTACLE := 64.0
const OBSTACLE_SPACING := 36.0
const VIEW_DISTANCE := 155.0
const OBSTACLE_WIDTH := 2.55
const OBSTACLE_DEPTH := 2.3
const PLAYER_HALF_WIDTH := 0.34
const PLAYER_HALF_DEPTH := 0.35
const MIN_ACTION_INTERVAL := 2.25
const RECOVERY_BUFFER := 1.5
const VAULT_APPROACH_TIME := 4.0
const THORNS_PER_DAMAGE := 5
const ALL_LANES := 7
const CENTER_LANE_MASK := 1 << 1
const SHIELD_DURATION := 60.0
const MAGNET_DURATION := 60.0
const KITE_DURATION := 30.0
const PICKUP_INTERVAL_SECONDS := 90.0
const COLD_LIMIT := 100.0
const PASS_COLD_RATE := 2.6
const SNOWFIELD_COLD_RATE := 4.2
const ASH_HEAT_RATE := 2.6
const LAVA_HEAT_RATE := 4.2
const COLD_DAMAGE_INTERVAL := 6.0
const FIRE_WARMTH := 42.0
const FIRE_WARMTH_INTERVAL := 30.0
const HARD_FIRE_WARMTH_INTERVAL := 40.0
const COURSE_REVISION := 2
const COLD_SAVE_DEFAULTS := {"cold": 0.0, "cold_damage_elapsed": 0.0, "last_fire_id": -1, "warmth_until": 0.0}
const LOOP_SAVE_DEFAULTS := {"lap": 1, "wing_owned": -1, "wing_pickup_id": -1, "wing_flight": -1, "island_retry_left": 0.0}
const BRANCH_SAVE_DEFAULTS := {"branch": Route.Branch.UNCHOSEN, "fork_left": 0.0, "heat": 0.0, "last_water_id": -1}
const LAP_SPEED_STEP := 0.08
const LAP_START_CLEAR := 96.0
const WING_SPEED := 14.5
const WING_RETRY_TIME := 0.74
var next_pickup_distance := SPEED * PICKUP_INTERVAL_SECONDS
var pickup_cycle := 0

var distance := 0.0
var lap := 1
var branch := Route.Branch.UNCHOSEN
var fork_left := 0.0
var heat := 0.0
var last_water_id := -1
var is_volcano: bool:
	get: return branch == Route.Branch.VOLCANO
var choosing_route: bool:
	get: return branch == Route.Branch.UNCHOSEN and fork_left > 0.0
var exposure: float:
	get: return heat if is_volcano else cold
	set(value):
		if is_volcano: heat = value
		else: cold = value
var wing_owned := -1
var wing_pickup_id := -1
var wing_flight := -1
var island_retry_left := 0.0
var total_distance: float:
	get: return Route.GATE_DISTANCE * (lap - 1) + minf(distance, Route.GATE_DISTANCE)
var speed: float:
	get: return SPEED * (1.0 + LAP_SPEED_STEP * mini(3, lap - 1))
# Thermal pickups are generated from distance. Keep their positions stable when a run is resumed.
var thermal_course_speed: float = SPEED
var lane := 1
var player_x := 0.0
var collisions := 0
var recovery_left := 0.0
var next_obstacle_distance := FIRST_OBSTACLE
var next_id := 0
var previous_obstacle_end := 0.0
var simulation_time := 0.0
var thorn_rows_since_damage := 0
var thorn_damage_ticks := 0
var thorn_feedback_left := 0.0
var thorn_contact := false
var obstacles: Array[Dictionary] = []
var coins: Array[Dictionary] = []
var next_coin_id := 0
var coin_route_lane := 1
var coins_collected := 0
var skills_used := 0
var difficulty := 2
var max_health := 6
var health := 6
var dead := false
var cold := 0.0
var cold_damage_elapsed := 0.0
var last_fire_id := -1
var warmth_until := 0.0
var rng := RandomNumberGenerator.new()
const VAULT_MODES := ["关闭", "仅左右看", "三个动作"]
const VAULT_TRIGGER := 12.0
const JUMP_DURATION := 1.25
var pickups: Array[Dictionary] = []
var shield_until := 0.0
var magnet_until := 0.0
var shield_left: float:
	get: return maxf(0.0, shield_until - simulation_time)
var magnet_left: float:
	get: return maxf(0.0, magnet_until - simulation_time)
var vault_mode := 0
var vault_seconds := 7.0
var vault_phase := "none"
var vault_id := -1
var vault_action := ""
var vault_left := 0.0
var vault_elapsed := 0.0
var jump_start := 0.0
var jump_end := 0.0
var jump_camera_start := 0.0
var hurt_until := 0.0
var hurt_left: float:
	get: return maxf(0, hurt_until - simulation_time)
var kite_phase := "none"
var kite_until := 0.0
var kite_height := 0.0
var kite_fall_elapsed := 0.0
var kite_left: float:
	get: return maxf(0, kite_until - simulation_time)
var last_step_delta := 0.0
var player_height: float:
	get:
		if island_retry_left > 0.0:
			return -3.5 * pow(1.0 - island_retry_left / WING_RETRY_TIME, 1.35)
		if wing_flight >= 0:
			var fraction := clampf((distance - Route.launch_at(wing_flight)) / Route.TILE_LENGTH, 0.0, 1.0)
			return maxf(kite_height, (4.4 if is_volcano else 3.15) * sin(PI * fraction))
		return sin(PI * clampf(vault_elapsed / JUMP_DURATION, 0, 1)) * 3.8 if vault_phase == "jump" else kite_height

func reset(seed_value: int = 20261123, difficulty_index: int = 2, initial_lap: int = 1) -> void:
	distance = 0.0
	lap = initial_lap
	thermal_course_speed = speed
	branch = Route.Branch.UNCHOSEN
	fork_left = 0.0
	heat = 0.0
	last_water_id = -1
	wing_owned = -1
	wing_pickup_id = -1
	wing_flight = -1
	island_retry_left = 0.0
	lane = 1
	player_x = 0.0
	collisions = 0
	recovery_left = 0.0
	next_obstacle_distance = FIRST_OBSTACLE if lap == 1 else LAP_START_CLEAR + 2.0
	next_id = 0
	previous_obstacle_end = 0.0
	simulation_time = 0.0
	thorn_rows_since_damage = 0
	thorn_damage_ticks = 0
	thorn_feedback_left = 0.0
	thorn_contact = false
	obstacles.clear()
	coins.clear()
	next_coin_id = 0
	coin_route_lane = 1
	coins_collected = 0
	skills_used = 0
	difficulty = clampi(difficulty_index, 0, DIFFICULTY_NAMES.size() - 1)
	max_health = DIFFICULTY_HEARTS[difficulty]
	health = max_health
	dead = false
	cold = 0.0
	cold_damage_elapsed = 0.0
	last_fire_id = -1
	warmth_until = 0.0
	pickups.clear()
	next_pickup_distance = speed * PICKUP_INTERVAL_SECONDS
	pickup_cycle = 0
	shield_until = 0.0
	magnet_until = 0.0
	vault_phase = "none"
	vault_id = -1
	vault_action = ""
	vault_left = 0.0
	vault_elapsed = 0.0
	jump_start = 0.0
	jump_end = 0.0
	jump_camera_start = 0.0
	hurt_until = 0.0
	kite_phase = "none"
	kite_until = 0.0
	kite_height = 0.0
	kite_fall_elapsed = 0.0
	rng.seed = seed_value
	fill_ahead()

func start_next_lap() -> void:
	var retained_health := health
	var retained_coins := coins_collected
	var retained_skills := skills_used
	var retained_hits := collisions
	var retained_time := simulation_time
	var retained_shield := shield_until
	var retained_magnet := magnet_until
	reset(rng.seed, difficulty, lap + 1)
	health = retained_health
	coins_collected = retained_coins
	skills_used = retained_skills
	collisions = retained_hits
	simulation_time = retained_time
	shield_until = retained_shield
	magnet_until = retained_magnet

func change_lane(direction: int) -> void:
	if not dead and not choosing_route and vault_phase == "none" and wing_flight < 0 and island_retry_left <= 0.0:
		lane = clampi(lane + direction, 0, 2)

func choose_route(selected: int) -> bool:
	if not choosing_route or selected not in [Route.Branch.SNOW, Route.Branch.VOLCANO]:
		return false
	branch = selected
	fork_left = 0.0
	fill_ahead()
	fork_changed.emit()
	return true

func apply_damage(amount: int, source: String) -> bool:
	if dead or amount <= 0:
		return false
	if shield_left > 0.0:
		shield_until = 0.0
		effect_changed.emit("blocked")
		return false
	if max_health < 0: return false
	var lost := mini(amount, health)
	health -= lost
	hurt_until = simulation_time + 0.45
	dead = health == 0
	damage_requested.emit(lost, source)
	if dead:
		died.emit()
	return true

static func lane_x(index: int) -> float:
	return (index - 1) * LANE_WIDTH

static func lanes_of(obstacle: Dictionary) -> Array:
	return obstacle.get("lanes", [int(obstacle.get("lane", 1))])

static func lane_mask(lanes: Array) -> int:
	var result := 0
	for index in lanes:
		result |= 1 << int(index)
	return result

static func actions_to_clear(from_lane: int, blocked_mask: int) -> int:
	var needed := 3
	for target in range(3):
		if (blocked_mask & (1 << target)) == 0:
			needed = mini(needed, absi(from_lane - target))
	return needed

static func worst_required_actions(blocked_mask: int) -> int:
	var needed := 0
	for from_lane in range(3):
		needed = maxi(needed, actions_to_clear(from_lane, blocked_mask))
	return needed

static func required_clear_gap(blocked_mask: int, travel_speed: float = SPEED) -> float:
	# Budget from ANY lane, including a player who hit the previous obstacle.
	var actions := worst_required_actions(blocked_mask)
	var travel_time := LANE_WIDTH / LANE_CHANGE_SPEED
	return maxf(OBSTACLE_SPACING, travel_speed * (RECOVERY_BUFFER + actions * MIN_ACTION_INTERVAL + travel_time))

static func width_of(obstacle: Dictionary) -> float:
	return float(obstacle.get("width", OBSTACLE_WIDTH))

static func depth_of(obstacle: Dictionary) -> float:
	return float(obstacle.get("depth", OBSTACLE_DEPTH))

static func center_x(obstacle: Dictionary) -> float:
	var lanes := lanes_of(obstacle)
	return (lane_x(int(lanes[0])) + lane_x(int(lanes[-1]))) * 0.5

static func encounter_start(obstacle: Dictionary) -> float:
	return float(obstacle.distance) - depth_of(obstacle) * 0.5 - PLAYER_HALF_DEPTH

static func encounter_end(obstacle: Dictionary) -> float:
	return float(obstacle.distance) + depth_of(obstacle) * 0.5 + PLAYER_HALF_DEPTH

func fill_ahead(until_distance: float = -1.0) -> void:
	var finish := Route.GATE_DISTANCE - Route.FINISH_CLEARANCE
	var limit := minf(finish, distance + VIEW_DISTANCE if until_distance < 0.0 else until_distance)
	var unchosen := branch == Route.Branch.UNCHOSEN and distance <= Route.FORK_PROMPT
	var border := Route.SNOW_PASS_BEGIN - 12.0 if unchosen else finish
	limit = minf(limit,border)
	if next_obstacle_distance >= limit:
		return
	var fixed_pickups := _fixed_pickups()
	var loot_exclusions := Route.QUIET_ZONES + _pickup_clear_zones(fixed_pickups)
	while next_obstacle_distance < limit:
		var families := ["rock", "log", "thorns"]
		var kind: String = "rock" if next_id == 0 else families[rng.randi_range(0, 2)]
		if not obstacles.is_empty() and obstacles[-1].kind == kind:
			kind = families[(families.find(kind) + rng.randi_range(1, 2)) % 3]
		if vault_mode > 0 and next_id % 6 == 3: kind = "vault_log"
		if Route.is_hot(next_obstacle_distance, branch): kind = "lava_pool"
		# Keep the opening single-lane; rocks always occupy exactly one lane.
		var count := 2 if next_id >= 3 and kind in ["log", "thorns", "lava_pool"] and rng.randf() < 0.45 else 1
		var first_lane := rng.randi_range(0, 1 if count == 2 else 2)
		if kind == "log" and count == 1:
			first_lane = rng.randi_range(0, 1) * 2
		elif kind == "lava_pool" and count == 1 and rng.randf() < 0.45:
			first_lane = 1
		var lanes: Array = [first_lane]
		if count == 2:
			lanes.append(first_lane + 1)
		if kind == "vault_log":
			lanes = [0, 1, 2]
			first_lane = 0
		var mask := lane_mask(lanes)
		assert(mask != ALL_LANES or kind == "vault_log")
		var width := OBSTACLE_WIDTH
		var depth := OBSTACLE_DEPTH
		var height := 2.05
		if kind in ["log", "vault_log"]:
			width = lanes.size() * LANE_WIDTH
			depth = 1.0
			height = 0.9
		elif kind == "thorns":
			width = count * LANE_WIDTH - 0.12
			depth = float(rng.randi_range(8, 12)) * 3.0
			height = 0.9
		elif kind == "lava_pool":
			width = count * LANE_WIDTH - 0.14
			depth = rng.randf_range(4.6, 5.5) if next_obstacle_distance >= Route.RUINS_BEGIN else rng.randf_range(5.4, 10.2)
			height = 0.08
		var half_depth := depth * 0.5 + PLAYER_HALF_DEPTH
		var gap := maxf(OBSTACLE_SPACING, speed * VAULT_APPROACH_TIME) if kind == "vault_log" else required_clear_gap(mask, speed)
		var center_distance := _next_clear_center(half_depth, gap, _pickup_clear_zones(fixed_pickups, mask))
		if kind == "lava_pool" and center_distance >= Route.RUINS_BEGIN and (mask != CENTER_LANE_MASK or depth > 5.5):
			# An inner pool can fit without blocking the outer wing lanes on a short island.
			var inner_depth := minf(depth, 5.0)
			var inner_half_depth := inner_depth * 0.5 + PLAYER_HALF_DEPTH
			var inner_site := _next_clear_center(inner_half_depth, required_clear_gap(CENTER_LANE_MASK, speed),
				_pickup_clear_zones(fixed_pickups, CENTER_LANE_MASK), Route.RUINS_BEGIN)
			if inner_site < minf(center_distance, Route.STARS_BEGIN):
				center_distance = inner_site
				depth = inner_depth
				half_depth = inner_half_depth
				first_lane = 1
				lanes = [1]
				width = LANE_WIDTH - 0.14
		if center_distance + half_depth >= border:
			if not unchosen: next_obstacle_distance = finish
			break
		# A clearance zone can move a candidate into the next biome. Retry there with its hazard.
		if Route.is_hot(center_distance, branch) != (kind == "lava_pool"):
			next_obstacle_distance = Route.SNOW_PASS_BEGIN if next_obstacle_distance < Route.SNOW_PASS_BEGIN else Route.STARS_BEGIN
			continue
		obstacles.append({"id": next_id, "lane": first_lane, "lanes": lanes,
			"distance": center_distance, "kind": kind, "width": width, "depth": depth,
			"height": height, "variant": rng.randi_range(0, 2), "hit": false})
		add_coin_trail(obstacles[-1], loot_exclusions)
		add_pickup(obstacles[-1], loot_exclusions)
		previous_obstacle_end = center_distance + half_depth
		next_id += 1
		next_obstacle_distance = center_distance + OBSTACLE_SPACING

func _next_clear_center(half_depth: float, gap: float, zones: Array[Vector2], earliest: float = 0.0) -> float:
	var at := maxf(next_obstacle_distance, earliest)
	if next_id > 0:
		at = maxf(at, previous_obstacle_end + gap + half_depth)
	return Route.safe_obstacle_center(at, half_depth, zones)

static func _loot_site_is_clear(at: float, padding: float, exclusions: Array) -> bool:
	if at + padding >= Route.GATE_DISTANCE - Route.FINISH_CLEARANCE:
		return false
	for zone: Vector2 in exclusions:
		if at + padding >= zone.x and at - padding <= zone.y:
			return false
	return true

func add_coin_trail(obstacle: Dictionary, exclusions: Array) -> void:
	# Half of encounters have trails; no extra RNG draws disturb the obstacle seed.
	if int(obstacle.id) % 4 not in [0, 2]:
		return
	if obstacle.kind == "vault_log": return
	var blocked := lanes_of(obstacle)
	var best := -1
	for candidate in range(3):
		if candidate not in blocked and (best < 0 or absi(candidate - coin_route_lane) < absi(best - coin_route_lane)):
			best = candidate
	coin_route_lane = best
	var at := encounter_start(obstacle) - 12.0
	while at <= encounter_end(obstacle) + 8.0:
		if _loot_site_is_clear(at, 0.65, exclusions):
			coins.append({"id": next_coin_id, "lane": best, "distance": at, "collected": false})
			next_coin_id += 1
		at += 4.0

func add_pickup(obstacle: Dictionary, exclusions: Array) -> void:
	if obstacle.kind == "vault_log": return
	# Prefer the approach, with a fallback alongside the obstacle in its open lane.
	var at := encounter_start(obstacle) - 10.0
	if not _loot_site_is_clear(at, 4.0, exclusions):
		at = float(obstacle.distance)
	if at < next_pickup_distance - OBSTACLE_SPACING * 0.5 or not _loot_site_is_clear(at, 4.0, exclusions):
		return
	var safe_lane := 1
	var best := 4
	for candidate in range(3):
		if candidate not in lanes_of(obstacle) and absi(candidate - coin_route_lane) < best:
			safe_lane = candidate
			best = absi(candidate - coin_route_lane)
	pickups.append({"id": int(obstacle.id), "kind": ["shield", "magnet", "kite"][pickup_cycle % 3],
		"lane": safe_lane, "distance": at, "collected": false})
	pickup_cycle += 1
	# A delayed pickup should not push all of the remaining pickups back by the same amount.
	next_pickup_distance = maxf(next_pickup_distance + speed * PICKUP_INTERVAL_SECONDS, at + speed * 75.0)
	coins = coins.filter(func(coin: Dictionary): return absf(coin.distance - at) >= 4.0)

func fires_between(from: float, to: float, include_collected: bool = false) -> Array[Dictionary]:
	return [] if is_volcano else _thermal_sites(from,to,include_collected,false)

func water_between(from: float, to: float, include_collected: bool = false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not is_volcano or to < Route.SNOW_PASS_BEGIN or from >= Route.STARS_BEGIN:
		return result
	result = _thermal_sites(from,to,include_collected,true)
	for island in Route.ISLAND_COUNT:
		var at := Route.RUINS_BEGIN+island*Route.ISLAND_LEN+16.0
		var id := 20+island
		if at >= from and at <= to and (include_collected or id > last_water_id):
			result.append({"id":id,"lane":1 if island%2 == 0 else 2*posmod(int(rng.seed%2)+island/2,2),"distance":at})
	return result

func _thermal_sites(from: float, to: float, include_collected: bool, hot: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if to < Route.SNOW_PASS_BEGIN or from >= Route.SNOW_WING_ROW - 22.0:
		return result
	var interval := HARD_FIRE_WARMTH_INTERVAL if difficulty >= 3 else FIRE_WARMTH_INTERVAL
	var pass_rate := ASH_HEAT_RATE if hot else PASS_COLD_RATE
	var field_rate := LAVA_HEAT_RATE if hot else SNOWFIELD_COLD_RATE
	var last_id := last_water_id if hot else last_fire_id
	var pass_budget := (Route.SNOWFIELD_BEGIN - Route.SNOW_PASS_BEGIN) / thermal_course_speed * pass_rate
	var lanes := [0,1,2,1]
	for id in 12:
		var thermal := (id + 1) * interval
		var at := Route.SNOW_PASS_BEGIN + thermal / pass_rate * thermal_course_speed
		if thermal > pass_budget:
			at = Route.SNOWFIELD_BEGIN + (thermal - pass_budget) / field_rate * thermal_course_speed
		if at > minf(to, Route.SNOW_WING_ROW - 22.0):
			break
		if at >= from and (include_collected or id > last_id):
			result.append({"id":id,"lane":lanes[posmod(id + int(rng.seed % 4),4)],"distance":at})
	return result

func _fixed_pickups() -> Array[Dictionary]:
	var sites := water_between(Route.SNOW_PASS_BEGIN, Route.STARS_BEGIN, true) if is_volcano else fires_between(Route.SNOW_PASS_BEGIN, Route.SNOW_LIP, true)
	for island in Route.CROSSINGS:
		if island == Route.SNOW_WING:
			continue
		sites.append_array(Route.wings(island, difficulty, rng.seed,branch))
	return sites

func _pickup_clear_zones(sites: Array[Dictionary], blocked_mask: int = 0) -> Array[Vector2]:
	var zones: Array[Vector2] = []
	var lane_change_time := LANE_WIDTH / LANE_CHANGE_SPEED
	var lead := speed * (2.0 * MIN_ACTION_INTERVAL + lane_change_time) + 3.0
	for token in sites:
		var leave := 8.0
		if blocked_mask == ALL_LANES:
			leave = VAULT_TRIGGER + 3.0
		else:
			var moves := actions_to_clear(token.lane, blocked_mask)
			if moves > 0: leave = maxf(leave, speed * (moves * MIN_ACTION_INTERVAL + lane_change_time) + 2.0)
		zones.append(Vector2(token.distance-lead, token.distance+leave))
	return zones

func _pickup_overlaps(at: float) -> bool:
	var sources := water_between(at-2.8,at+2.8,true) if is_volcano else fires_between(at-2.8,at+2.8,true)
	return not sources.is_empty() or not wings_between(at-2.8, at+2.8, true).is_empty()

func _clear_cold() -> void:
	cold = 0.0
	heat = 0.0
	cold_damage_elapsed = 0.0
	warmth_until = 0.0

func _advance_exposure(target: Vector2, target_time: float) -> void:
	var elapsed := target_time - simulation_time
	var exit_at := Route.STARS_BEGIN if is_volcano else Route.SNOW_LIP
	if target.y < Route.SNOW_PASS_BEGIN or distance >= exit_at or elapsed <= 0.0:
		return
	var start := Vector2(player_x, distance)
	var start_time := simulation_time
	var span := maxf(target.y - start.y, 0.000001)
	var cursor := elapsed * clampf((Route.SNOW_PASS_BEGIN - start.y) / span, 0.0, 1.0)
	var stages := [Vector2(Route.SNOWFIELD_BEGIN, ASH_HEAT_RATE if is_volcano else PASS_COLD_RATE),
		Vector2(Route.SNOW_LIP, LAVA_HEAT_RATE if is_volcano else SNOWFIELD_COLD_RATE)]
	if is_volcano:
		stages.append(Vector2(Route.STARS_BEGIN,3.8 if difficulty >= 3 else 3.25))
	for stage: Vector2 in stages:
		var end := elapsed * clampf((stage.x-start.y)/span,0.0,1.0)
		if end <= cursor:
			continue
		var growing := minf(end - cursor, (COLD_LIMIT - exposure) / stage.y)
		exposure = minf(COLD_LIMIT, exposure + growing * stage.y)
		cursor += growing
		while cold_damage_elapsed + end - cursor >= COLD_DAMAGE_INTERVAL:
			cursor += COLD_DAMAGE_INTERVAL - cold_damage_elapsed
			cold_damage_elapsed = 0.0
			var point := start.lerp(target, cursor / elapsed)
			player_x = point.x
			distance = point.y
			simulation_time = start_time + cursor
			if max_health >= 0:
				apply_damage(1, "heat" if is_volcano else "cold")
			if dead:
				return
		cold_damage_elapsed += maxf(0.0, end - cursor)
		cursor = end
	if target.y >= exit_at:
		_clear_cold()

func is_effect_active(kind: String) -> bool:
	match kind:
		"shield": return shield_left > 0.0
		"magnet": return magnet_left > 0.0
		"kite": return kite_phase != "none" # Includes a delayed landing after the timer expires.
	return false

func effect_remaining(kind: String) -> float:
	match kind:
		"shield": return shield_left
		"magnet": return magnet_left
		"kite": return kite_left
	return 0.0

func can_activate(kind: String) -> bool:
	return not dead and kind in ["shield", "magnet", "kite"] and not is_effect_active(kind) and (kind != "kite" or vault_phase == "none")

func activate_pickup(kind: String) -> bool:
	if not can_activate(kind): return false
	if kind == "shield": shield_until = simulation_time + SHIELD_DURATION
	elif kind == "magnet": magnet_until = simulation_time + MAGNET_DURATION
	elif kind == "kite":
		kite_until = simulation_time + KITE_DURATION
		kite_phase = "rise" if kite_height < 4.4 else "cruise"
		kite_fall_elapsed = 0.0
		recovery_left = 0.0
		thorn_contact = false
		thorn_rows_since_damage = 0
	skills_used += 1
	effect_changed.emit(kind)
	return true

func safe_landing_window(all_lanes: bool = false) -> bool:
	var start := Vector2(player_x, distance)
	var end := Vector2(lane_x(lane), distance + speed * 0.85)
	for obstacle in obstacles:
		if obstacle.kind == "thorns": continue
		var ahead := VAULT_TRIGGER if obstacle.kind == "vault_log" and not obstacle.hit else 0.8
		var half := Vector2(width_of(obstacle) * 0.5 + PLAYER_HALF_WIDTH + 0.12, depth_of(obstacle) * 0.5 + PLAYER_HALF_DEPTH + 0.4)
		if all_lanes: half.x += LANE_WIDTH * 2
		var center := Vector2(center_x(obstacle), obstacle.distance)
		var low := center - half
		low.y -= ahead
		if swept_overlap(start, end, low, center + half): return false
	return true

func update_flight(delta: float) -> void:
	if kite_phase == "none": return
	if kite_phase == "fall":
		kite_fall_elapsed += delta
		kite_height = maxf(0, kite_height - 2.5 * delta)
		# If the player steers onto a solid during the final drop, keep the flight safe.
		if not safe_landing_window():
			kite_height = maxf(2.7, kite_height)
			kite_phase = "hold"
		elif kite_height <= 0:
			kite_phase = "none"
			thorn_contact = false
		return
	if kite_left > 5:
		kite_height = move_toward(kite_height, 4.4, 2.2 * delta)
		kite_phase = "cruise" if kite_height >= 4.4 else "rise"
	elif not safe_landing_window() or ((kite_height <= 2.72 or kite_left <= 1.0) and not safe_landing_window(true)):
		kite_phase = "hold"
		kite_height = maxf(2.7, kite_height)
	else:
		kite_phase = "descent"
		kite_height = move_toward(kite_height, 0.8, 0.8 * delta)
		if kite_left <= 0 and kite_height <= 0.801:
			kite_phase = "fall"
			kite_fall_elapsed = 0.0

func set_vault_options(option: int, seconds: float) -> void:
	vault_mode = clampi(option, 0, 2)
	vault_seconds = clampf(seconds, 6.0, 10.0)
	if vault_phase == "prompt": vault_left = minf(vault_left, vault_seconds)
	if vault_phase == "prompt" and vault_mode == 1 and vault_action == "clench":
		vault_action = "look_left" # Preserve remaining time; never require a disabled action.
	if vault_mode == 0:
		# Remove pending full-width blocks. Re-enabling must not resurrect a harmless-looking wall.
		obstacles = obstacles.filter(func(obstacle: Dictionary):
			return obstacle.kind != "vault_log" or (vault_phase == "jump" and obstacle.id == vault_id))
		# A successful jump finishes its trajectory even if the setting is disabled midair.
		if vault_phase != "jump": vault_phase = "none"

func vault_input(action: String) -> void:
	if vault_phase != "prompt" or dead: return
	if action == "clench" and vault_mode == 1: return
	if action == vault_action:
		jump_camera_start = smoothstep(0, 0.6, vault_elapsed)
		vault_phase = "jump"
		vault_elapsed = 0.0
		jump_start = distance
		for obstacle in obstacles:
			if obstacle.id == vault_id:
				obstacle.hit = true
				jump_end = encounter_end(obstacle) + 7.0
	elif difficulty >= 3:
		# A wrong answer is a rule failure, not an absorbable collision.
		health = 0
		dead = true
		damage_requested.emit(1, "wrong_action")
		died.emit()
	else:
		effect_changed.emit("retry")

func step(delta: float, countdown_delta: float = -1.0) -> void:
	last_step_delta = 0.0
	if dead or delta < 0.0 or not is_finite(delta): return
	if delta == 0.0 and ((vault_phase != "prompt" and not choosing_route) or countdown_delta <= 0.0): return
	if kite_phase == "none" and kite_fall_elapsed > 0:
		kite_fall_elapsed = minf(2.0, kite_fall_elapsed + delta)
	var start_time := simulation_time
	if choosing_route:
		var real_delta := minf(delta if countdown_delta < 0.0 else countdown_delta,fork_left)
		step_motion((real_delta if countdown_delta < 0.0 else delta)*0.08)
		if real_delta >= fork_left:
			choose_route(Route.Branch.SNOW)
		else:
			fork_left -= real_delta
		last_step_delta = simulation_time-start_time
		return
	if wing_flight >= 0 or island_retry_left > 0.0:
		_step_island_motion(delta)
		last_step_delta = simulation_time - start_time
		return
	if kite_phase != "none":
		step_motion(delta)
		update_flight(simulation_time - start_time)
	elif vault_phase == "prompt":
		# Production supplies monotonic wall time separately from fixed physics steps.
		# Standalone model tests default to the provided elapsed delta.
		var real_delta := minf(delta if countdown_delta < 0 else countdown_delta, vault_left)
		step_motion((real_delta if countdown_delta < 0 else delta) * 0.08)
		vault_left = maxf(0.0, vault_left - real_delta)
		vault_elapsed += real_delta
		if vault_left <= 0.0:
			# Resume approach; damage is settled at physical contact, not at the distant prompt.
			vault_phase = "impact"
			vault_elapsed = 0.0
	elif vault_phase == "impact":
		var contact := distance
		for obstacle in obstacles:
			if obstacle.id == vault_id: contact = encounter_start(obstacle)
		var travel := maxf(0, contact - distance)
		var approach := minf(delta, travel / speed)
		step_motion(approach)
		vault_elapsed += approach
		if not dead and approach >= travel / speed - 0.000001:
			distance = contact
			for obstacle in obstacles:
				if obstacle.id == vault_id: obstacle.hit = true
			vault_phase = "return"
			vault_elapsed = 0.0
			collisions += 1
			recovery_left = 1.6
			apply_damage(1, "vault_timeout")
	elif vault_phase == "jump":
		vault_elapsed = minf(JUMP_DURATION, vault_elapsed + delta)
		var target := lerpf(jump_start, jump_end, vault_elapsed / JUMP_DURATION)
		step_motion(delta, target - distance)
		if vault_elapsed >= JUMP_DURATION:
			vault_phase = "return"
			vault_elapsed = 0.0
	elif vault_phase == "return":
		step_motion(delta)
		vault_elapsed += delta
		if vault_elapsed >= 0.7: vault_phase = "none"
	else:
		var pending: Dictionary = {}
		for obstacle in obstacles:
			if obstacle.kind == "vault_log" and not obstacle.hit:
				pending = obstacle
				break
		var normal_delta := delta
		var reaches_prompt := false
		if not pending.is_empty():
			var until_prompt := maxf(0.0, (float(pending.distance) - VAULT_TRIGGER - distance) / (speed * (0.55 if recovery_left > 0 else 1.0)))
			normal_delta = minf(delta, until_prompt)
			reaches_prompt = until_prompt <= delta
		step_motion(normal_delta)
		if not dead and not choosing_route and reaches_prompt and kite_phase == "none" and wing_flight < 0 and island_retry_left <= 0.0:
			# Exact boundary avoids a float32 Vector2 rounding stall on long runs.
			distance = float(pending.distance) - VAULT_TRIGGER
			vault_phase = "prompt"
			vault_id = pending.id
			# Required action is drawn once and persisted. Menus never reroll it.
			vault_action = ["look_left", "look_right", "clench"][rng.randi_range(0, 1 if vault_mode == 1 else 2)]
			vault_left = vault_seconds
			vault_elapsed = 0.0
			if delta > normal_delta:
				# Do not charge a newly shown prompt for wall time spent before it existed.
				step(delta - normal_delta, -1.0 if countdown_delta < 0 else 0.0)
	last_step_delta = simulation_time - start_time

func wings_between(from: float, to: float, include_collected: bool = false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if to < Route.SNOW_WING_ROW or from >= Route.STARS_BEGIN:
		return result
	for island: int in Route.CROSSINGS:
		for token in Route.wings(island, difficulty, rng.seed,branch):
			if not include_collected and token.id == wing_pickup_id:
				continue
			if token.distance >= from and token.distance <= to:
				result.append(token)
	return result

func _step_island_motion(delta: float) -> void:
	simulation_time += delta
	if island_retry_left > 0.0:
		island_retry_left = maxf(0.0, island_retry_left - delta)
		if island_retry_left <= 0.0:
			distance = Route.wing_retry_at(Route.wing_zone(distance))
			player_x = 0.0
			lane = 1
			recovery_left = 0.0
			wing_changed.emit("return")
		return
	var landing := Route.landing_at(wing_flight)
	var pace := 17.5 if is_volcano else (11.5 if wing_flight == Route.ISLAND_COUNT - 1 else WING_SPEED)
	distance = minf(landing, distance + pace * delta)
	player_x = move_toward(player_x, 0.0, 1.7 * delta)
	lane = 1
	fill_ahead()
	if distance >= landing:
		wing_flight = -1
		wing_pickup_id = -1
		if is_volcano and distance >= Route.STARS_BEGIN:
			_clear_cold()
		wing_changed.emit("land")

func _launch_or_fall(island: int) -> void:
	distance = Route.launch_at(island)
	vault_phase = "none"
	thorn_contact = false
	recovery_left = 0.0
	if wing_owned == island:
		wing_owned = -1
		wing_flight = island
		wing_changed.emit("launch")
	else:
		kite_phase = "none"
		kite_until = 0.0
		kite_height = 0.0
		collisions += 1
		island_retry_left = WING_RETRY_TIME
		apply_damage(1, "island_gap")
		if not dead:
			wing_changed.emit("miss")

func step_motion(delta: float, travel_override: float = -1.0) -> void:
	if dead or delta <= 0.0 or not is_finite(delta):
		return
	var previous := Vector2(player_x, distance)
	var start_time := simulation_time
	var flying := kite_phase != "none"
	var pace := 0.55 if recovery_left > 0.0 and not flying else 1.0
	var current := Vector2(move_toward(player_x, lane_x(lane), LANE_CHANGE_SPEED * delta),
		distance + (speed * pace * delta if travel_override < 0 else travel_override))
	fill_ahead(current.y + VIEW_DISTANCE)
	recovery_left = maxf(0.0, recovery_left - delta)
	thorn_feedback_left = maxf(0.0, thorn_feedback_left - delta)
	var events: Array[Dictionary] = []
	var opens_fork := branch == Route.Branch.UNCHOSEN and not choosing_route and previous.y <= Route.FORK_PROMPT and current.y >= Route.FORK_PROMPT and current.y > previous.y
	if opens_fork:
		events.append({"t":(Route.FORK_PROMPT-previous.y)/(current.y-previous.y),"type":"fork","priority":4})
	for island: int in Route.CROSSINGS:
		var lip := Route.launch_at(island)
		if previous.y <= lip and current.y >= lip and current.y > previous.y:
			events.append({"t":(lip-previous.y)/(current.y-previous.y), "type":"island_lip","island":island,"priority":4})
			break
	for token in wings_between(previous.y - 1.2, current.y + 1.2):
		var center := Vector2(lane_x(token.lane), token.distance)
		var half := Vector2(1.7 if int(token.island) == Route.SNOW_WING else 1.07, 1.20)
		var interval := swept_interval(previous, current, center-half, center+half)
		if interval.x >= 0.0:
			events.append({"t":interval.x,"type":"wing","wing":token,"priority":3})
	var thorn_intervals: Array[Vector2] = []
	var row_crossings: Dictionary = {}
	for obstacle in obstacles:
		if flying:
			if obstacle.kind == "vault_log" and encounter_end(obstacle) < current.y: obstacle.hit = true
			continue
		if obstacle.kind == "vault_log": continue
		if bool(obstacle.hit) and str(obstacle.kind) != "thorns":
			continue
		var half := Vector2(width_of(obstacle) * 0.5 + PLAYER_HALF_WIDTH,
			depth_of(obstacle) * 0.5 + PLAYER_HALF_DEPTH)
		var center := Vector2(center_x(obstacle), float(obstacle.distance))
		var interval := swept_interval(previous, current, center - half, center + half)
		if interval.x < 0.0:
			continue
		if str(obstacle.kind) != "thorns":
			events.append({"t": interval.x, "type": "solid", "obstacle": obstacle, "priority": 0})
			continue
		thorn_intervals.append(interval)
		var depth := depth_of(obstacle)
		for row in range(ThornLayout.row_count(depth)):
			var at := encounter_start(obstacle) + ThornLayout.row_offset(row, depth)
			var t := (at - previous.y) / maxf(current.y - previous.y, 0.000001)
			if t <= 0.000001 or t > 1.0 + 0.000001:
				continue
			if t >= interval.x - 0.000001 and t <= interval.y + 0.000001:
				# Adjacent lanes/overlapping copies of one row count only once.
				row_crossings[roundi(at * 100000.0)] = clampf(t, 0.0, 1.0)
	thorn_intervals.sort_custom(func(a: Vector2, b: Vector2): return a.x < b.x)
	var merged: Array[Vector2] = []
	for interval in thorn_intervals:
		if merged.is_empty() or interval.x > merged[-1].y + 0.000001:
			merged.append(interval)
		else:
			merged[-1].y = maxf(merged[-1].y, interval.y)
	var remains_in_thorns := false
	if merged.is_empty() and thorn_contact:
		events.append({"t": 0.0, "type": "thorn_exit", "priority": 2})
	for i in range(merged.size()):
		var interval := merged[i]
		var entering := i > 0 or interval.x > 0.000001 or not thorn_contact
		if entering:
			events.append({"t": interval.x, "type": "thorn_enter", "priority": 0})
		for t in row_crossings.values():
			if t >= interval.x - 0.000001 and t <= interval.y + 0.000001:
				if not entering or t > interval.x + 0.000001:
					events.append({"t": t, "type": "thorn_row", "priority": 1})
		if interval.y < 1.0 - 0.000001:
			events.append({"t": interval.y, "type": "thorn_exit", "priority": 2})
		else:
			remains_in_thorns = true
	for coin in coins:
		if coin.collected:
			continue
		var center := Vector2(lane_x(int(coin.lane)), float(coin.distance))
		var half := Vector2(0.72, 0.65)
		var interval := swept_interval(previous, current, center - half, center + half)
		if interval.x >= 0.0 and not flying:
			events.append({"t": interval.x, "type": "coin", "coin": coin, "priority": 3})
		var magnetic := Vector2(6.8, 6.0)
		interval = swept_interval(previous, current, center - magnetic, center + magnetic)
		if interval.x >= 0.0:
			events.append({"t": interval.x, "type": "magnetic_coin", "coin": coin, "priority": 3})
	for pickup in pickups:
		if pickup.collected or flying: continue
		var center := Vector2(lane_x(int(pickup.lane)), float(pickup.distance))
		var half := Vector2(0.85, 0.8)
		var interval := swept_interval(previous, current, center - half, center + half)
		if interval.x >= 0.0:
			events.append({"t": interval.x, "type": "pickup", "pickup": pickup, "priority": 3})
	if not flying and vault_phase != "jump":
		var sources := water_between(previous.y-1.0,current.y+1.0) if is_volcano else fires_between(previous.y-1.0,current.y+1.0)
		for fire in sources:
			var center := Vector2(lane_x(fire.lane), fire.distance)
			var half := Vector2(1.00, 1.00)
			var interval := swept_interval(previous, current, center - half, center + half)
			if interval.x >= 0.0:
				events.append({"t": interval.x, "type": "thermal_pickup", "item": fire, "priority": 3})
	# Chronological settlement also prevents pickups beyond a fatal impact.
	events.sort_custom(func(a: Dictionary, b: Dictionary):
		return a.priority < b.priority if a.t == b.t else a.t < b.t)
	for event in events:
		var point := previous.lerp(current, float(event.t))
		var event_time := start_time + delta * float(event.t)
		_advance_exposure(point, event_time)
		if dead:
			break
		player_x = point.x
		distance = point.y
		simulation_time = event_time
		if kite_phase != "none" and event.type in ["solid", "thorn_enter", "thorn_row", "thorn_exit"]: continue
		if kite_phase != "none" and event.type in ["pickup", "thermal_pickup"]: continue
		match str(event.type):
			"fork":
				fork_left = vault_seconds
				fork_changed.emit()
				break
			"wing":
				if wing_owned < 0:
					wing_owned = event.wing.island
					wing_pickup_id = event.wing.id
					wing_changed.emit("pickup")
			"island_lip":
				_launch_or_fall(event.island)
				break
			"solid":
				event.obstacle.hit = true
				collisions += 1
				recovery_left = 1.6
				collision.emit(str(event.obstacle.kind))
				apply_damage(1, str(event.obstacle.kind))
			"thorn_enter":
				thorn_rows_since_damage = 0
				hurt_from_thorns(delta * (1.0 - float(event.t)))
			"thorn_row":
				thorn_rows_since_damage += 1
				if thorn_rows_since_damage >= THORNS_PER_DAMAGE:
					thorn_rows_since_damage = 0
					hurt_from_thorns(delta * (1.0 - float(event.t)))
			"thorn_exit": thorn_rows_since_damage = 0
			"coin", "magnetic_coin":
				if not event.coin.collected and ((event.type == "coin" and kite_phase == "none") or (event.type == "magnetic_coin" and magnet_left > 0.0)):
					event.coin.collected = true
					coins_collected += 1
			"pickup":
				if not activate_pickup(str(event.pickup.kind)): continue
				event.pickup.collected = true
				if event.pickup.kind == "magnet":
					for coin in coins:
						if not coin.collected and absf(lane_x(coin.lane) - player_x) <= 6.8 and absf(coin.distance - distance) <= 6.0:
							coin.collected = true
							coins_collected += 1
			"thermal_pickup":
				exposure = maxf(0.0, exposure - FIRE_WARMTH)
				cold_damage_elapsed = 0.0
				warmth_until = simulation_time + 2.4
				if is_volcano:
					last_water_id = event.item.id
					water_collected.emit()
				else:
					last_fire_id = event.item.id
					fire_collected.emit()
		if dead:
			break
	var stopped_at_fork := opens_fork and choosing_route
	if not stopped_at_fork and not dead and wing_flight < 0 and island_retry_left <= 0.0:
		_advance_exposure(current, start_time + delta)
	if not stopped_at_fork and not dead and wing_flight < 0 and island_retry_left <= 0.0:
		player_x = current.x
		distance = current.y
		simulation_time = start_time + delta
	thorn_contact = remains_in_thorns and not dead
	var history := 68.0 if island_retry_left > 0.0 or Route.wing_zone(distance) >= 0 else 14.0
	while not obstacles.is_empty() and encounter_end(obstacles[0]) < distance - history:
		obstacles.pop_front()
	while not coins.is_empty() and float(coins[0].distance) < distance - history:
		coins.pop_front()
	while not pickups.is_empty() and float(pickups[0].distance) < distance - history:
		pickups.pop_front()

func hurt_from_thorns(time_after: float) -> void:
	thorn_damage_ticks += 1
	if apply_damage(1, "thorns"):
		thorn_feedback_left = maxf(thorn_feedback_left, maxf(0.0, 1.5 - time_after))

static func swept_interval(start: Vector2, finish: Vector2, low: Vector2, high: Vector2) -> Vector2:
	var movement := finish - start
	var entry := 0.0
	var leave := 1.0
	for axis in range(2):
		if absf(movement[axis]) < 0.000001:
			if start[axis] < low[axis] or start[axis] > high[axis]:
				return Vector2(-1, -1)
		else:
			var a := (low[axis] - start[axis]) / movement[axis]
			var b := (high[axis] - start[axis]) / movement[axis]
			entry = maxf(entry, minf(a, b))
			leave = minf(leave, maxf(a, b))
			if entry > leave:
				return Vector2(-1, -1)
	return Vector2(entry, leave)

static func swept_overlap(start: Vector2, finish: Vector2, low: Vector2, high: Vector2) -> bool:
	return swept_interval(start, finish, low, high).x >= 0.0

func upcoming() -> Dictionary:
	for obstacle in obstacles:
		if not obstacle.hit and encounter_end(obstacle) > distance + 2.0:
			return obstacle
	return {}

const SAVE_FIELDS := ["distance", "lane", "player_x", "collisions", "recovery_left",
	"next_obstacle_distance", "next_id", "previous_obstacle_end", "simulation_time",
	"thorn_rows_since_damage", "thorn_damage_ticks", "thorn_feedback_left", "thorn_contact",
	"obstacles", "coins", "next_coin_id", "coin_route_lane", "coins_collected", "skills_used",
	"difficulty", "max_health", "health", "dead", "pickups", "shield_until", "magnet_until",
	"vault_mode", "vault_seconds", "vault_phase", "vault_id", "vault_action", "vault_left", "vault_elapsed", "jump_start", "jump_end", "jump_camera_start",
	"hurt_until", "kite_phase", "kite_until", "kite_height", "kite_fall_elapsed", "next_pickup_distance", "pickup_cycle"]

func save_state() -> Dictionary:
	var result := {}
	for key in SAVE_FIELDS:
		var value: Variant = get(key)
		result[key] = value.duplicate(true) if value is Array else value
	result.rng_state = rng.state
	result.rng_seed = rng.seed
	result.course_revision = COURSE_REVISION
	result.thermal_course_speed = thermal_course_speed
	for key: String in COLD_SAVE_DEFAULTS:
		result[key] = get(key)
	for key: String in LOOP_SAVE_DEFAULTS:
		result[key] = get(key)
	for key: String in BRANCH_SAVE_DEFAULTS:
		result[key] = get(key)
	return result

static func valid_number(value: Variant, low: float, high: float) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) and float(value) >= low and float(value) <= high

static func valid_state(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for key in SAVE_FIELDS + ["rng_state", "rng_seed"]:
		if not data.has(key): return false
	if not valid_number(data.get("cold", 0.0), 0.0, COLD_LIMIT): return false
	if not valid_number(data.get("cold_damage_elapsed", 0.0), 0.0, COLD_DAMAGE_INTERVAL): return false
	if not valid_number(data.get("warmth_until", 0.0), 0.0, 1.0e12): return false
	if not valid_number(data.get("heat",0.0),0.0,COLD_LIMIT): return false
	if data.has("thermal_course_speed") and not valid_number(data.thermal_course_speed, 0.001, 1.0e6): return false
	var selected: Variant = data.get("branch", Route.Branch.UNCHOSEN)
	if typeof(selected) != TYPE_INT or selected not in [Route.Branch.UNCHOSEN,Route.Branch.SNOW,Route.Branch.VOLCANO]: return false
	var fork: Variant = data.get("fork_left",0.0)
	if not valid_number(fork,0.0,10.0) or (fork > 0.0 and selected != Route.Branch.UNCHOSEN): return false
	var water_id: Variant = data.get("last_water_id",-1)
	if typeof(water_id) != TYPE_INT or water_id < -1 or water_id > 20+Route.ISLAND_COUNT: return false
	var saved_lap: Variant = data.get("lap", 1)
	if typeof(saved_lap) != TYPE_INT or saved_lap < 1 or saved_lap > 100000000: return false
	for key in ["wing_owned", "wing_flight"]:
		var value: Variant = data.get(key, -1)
		if typeof(value) != TYPE_INT or value < -1 or value > Route.SNOW_WING: return false
	var wing_item: Variant = data.get("wing_pickup_id", -1)
	if typeof(wing_item) != TYPE_INT or wing_item < -1 or wing_item >= (Route.SNOW_WING + 1) * 4: return false
	var retry: Variant = data.get("island_retry_left", 0.0)
	if not valid_number(retry, 0.0, WING_RETRY_TIME): return false
	var fire_id: Variant = data.get("last_fire_id", -1)
	if typeof(fire_id) != TYPE_INT or fire_id < -1 or fire_id > 1000000000000: return false
	for key in ["distance", "next_obstacle_distance", "previous_obstacle_end", "simulation_time", "next_pickup_distance"]:
		if not valid_number(data[key], 0, 1.0e12): return false
	var carried: int = data.get("wing_owned", -1)
	var flight: int = data.get("wing_flight", -1)
	if data.get("course_revision", 1) == COURSE_REVISION:
		if carried >= 0 and (Route.wing_zone(data.distance) != carried or data.distance >= Route.launch_at(carried) or flight >= 0 or retry > 0.0):
			return false
		if flight >= 0 and (data.distance < Route.launch_at(flight) or data.distance >= Route.landing_at(flight) or retry > 0.0):
			return false
		if retry > 0.0:
			var island := Route.wing_zone(data.distance)
			if island < 0 or absf(data.distance - Route.launch_at(island)) > 0.001:
				return false
	for key in ["recovery_left", "thorn_feedback_left"]:
		if not valid_number(data[key], 0, 60): return false
	for key in ["lane", "coin_route_lane"]:
		if typeof(data[key]) != TYPE_INT or data[key] < 0 or data[key] > 2: return false
	# Vector2 simulation stores float32; the outer lane is 3.200000047... .
	if not valid_number(data.player_x, -LANE_WIDTH - 0.001, LANE_WIDTH + 0.001): return false
	for key in ["collisions", "next_id", "thorn_rows_since_damage", "thorn_damage_ticks", "next_coin_id", "coins_collected", "skills_used", "pickup_cycle"]:
		if typeof(data[key]) != TYPE_INT or data[key] < 0 or data[key] > 1000000000000: return false
	if data.thorn_rows_since_damage >= THORNS_PER_DAMAGE: return false
	if typeof(data.difficulty) != TYPE_INT or data.difficulty < 0 or data.difficulty >= DIFFICULTY_HEARTS.size(): return false
	if typeof(data.health) != TYPE_INT or typeof(data.max_health) != TYPE_INT or data.max_health != DIFFICULTY_HEARTS[data.difficulty]: return false
	if data.health < -1 or data.health > data.max_health: return false
	if data.max_health < 0 and data.health != -1: return false
	for key in ["dead", "thorn_contact"]:
		if typeof(data[key]) != TYPE_BOOL: return false
	if data.dead != (data.health == 0): return false
	if typeof(data.rng_state) != TYPE_INT or typeof(data.rng_seed) != TYPE_INT: return false
	for key in ["shield_until", "magnet_until", "jump_start", "jump_end"]:
		if not valid_number(data[key], 0, 1.0e12): return false
	if data.shield_until > data.simulation_time + SHIELD_DURATION + 0.001 or data.magnet_until > data.simulation_time + MAGNET_DURATION + 0.001: return false
	for key in ["hurt_until", "kite_until"]:
		if not valid_number(data[key], 0, 1.0e12): return false
	if data.hurt_until > data.simulation_time + 0.451 or data.kite_until > data.simulation_time + KITE_DURATION + 0.001: return false
	if data.kite_phase not in ["none", "rise", "cruise", "descent", "hold", "fall"]: return false
	if not valid_number(data.kite_height, 0, 4.401) or not valid_number(data.kite_fall_elapsed, 0, 2): return false
	if data.kite_phase == "none" and data.kite_height > 0: return false
	if data.kite_phase != "none" and data.vault_phase != "none": return false
	if not valid_number(data.jump_camera_start, 0, 1): return false
	if typeof(data.vault_mode) != TYPE_INT or data.vault_mode not in [0, 1, 2]: return false
	if not valid_number(data.vault_seconds, 6, 10) or not valid_number(data.vault_left, 0, data.vault_seconds): return false
	if not valid_number(data.vault_elapsed, 0, 60): return false
	if data.vault_phase not in ["none", "prompt", "jump", "impact", "return"]: return false
	if typeof(data.vault_id) != TYPE_INT or data.vault_id < -1: return false
	if data.vault_action not in ["", "look_left", "look_right", "clench"]: return false
	if data.vault_phase != "none" and (data.vault_id < 0 or data.vault_action.is_empty()): return false
	if data.vault_phase == "prompt" and data.vault_mode == 0: return false
	if data.vault_phase == "prompt" and (data.vault_left <= 0 or (data.vault_mode == 1 and data.vault_action == "clench")): return false
	if data.vault_phase == "jump" and (data.jump_end <= data.jump_start or data.vault_elapsed > JUMP_DURATION): return false
	if not data.obstacles is Array or data.obstacles.size() > 256: return false
	var ids := {}
	var previous := -INF
	for item in data.obstacles:
		if not item is Dictionary: return false
		for key in ["id", "lane", "distance", "kind", "hit"]:
			if not item.has(key): return false
		if typeof(item.id) != TYPE_INT or item.id < 0 or ids.has(item.id): return false
		ids[item.id] = true
		if not valid_number(item.distance, 0, 1.0e12) or item.distance < previous: return false
		previous = item.distance
		if item.kind not in ["rock", "log", "thorns", "vault_log", "lava_pool"] or typeof(item.hit) != TYPE_BOOL: return false
		if not item.get("lanes", [item.lane]) is Array: return false
		var lanes: Array = item.get("lanes", [item.lane])
		if lanes.size() not in [1, 2, 3] or (lanes.size() == 3 and (item.kind != "vault_log" or lanes != [0, 1, 2])): return false
		if item.kind == "vault_log" and lanes != [0, 1, 2]: return false
		for index in lanes:
			if typeof(index) != TYPE_INT or index < 0 or index > 2: return false
		if lanes.size() == 2 and lanes[1] != lanes[0] + 1: return false
		if typeof(item.lane) != TYPE_INT or item.lane != lanes[0]: return false
		for key in ["width", "depth", "height"]:
			if not valid_number(item.get(key, 2.3), 0.01, 1000): return false
		if typeof(item.get("variant", 0)) != TYPE_INT or item.get("variant", 0) < 0: return false
	if not data.coins is Array or data.coins.size() > 1024: return false
	ids.clear()
	previous = -INF
	for token in data.coins:
		if not token is Dictionary: return false
		for key in ["id", "lane", "distance", "collected"]:
			if not token.has(key): return false
		if typeof(token.id) != TYPE_INT or token.id < 0 or ids.has(token.id): return false
		ids[token.id] = true
		if typeof(token.lane) != TYPE_INT or token.lane < 0 or token.lane > 2: return false
		if typeof(token.collected) != TYPE_BOOL or not valid_number(token.distance, 0, 1.0e12): return false
		if token.distance < previous: return false
		previous = token.distance
	if data.vault_phase != "none":
		var found := false
		for obstacle in data.obstacles:
			if obstacle.id == data.vault_id and obstacle.kind == "vault_log":
				found = true
				if data.vault_phase == "prompt" and (obstacle.hit or data.distance < obstacle.distance - VAULT_TRIGGER - 0.001 or data.distance >= encounter_start(obstacle)): return false
				if data.vault_phase == "jump":
					if not obstacle.hit or absf(data.jump_end - encounter_end(obstacle) - 7.0) > 0.001: return false
					if data.distance < data.jump_start - 0.001 or data.distance > data.jump_end + 0.001: return false
		if not found: return false
	if not data.pickups is Array or data.pickups.size() > 256: return false
	ids.clear()
	previous = -INF
	for token in data.pickups:
		if not token is Dictionary: return false
		if typeof(token.get("id")) != TYPE_INT or token.id < 0 or ids.has(token.id): return false
		ids[token.id] = true
		if token.get("kind") not in ["shield", "magnet", "kite"]: return false
		if typeof(token.get("lane")) != TYPE_INT or token.lane not in [0, 1, 2]: return false
		if typeof(token.get("collected")) != TYPE_BOOL or not valid_number(token.get("distance"), 0, 1.0e12): return false
		if token.distance < previous: return false
		previous = token.distance
	return true

func restore_state(data: Variant) -> bool:
	if not valid_state(data): return false
	# Validate everything before modifying any live state.
	for key in SAVE_FIELDS:
		if key == "obstacles": obstacles.assign(data.obstacles.duplicate(true))
		elif key == "coins": coins.assign(data.coins.duplicate(true))
		elif key == "pickups": pickups.assign(data.pickups.duplicate(true))
		else: set(key, data[key])
	rng.seed = data.rng_seed
	rng.state = data.rng_state
	for key: String in COLD_SAVE_DEFAULTS:
		set(key, data.get(key, COLD_SAVE_DEFAULTS[key]))
	for key: String in LOOP_SAVE_DEFAULTS:
		set(key, data.get(key, LOOP_SAVE_DEFAULTS[key]))
	thermal_course_speed = float(data.get("thermal_course_speed", LEGACY_COURSE_SPEED * (1.0 + LAP_SPEED_STEP * mini(3, lap - 1))))
	for key: String in BRANCH_SAVE_DEFAULTS:
		set(key,data.get(key,BRANCH_SAVE_DEFAULTS[key]))
	if not data.has("branch") and distance >= Route.FORK_PROMPT:
		branch = Route.Branch.SNOW
	if data.get("course_revision", 1) != COURSE_REVISION or (not data.has("branch") and distance < Route.FORK_PROMPT):
		_migrate_old_route()
	if distance >= (Route.STARS_BEGIN if is_volcano else Route.SNOW_LIP):
		_clear_cold()
	return true

func _migrate_old_route() -> void:
	wing_owned = -1
	wing_pickup_id = -1
	wing_flight = -1
	island_retry_left = 0.0
	last_fire_id = -1
	distance = minf(distance, Route.GATE_DISTANCE - 17.0)
	var island := Route.wing_zone(distance)
	if island >= 0 and distance >= Route.launch_at(island):
		distance = Route.wing_retry_at(island)
		lane = 1
		player_x = 0.0
	var zones := _pickup_clear_zones(_fixed_pickups())
	obstacles = obstacles.filter(func(obstacle: Dictionary):
		var at: float = obstacle.distance
		if at >= Route.GATE_DISTANCE - Route.FINISH_CLEARANCE:
			return false
		return is_equal_approx(at, Route.safe_obstacle_center(at, depth_of(obstacle) * 0.5 + PLAYER_HALF_DEPTH, zones)))
	coins = coins.filter(func(token: Dictionary):
		var island_id := Route.wing_zone(token.distance)
		return token.distance < Route.GATE_DISTANCE - Route.FINISH_CLEARANCE and not _pickup_overlaps(token.distance) and (island_id < 0 or token.distance < Route.launch_at(island_id)-10.0))
	pickups = pickups.filter(func(token: Dictionary):
		var island_id := Route.wing_zone(token.distance)
		return token.distance < Route.GATE_DISTANCE - Route.FINISH_CLEARANCE and not _pickup_overlaps(token.distance) and (island_id < 0 or token.distance < Route.launch_at(island_id)-10.0))
	if vault_phase != "none" and not obstacles.any(func(obstacle: Dictionary): return obstacle.id == vault_id):
		vault_phase = "none"
		vault_id = -1
