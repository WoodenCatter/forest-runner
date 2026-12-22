extends Node3D
const Model = preload("res://game/run_model.gd")
const Route = preload("res://game/paper_route.gd")
const Actions = preload("res://game/action_input.gd")
const Forest = preload("res://game/paper_session_world.gd")
const HomeDemo = preload("res://game/paper_home_demo.gd")
const Hud = preload("res://game/paper_hud.gd")
const Store = preload("res://game/save_store.gd")
const Sound = preload("res://game/paper_audio.gd")
const Pets = preload("res://game/pet_catalog.gd")
enum Mode { HOME, RUNNING, PAUSED, RESUMING, GAME_OVER, INTRO, DYING }
const INTRO_DURATION := 2.0
const AUTOSAVE_INTERVAL := 5.0
const GATE_FADE_IN := 1.10
const GATE_FADE_OUT := 1.25
const FIRE_FADE_IN := 2.40
const FIRE_FADE_OUT := 2.05
const FIRE_FADE_APPROACH := 8.0
const DEFAULT_SCAN_INTERVAL_MS := 1500
const MIN_SCAN_INTERVAL_MS := 1100
const MAX_SCAN_INTERVAL_MS := 3000

var model := Model.new()
var actions: Node
var world: Node3D
var home_demo := HomeDemo.new()
var hud: CanvasLayer
var sound := Sound.new()
var mode := Mode.HOME
var page := "home"
var has_run := false
var navigation: Array[Dictionary] = []
var scan_interval_ms := DEFAULT_SCAN_INTERVAL_MS
var automatic_scan := true
var resume_left := 0.0
var focused := true
var selected_difficulty := 2
var storage := Store.new()
var wallet := 0
var records: Dictionary = {}
var inventory: Dictionary = {"shield": 0, "magnet": 0, "kite": 0}
var owned_pets: Array = []
var equipped_pet := ""
var pet_offer := ""
const ITEM_NAMES := {"shield": "护盾", "magnet": "吸金石", "kite": "竹蜻蜓"}
const ITEM_PRICES := {"shield": 200, "magnet": 200, "kite": 300}
var menu_notice := ""
var pending_transaction := ""
var transaction_error := ""
var credited_run_coins := 0
var run_id := ""
var save_timer := 0.0
var last_save_error := ""
var intro_elapsed := 0.0
var new_start_pending := false
# The home scenery has its own clock and never steps the resumable run.
var showing_home := false
var saved_game_pose: Dictionary = {}
var vault_option := 1
var vault_wait := 7.0
var urgent_save := false
var monotonic_usec: Callable = Time.get_ticks_usec
var last_run_usec := -1
var gate_white := 0.0
var gate_tint := Color.WHITE
var leaving_gate := false
var gate_fade_out := GATE_FADE_OUT

func _ready() -> void:
	get_tree().auto_accept_quit = false
	var profile := storage.load_profile()
	last_save_error = storage.last_error
	wallet = profile.wallet
	records = profile.records.duplicate(true)
	inventory = profile.inventory.duplicate(true)
	owned_pets = profile.get("owned_pets", []).duplicate()
	equipped_pet = profile.get("equipped_pet", "")
	selected_difficulty = profile.settings.difficulty
	scan_interval_ms = profile.settings.scan_interval_ms
	vault_option = profile.settings.get("vault_mode", 1)
	vault_wait = profile.settings.get("vault_seconds", 7.0)
	model.set_vault_options(vault_option, vault_wait)
	model.reset()
	if profile.active_run != null:
		model.restore_state(profile.active_run.model)
		has_run = true
		run_id = profile.active_run.id
		credited_run_coins = profile.active_run.credited_coins
	actions = Actions.new()
	add_child(actions)
	actions.action_received.connect(handle_action)
	actions.headset_disconnected.connect(on_host_disconnected)
	world = Forest.new()
	add_child(world)
	add_child(home_demo)
	home_demo.assemble(world.land)
	_sync_equipped_pet()
	hud = Hud.new()
	add_child(hud)
	add_child(sound)
	hud.enable_touch_actions(DisplayServer.is_touchscreen_available() and not is_instance_valid(actions.host_bridge))
	hud.action_requested.connect(actions.local_action)
	hud.menu_selected.connect(handle_menu)
	model.damage_requested.connect(on_damage_requested)
	model.fire_collected.connect(_on_fire_collected)
	model.water_collected.connect(_on_fire_collected)
	model.fork_changed.connect(func(): urgent_save = true)
	model.wing_changed.connect(func(state: String):
		if state == "pickup": sound.cue("warmth")
		urgent_save = true)
	model.died.connect(finish_run)
	model.effect_changed.connect(func(kind: String):
		urgent_save = true
		if kind == "blocked": world.block_flash_left = 0.5)
	model.effect_changed.connect(func(kind: String):
		if kind == "retry": hud.vault_prompt.retry_left = 0.6)
	if has_run: world.restore_pose(profile.active_run)
	hud.update_stats(model)
	show_home(false)
	apply_host_settings(actions.read_host_settings())
	if storage.load_status == "recovered": save_game()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and actions != null and actions.keyboard(event):
		get_viewport().set_input_as_handled()

