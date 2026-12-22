extends SceneTree

const Model = preload("res://game/run_model.gd")
const Route = preload("res://game/paper_route.gd")

var failures := 0
var fail_kinds := {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_expect(Model.SPEED > 0 and Model.OBSTACLE_SPACING > 0,"valid speed and obstacle interval")
	var layouts := 0
	var minimum_items := 99
	var minimum_coins := 999
	var minimum_lake_hazards := 99
	for seed in 64:
		for branch in [Route.Branch.SNOW,Route.Branch.VOLCANO]:
			for difficulty in [2,4]:
				for lap in [1,4]:
					var game := Model.new()
					game.reset(seed,difficulty,lap)
					game.branch = branch
					game.fill_ahead(Route.GATE_DISTANCE)
					var label := "seed %d branch %d difficulty %d lap %d" % [seed,branch,difficulty,lap]
					var counts := _check_layout(game,label)
					minimum_items = mini(minimum_items,counts.x)
					minimum_coins = mini(minimum_coins,counts.y)
					if branch==Route.Branch.VOLCANO:
						minimum_lake_hazards = mini(minimum_lake_hazards,counts.z)
					layouts += 1
	_check_real_pickup()
	print("PAPER_DENSE_ROUTE: ",layouts," layouts; minimum skill pickups ",minimum_items,
		"; minimum coins ",minimum_coins,"; minimum lake hazards ",minimum_lake_hazards,"; ",failures," failures")
	quit(0 if failures==0 else 1)


func _check_layout(game: Model,label: String) -> Vector3i:
	var fixed := game._fixed_pickups()
	var lead := game.speed*(2.0*Model.MIN_ACTION_INTERVAL+Model.LANE_WIDTH/Model.LANE_CHANGE_SPEED)+3.0
	var thermal_end := Route.SNOW_LIP if not game.is_volcano else Route.STARS_BEGIN
	var thermal := game.water_between(Route.SNOW_PASS_BEGIN,thermal_end) if game.is_volcano else (
		game.fires_between(Route.SNOW_PASS_BEGIN,thermal_end))
	var heat_budget := ((Route.SNOWFIELD_BEGIN-Route.SNOW_PASS_BEGIN)*2.6 +
		(Route.SNOW_WING_ROW-22.0-Route.SNOWFIELD_BEGIN)*4.2)/game.speed
	var exposure_step := 40.0 if game.difficulty>=3 else 30.0
	var water_on_islands := Route.ISLAND_COUNT if game.is_volcano else 0
	_expect(is_equal_approx(game.thermal_course_speed,game.speed) and
		thermal.size()==water_on_islands+floori(heat_budget/exposure_step),"thermal cadence",label)
	var obstacles_by_id := {}
	var previous_end := -INF
	var lake := 0
	for obstacle in game.obstacles:
		obstacles_by_id[obstacle.id] = obstacle
		var start := Model.encounter_start(obstacle)
		var end := Model.encounter_end(obstacle)
		var mask := Model.lane_mask(Model.lanes_of(obstacle))
		var reaction := game.speed * (Model.RECOVERY_BUFFER + Model.MIN_ACTION_INTERVAL*Model.worst_required_actions(mask) + Model.LANE_WIDTH/Model.LANE_CHANGE_SPEED)
		var required := maxf(Model.OBSTACLE_SPACING,Model.VAULT_APPROACH_TIME*game.speed if mask==Model.ALL_LANES else reaction)
		_expect(start+0.001-previous_end>=required,"safe obstacle reaction gap",label)
		previous_end = end
		_expect(not Route.gap_tile(floori(obstacle.distance/Route.TILE_LENGTH)),"obstacle on land",label)
		lake += int(obstacle.kind=="lava_pool" and obstacle.distance>=Route.RUINS_BEGIN)
		for site in fixed:
			var tail := 8.0
			if mask==Model.ALL_LANES:
				tail = Model.VAULT_TRIGGER+3.0
			else:
				var moves := Model.actions_to_clear(site.lane,mask)
				if moves > 0:
					tail = maxf(tail,game.speed*(Model.MIN_ACTION_INTERVAL*moves+Model.LANE_WIDTH/Model.LANE_CHANGE_SPEED)+2.0)
			_expect(end<site.distance-lead or start>site.distance+tail,"time to take and leave required pickup",label)
	var prior_item := -INF
	_expect(not game.pickups.is_empty() and not game.coins.is_empty(),"coins and optional items remain available",label)
	for item in game.pickups:
		var obstacle: Dictionary = obstacles_by_id[item.id]
		_expect(item.lane not in Model.lanes_of(obstacle) and (is_equal_approx(item.distance,Model.encounter_start(obstacle)-10.0)
			or is_equal_approx(item.distance,obstacle.distance)),"item appears in the open bypass lane",label)
		_expect(item.distance-prior_item>=game.speed*75.0-Model.OBSTACLE_SPACING*0.5-0.001,"item cadence independent of obstacle count",label)
		prior_item = item.distance
		_check_loot_site(item,4.0,fixed,lead,label)
	var previous_coin := -INF
	for coin in game.coins:
		_check_loot_site(coin,0.65,fixed,lead,label)
		_expect(coin.distance>=previous_coin,"sorted coin trail",label)
		previous_coin = coin.distance
		for item in game.pickups:
			_expect(absf(item.distance-coin.distance)>=4.0,"clear space around skill icon",label)
		for obstacle in game.obstacles:
			_expect(coin.lane not in Model.lanes_of(obstacle) or coin.distance+0.65<Model.encounter_start(obstacle)
				or coin.distance-0.65>Model.encounter_end(obstacle),"coin trail avoids blocked lanes",label)
	var snapshot := game.save_state()
	var saved := Model.new()
	_expect(saved.restore_state(snapshot) and saved.save_state()==snapshot,"save/restore preserves generated layout",label)
	return Vector3i(game.pickups.size(),game.coins.size(),lake)


func _check_loot_site(item: Dictionary,padding: float,fixed: Array[Dictionary],lead: float,label: String) -> void:
	_expect(not Route.gap_tile(floori(item.distance/Route.TILE_LENGTH)),"loot stays on land",label)
	for zone: Vector2 in Route.QUIET_ZONES:
		_expect(item.distance+padding<zone.x or item.distance-padding>zone.y,"loot leaves transitions clear",label)
	for site in fixed:
		_expect(item.distance+padding<site.distance-lead or item.distance-padding>site.distance+8.0,
			"loot leaves required pickups clear",label)


func _check_real_pickup() -> void:
	var game := Model.new()
	game.reset(213,2)
	game.branch = Route.Branch.SNOW
	game.fill_ahead(Route.GATE_DISTANCE)
	var item: Dictionary = game.pickups.front()
	game.distance = item.distance-9.0
	game.lane = item.lane
	game.player_x = Model.lane_x(game.lane)
	for i in ceili(10.0/game.speed*30.0): game.step(1.0/30.0)
	_expect(game.skills_used==1 and game.is_effect_active(item.kind) and item.collected and game.collisions==0,
		"player can collect a skill through the live simulation before its obstacle")


func _expect(ok: bool,message: String,label: String = "") -> void:
	if ok: return
	failures += 1
	if fail_kinds.has(message): return
	fail_kinds[message] = true
	printerr("FAILED: ",message," ",label)