func handle_action(action: String) -> void:
	if not focused:
		return
	if mode == Mode.RUNNING and model.choosing_route:
		var now: int = monotonic_usec.call()
		if last_run_usec >= 0:
			model.step(0.0,maxf(0.0,float(now-last_run_usec)/1000000.0))
		last_run_usec = now
		if action == "clench":
			pause_run()
		elif model.choosing_route and action in ["look_left","look_right"]:
			model.choose_route(Route.Branch.SNOW if action == "look_left" else Route.Branch.VOLCANO)
			save_game()
		return
	if mode == Mode.RUNNING and model.vault_phase == "prompt":
		# Input can arrive before the next physics tick. Settle the true deadline first.
		var now: int = monotonic_usec.call()
		if last_run_usec >= 0:
			model.step(0.0, maxf(0, float(now - last_run_usec) / 1000000.0))
		last_run_usec = now
		if mode != Mode.RUNNING: return
		if model.vault_phase != "prompt":
			if action == "clench" and model.vault_mode != 2: pause_run()
			return
	match mode:
		Mode.RUNNING:
			if model.vault_phase != "none":
				if action == "clench" and model.vault_mode != 2:
					pause_run()
				elif model.vault_phase == "prompt":
					model.vault_input(action)
					if not model.dead: save_game()
				return
			match action:
				"look_left": model.change_lane(-1)
				"look_right": model.change_lane(1)
				"clench": pause_run()
		Mode.HOME, Mode.PAUSED, Mode.GAME_OVER:
			hud.menu_action(action)
		Mode.DYING:
			if page == "confirm_exit" or page == "save_error": hud.menu_action(action)
		Mode.RESUMING, Mode.INTRO:
			pass # Consume buffer inputs without queuing them.

func _process(delta: float) -> void:
	if hud == null:
		return
	hud.tick_scan(delta)
	if mode == Mode.RUNNING and focused:
		hud.vault_prompt.retry_left = maxf(0, hud.vault_prompt.retry_left - delta)
	if showing_home and mode == Mode.HOME and focused:
		home_demo.advance(delta)
	if mode == Mode.DYING and page == "dying" and focused:
		if world.advance_death(delta):
			mode = Mode.GAME_OVER
			page = "results"
			render_page("new")
	elif mode == Mode.INTRO and focused:
		var opening_delta := minf(delta, INTRO_DURATION - intro_elapsed)
		model.simulation_time += opening_delta # Opening animation only; no movement or effects exist yet.
		intro_elapsed = minf(INTRO_DURATION, intro_elapsed + delta)
		world.advance_start_run(opening_delta)
		world.sync_pet(model)
		world.orbit_start(intro_elapsed / INTRO_DURATION)
		if intro_elapsed >= INTRO_DURATION: begin_resume()
	elif mode == Mode.RESUMING and focused:
		if new_start_pending:
			var opening_delta := minf(delta, resume_left)
			model.simulation_time += opening_delta
			world.advance_start_run(opening_delta)
			world.sync_pet(model)
		resume_left = maxf(0.0, resume_left - delta)
		if resume_left <= 0.0:
			if new_start_pending: sound.cue("start")
			new_start_pending = false
			mode = Mode.RUNNING
			last_run_usec = monotonic_usec.call()
			hud.show_running()
		else:
			hud.show_countdown(resume_left)
	hud.update_stats(model)

func _physics_process(delta: float) -> void:
	if world == null:
		return
	if showing_home:
		last_run_usec = -1
		return
	var simulation_delta := delta if mode == Mode.RUNNING and focused else 0.0
	if simulation_delta > 0.0:
		var old_phase := model.vault_phase
		var now: int = monotonic_usec.call()
		var real_elapsed := simulation_delta if last_run_usec < 0 else maxf(0, float(now - last_run_usec) / 1000000.0)
		last_run_usec = now
		model.step(simulation_delta, real_elapsed)
		if not model.dead:
			_update_gate(simulation_delta)
		if old_phase != model.vault_phase: urgent_save = true
	else:
		last_run_usec = -1
	world.sync(model, model.last_step_delta if simulation_delta > 0.0 and not model.dead else 0.0)
	if mode in [Mode.RUNNING, Mode.PAUSED, Mode.RESUMING]: world.vault_camera(model)
	hud.update_vault(model, world.camera)
	if simulation_delta > 0.0:
		var earned := update_progress()
		if earned: sound.cue("coin")
		save_timer += simulation_delta
		if earned or urgent_save or save_timer >= AUTOSAVE_INTERVAL: save_game()

func _update_gate(delta: float) -> void:
	if leaving_gate:
		gate_white = maxf(0.0, gate_white-delta/gate_fade_out)
		leaving_gate = gate_white > 0.0
	elif model.distance >= Route.GATE_DISTANCE - (FIRE_FADE_APPROACH if model.is_volcano else 0.0):
		gate_tint = Color("#fff0d9") if model.is_volcano else Color.WHITE
		var fade_in := FIRE_FADE_IN if model.is_volcano else GATE_FADE_IN
		gate_fade_out = FIRE_FADE_OUT if model.is_volcano else GATE_FADE_OUT
		gate_white = minf(1.0, gate_white+delta/fade_in)
		if gate_white >= 1.0 and model.distance >= Route.GATE_DISTANCE:
			var gait: float = world.pose_state().position
			model.start_next_lap()
			world.reset_effects()
			world.opening = 5.0
			world.start_run_pose(gait)
			leaving_gate = true
			urgent_save = true
	hud.set_gate_white(smoothstep(0.0, 1.0, gate_white),gate_tint)

func update_progress() -> bool:
	var earned := maxi(0, model.coins_collected - credited_run_coins)
	wallet += earned
	credited_run_coins = model.coins_collected
	if model.difficulty > 0 and not records.is_empty():
		var record: Dictionary = records[str(model.difficulty)]
		record.distance = maxf(record.distance, model.total_distance)
		record.coins = maxi(record.coins, model.coins_collected)
	return earned > 0

func save_game() -> bool:
	update_progress()
	var profile := Store.fresh()
	profile.wallet = wallet
	profile.records = records.duplicate(true)
	profile.inventory = inventory.duplicate(true)
	profile.owned_pets = owned_pets.duplicate()
	profile.equipped_pet = equipped_pet
	profile.settings = {"difficulty": selected_difficulty, "automatic_scan": true, "scan_interval_ms": scan_interval_ms, "vault_mode": vault_option, "vault_seconds": vault_wait}
	if has_run and not model.dead:
		if run_id.is_empty(): run_id = Crypto.new().generate_random_bytes(12).hex_encode()
		profile.active_run = {"id": run_id, "credited_coins": credited_run_coins,
			"model": model.save_state(), "hit_left": saved_game_pose.hit_left if showing_home else world.hit_left,
			"animation": saved_game_pose.animation.duplicate(true) if showing_home else world.pose_state()}
	var saved := storage.write_profile(profile)
	last_save_error = storage.last_error
	save_timer = 0.0
	urgent_save = false
	return saved

func item(id: String, caption: String, enabled: bool = true) -> Dictionary:
	return {"id": id, "text": caption, "enabled": enabled}

func render_page(focus_id: String = "") -> void:
	var title := ""
	var copy := ""
	var entries: Array[Dictionary] = []
	match page:
		"home":
			title = "折纸林径"
			copy = "总金币 %d" % wallet
			entries = [item("new", "新游戏"), item("continue", "继续游戏", has_run),
				item("difficulty", "难度：%s" % Model.DIFFICULTY_NAMES[selected_difficulty]),
				item("shop", "商店"), item("pets", "更换宠物"), item("records", "历史记录"),
				item("settings", "设置"), item("exit", "退出游戏")]
			if has_run:
				copy += "\n已跑 %d 米 · %s" % [int(model.total_distance), Model.DIFFICULTY_NAMES[model.difficulty]]
			if not last_save_error.is_empty(): copy = last_save_error
		"records":
			title = "历史记录"
			entries = [item("back", "返回主菜单")]
		"results":
			title = "本次跑程"
			copy = "已跑 %d 米\n捡到金币 %d 枚\n使用技能 %d 次" % [int(model.total_distance), model.coins_collected, model.skills_used]
			entries = [item("new", "再来一局"), item("home", "返回主菜单"), item("exit", "退出游戏")]
		"paused":
			title = "稍作休息"
			copy = ""
			entries = [item("resume", "继续游戏"), item("items", "使用道具"), item("home", "返回主菜单"), item("new", "新游戏"), item("settings", "设置"), item("exit", "退出游戏")]
		"shop", "items":
			title = "森林商店" if page == "shop" else "使用道具"
			if page == "shop":
				copy = "金币 %d" % wallet
			elif model.vault_phase != "none":
				copy = "翻越期间暂不可用竹蜻蜓"
			for kind in ["shield", "magnet", "kite"]:
				var action: String = ("buy_" if page == "shop" else "use_") + kind
				var caption: String = "%s   %d 金  ·  ×%d" % [ITEM_NAMES[kind], ITEM_PRICES[kind], inventory[kind]] if page == "shop" else "%s  ·  ×%d" % [ITEM_NAMES[kind], inventory[kind]]
				entries.append(item(action, caption, _can_transact(action)))
			if page == "shop": entries.append(item("pet_shop", "飞行宠物"))
			entries.append(item("back", "返回"))
		"pet_shop":
			title = "飞行宠物"
			copy = "金币 %d" % wallet
			for kind: String in Pets.PETS:
				var offer: Dictionary = Pets.PETS[kind]
				var suffix := "已拥有" if kind in owned_pets else "%d 金" % offer.price
				entries.append(item("pet_offer_" + kind, "%s · %s" % [offer.name,suffix]))
			entries.append(item("back", "返回"))
		"pet_offer":
			var offer: Dictionary = Pets.PETS[pet_offer]
			title = offer.name
			copy = "金币 %d" % wallet
			if pet_offer in owned_pets:
				entries.append(item("pet_bought", "已拥有", false))
			else:
				var can_buy := _can_transact("buy_pet")
				var caption := "购买 · %d 金" if can_buy else "金币不足 · %d 金"
				entries.append(item("buy_pet", caption % offer.price, can_buy))
			entries.append(item("back", "返回飞行宠物"))
		"pets":
			title = "更换宠物"
			copy = "当前携带：%s" % Pets.label(equipped_pet)
			if not menu_notice.is_empty(): copy += "\n" + menu_notice
			entries = [item("equip_none", "不带宠物", not equipped_pet.is_empty())]
			for kind: String in Pets.PETS:
				if kind in owned_pets:
					entries.append(item("equip_pet_" + kind, Pets.label(kind), kind != equipped_pet))
			if owned_pets.size() < Pets.PETS.size(): entries.append(item("pet_shop", "去宠物商店"))
			entries.append(item("back", "返回主菜单"))
		"settings":
			title = "游戏设置"
			copy = ""
			entries = [item("vault_mode", "障碍翻越：%s" % Model.VAULT_MODES[vault_option]),
				item("vault_wait", "翻越等待：%d 秒" % int(vault_wait)),
				item("controls", "操作说明"), item("back", "返回")]
		"controls":
			title = "操作说明"
			copy = "自动前进，左右看换道，咬牙暂停。\n横跨三道的障碍按提示翻越。\n仅左右看模式下，翻越中也能咬牙暂停。\n护盾挡一次伤害，吸金石吸取附近金币。\n暂停可使用库存，竹蜻蜓可飞越地面障碍。\n菜单自动扫描，左右看切换方向，咬牙确认高亮项。\n键盘 ← / →，空格或 Enter 模拟动作。"
			entries = [item("back", "返回设置")]
		"confirm_transaction":
			var buying := pending_transaction.begins_with("buy_")
			var kind := pending_transaction.substr(4)
			title = "确认购买？" if buying else "确认使用？"
			if pending_transaction == "buy_pet":
				copy = "%s · %d 金币" % [Pets.PETS[pet_offer].name, Pets.PETS[pet_offer].price]
			elif buying:
				copy = "%s · %d 金币" % [ITEM_NAMES[kind], ITEM_PRICES[kind]]
			else:
				copy = "使用 1 个%s · 库存 ×%d" % [ITEM_NAMES[kind], inventory[kind]]
			if not transaction_error.is_empty(): copy += "\n" + transaction_error
			entries = [item("back", "取消"), item("commit_transaction", "确认购买" if buying else "确认使用",
				_can_transact(pending_transaction))]
		"confirm_new":
			title = "开始新游戏？"
			copy = "已跑 %d 米，重新开始将替换本局进度。" % int(model.total_distance)
			entries = [item("back", "取消，继续本局游戏"), item("new_confirmed", "确定，开始新游戏")]
		"save_error":
			title = "暂时无法保存"
			copy = "请重试，保存成功后再退出。"
			entries = [item("retry_save_exit", "重新保存并退出"), item("back", "返回游戏")]
		"confirm_exit":
			title = "退出游戏？"
			copy = "本局进度和金币会保存，下次可以继续。" if has_run else "金币与历史记录会保留。"
			entries = [item("back", "取消，留在游戏"), item("exit_confirmed", "确定退出游戏")]
	hud.show_menu(title, copy, entries, focus_id, mode != Mode.HOME, page == "home")
	hud.panel.configure(float(scan_interval_ms) / 1000.0, automatic_scan)
	if page == "records": hud.panel.show_records(wallet, records)
	elif page == "results": hud.panel.show_result_stats([int(model.total_distance), model.coins_collected, model.skills_used])
	elif page == "pet_offer": hud.panel.show_pet_preview(pet_offer, world.land.props.material)

func apply_host_scan_interval(interval_ms: int, automatic: bool = true) -> bool:
	# Matches Android ScanSettings in milliseconds; standalone defaults still work.
	if interval_ms < MIN_SCAN_INTERVAL_MS or interval_ms > MAX_SCAN_INTERVAL_MS:
		return false
	scan_interval_ms = interval_ms
	automatic_scan = automatic
	if hud != null:
		hud.panel.configure(float(interval_ms) / 1000.0, automatic_scan)
		save_game()
	return true

func apply_host_settings(settings: Dictionary) -> bool:
	var interval: Variant = settings.get("scan_interval_ms")
	if not (interval is int or interval is float) or not is_finite(interval) or interval != int(interval):
		return false
	var automatic: Variant = settings.get("automatic_scan", true)
	if not automatic is bool:
		return false
	return apply_host_scan_interval(int(interval), automatic)

func on_host_disconnected() -> void:
	# An explicit READY -> disconnected/stalled transition, never an inactivity timer.
	if mode in [Mode.RUNNING, Mode.RESUMING, Mode.INTRO]:
		pause_run()

func show_home(persist: bool = true) -> void:
	if persist: save_game()
	new_start_pending = false
	gate_white = 0.0
	leaving_gate = false
	hud.set_gate_white(0.0)
	if not showing_home:
		saved_game_pose = {"hit_left": world.hit_left, "animation": world.pose_state()}
		world.hide()
		home_demo.set_active(true)
	showing_home = true
	mode = Mode.HOME
	page = "home"
	navigation.clear()
	render_page("continue" if has_run else "new")

func _show_run_world() -> void:
	showing_home = false
	home_demo.set_active(false)
	world.show()
	world.camera.make_current()

func pause_run() -> void:
	if mode == Mode.RUNNING and (model.vault_phase == "prompt" or model.choosing_route) and last_run_usec >= 0:
		var now: int = monotonic_usec.call()
		model.step(0.0, maxf(0, float(now - last_run_usec) / 1000000.0))
	last_run_usec = -1
	new_start_pending = false
	if model.vault_phase == "none": world.reset_camera()
	save_game()
	mode = Mode.PAUSED
	page = "paused"
	navigation.clear()
	render_page("resume")

func push_page(next_page: String) -> void:
	navigation.append({"page": page, "focus": hud.panel.selected_id()})
	page = next_page
	render_page()

func pop_page() -> void:
	if page == "confirm_transaction":
		pending_transaction = ""
		transaction_error = ""
	if navigation.is_empty():
		if mode == Mode.HOME: show_home()
		elif mode == Mode.GAME_OVER:
			page = "results"
			render_page("new")
		else: pause_run()
		return
	var previous: Dictionary = navigation.pop_back()
	page = str(previous.page)
	if page == "home":
		show_home(false)
		hud.panel.select_id(str(previous.focus))
		return
	if page == "dying": hud.show_dying()
	else: render_page(str(previous.focus))

func handle_menu(id: String) -> void:
	if not focused or mode not in [Mode.HOME, Mode.PAUSED, Mode.GAME_OVER, Mode.DYING]:
		return
	if mode == Mode.DYING and page not in ["confirm_exit", "save_error"]:
		return
	# Validate the current page, including disabled entries, before any navigation.
	var allowed := false
	for entry in hud.panel.entries:
		if str(entry.id) == id and bool(entry.get("enabled", true)):
			allowed = true
			break
	if not allowed:
		return
	match id:
		"new":
			if has_run: push_page("confirm_new")
			else: restart()
		"continue", "resume":
			if has_run: begin_resume()
		"home": show_home()
		"difficulty":
			selected_difficulty = (selected_difficulty + 1) % Model.DIFFICULTY_NAMES.size()
			save_game()
			render_page("difficulty")
		"settings", "records": push_page(id)
		"shop", "items", "pet_shop": push_page(id)
		"pets":
			menu_notice = ""
			push_page(id)
		"buy_shield", "buy_magnet", "buy_kite", "buy_pet", "use_shield", "use_magnet", "use_kite":
			if _can_transact(id):
				pending_transaction = id
				transaction_error = ""
				push_page("confirm_transaction")
		"commit_transaction": _commit_transaction()
		"equip_none": _equip_pet("")
		"controls": push_page("controls")
		"back": pop_page()
		"vault_mode", "vault_wait":
			if id == "vault_mode": vault_option = (vault_option + 1) % Model.VAULT_MODES.size()
			else: vault_wait = 6.0 if vault_wait >= 10.0 else vault_wait + 1.0
			model.set_vault_options(vault_option, vault_wait)
			# If options change in the home overlay, refresh the saved camera/pose safely on continue.
			if vault_option == 0 and not showing_home: world.reset_camera()
			save_game()
			render_page(id)
		"exit": push_page("confirm_exit")
		"new_confirmed": restart()
		"exit_confirmed", "retry_save_exit": exit_game()
		_:
			if id.begins_with("pet_offer_"):
				pet_offer = id.trim_prefix("pet_offer_")
				push_page("pet_offer")
			elif id.begins_with("equip_pet_"):
				_equip_pet(id.trim_prefix("equip_pet_"))


func _can_transact(action: String) -> bool:
	if action == "buy_pet":
		return Pets.PETS.has(pet_offer) and pet_offer not in owned_pets and wallet >= Pets.PETS[pet_offer].price
	var kind := action.substr(4)
	if action.begins_with("buy_"):
		return wallet >= ITEM_PRICES[kind] and inventory[kind] < 999999
	return inventory[kind] > 0 and model.can_activate(kind)


func _commit_transaction() -> void:
	var action := pending_transaction
	if not _can_transact(action):
		pop_page()
		return
	update_progress()
	var old_wallet := wallet
	var old_inventory := inventory.duplicate()
	var old_pets := owned_pets.duplicate()
	var old_model: Dictionary = {}
	var kind := action.substr(4)
	if action == "buy_pet":
		wallet -= int(Pets.PETS[pet_offer].price)
		owned_pets.append(pet_offer)
	elif action.begins_with("buy_"):
		wallet -= int(ITEM_PRICES[kind])
		inventory[kind] += 1
	else:
		old_model = model.save_state()
		if not model.activate_pickup(kind):
			pop_page()
			return
		inventory[kind] -= 1
	if save_game():
		hud.update_stats(model)
		pop_page()
	else:
		wallet = old_wallet
		inventory = old_inventory
		owned_pets = old_pets
		if not old_model.is_empty(): model.restore_state(old_model)
		transaction_error = "保存失败，请重试"
		render_page("back")


func _equip_pet(kind: String) -> void:
	if not kind.is_empty() and kind not in owned_pets: return
	var previous := equipped_pet
	equipped_pet = kind
	if save_game():
		menu_notice = ""
		_sync_equipped_pet()
	else:
		equipped_pet = previous
		menu_notice = "保存失败，请重试"
	render_page("back" if menu_notice.is_empty() else ("equip_none" if kind.is_empty() else "equip_pet_" + kind))


func _sync_equipped_pet() -> void:
	home_demo.pet.wear(equipped_pet)
	home_demo.advance(0.0)
	world.pet.wear(equipped_pet)
	world.sync_pet(model)

func begin_resume() -> void:
	if not has_run or model.dead:
		return
	last_run_usec = -1
	if showing_home:
		_show_run_world()
		world.reset_effects()
		world.restore_pose(saved_game_pose)
	world.reset_camera()
	world.vault_camera(model)
	world.sync(model, 0.0)
	mode = Mode.RESUMING
	navigation.clear()
	resume_left = 3.0
	hud.show_countdown(resume_left)

func restart() -> void:
	update_progress()
	var preview_phase: float = home_demo.gait_fraction() if showing_home else world.pose_state().position
	_show_run_world()
	model.set_vault_options(vault_option, vault_wait)
	var new_seed := Crypto.new().generate_random_bytes(8).decode_s64(0) & 0x7fffffffffffffff
	if new_seed == model.rng.seed: new_seed ^= 1
	model.reset(new_seed, selected_difficulty)
	gate_white = 0.0
	leaving_gate = false
	hud.set_gate_white(0.0)
	credited_run_coins = 0
	run_id = Crypto.new().generate_random_bytes(12).hex_encode()
	has_run = true
	world.reset_effects()
	world.sync(model, 0.0)
	world.start_run_pose(preview_phase)
	new_start_pending = true
	intro_elapsed = 0.0
	mode = Mode.INTRO
	page = "intro"
	navigation.clear()
	world.orbit_start(0.0)
	hud.show_intro()
	hud.update_stats(model)
	save_game()

func _on_fire_collected() -> void:
	sound.cue("warmth")
	urgent_save = true

func on_damage_requested(_amount: int, source: String) -> void:
	world.show_hit()
	sound.cue("hit")
	if source in ["cold", "heat"]:
		urgent_save = true

func finish_run() -> void:
	mode = Mode.DYING
	page = "dying"
	has_run = false
	navigation.clear()
	world.show_death()
	hud.show_dying()
	hud.update_stats(model)
	save_game()

func request_exit() -> void:
	if hud == null:
		return
	if mode in [Mode.RUNNING, Mode.RESUMING, Mode.INTRO]:
		pause_run()
	if page != "confirm_exit" and page != "save_error":
		push_page("confirm_exit")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		request_exit()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		focused = false
		if hud != null:
			hud.panel.window_focused = false
		if actions != null:
			actions.clear_held_keys()
		if mode in [Mode.RUNNING, Mode.RESUMING, Mode.INTRO]:
			pause_run()
		elif hud != null:
			save_game()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		focused = true
		if hud != null:
			hud.panel.window_focused = true
			hud.panel.elapsed = 0.0

func exit_game() -> void:
	if save_game():
		if not actions.exit_to_host():
			get_tree().quit()
	elif page != "save_error":
		push_page("save_error")
	else:
		render_page("retry_save_exit")
