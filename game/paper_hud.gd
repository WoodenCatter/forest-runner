extends CanvasLayer
signal action_requested(action: String)
signal menu_selected(id: String)
const Style = preload("res://game/ui_style.gd")
const ScanMenu = preload("res://game/scan_menu.gd")
const HealthBar = preload("res://game/health_bar.gd")
const RecordPanel = preload("res://game/record_panel.gd")
const VaultPrompt = preload("res://game/vault_prompt.gd")
const Route = preload("res://game/paper_route.gd")
const Model = preload("res://game/run_model.gd")
const HUD_TOP := 24
const HUD_HEIGHT := 54
const HUD_MARGIN := 26
const HUD_FONT_SIZE := 21

var root: Control
var gameplay: Control
var distance_label: Label
var coin_label: Label
var lap_label: Label
var gate_white: ColorRect
var vault_prompt: Control
var health_bar: Control
var cold_plate: PanelContainer
var cold_label: Label
var cold_progress: ProgressBar
var cold_fill: StyleBoxFlat
var message: Label
var shade: ColorRect
var menu_center: CenterContainer
var panel: PanelContainer
var countdown: Label
var effect_list: VBoxContainer
var effect_rows: Dictionary = {}
var effect_labels: Dictionary = {}
var action_buttons: Array[Button] = []
var clench_button: Button
var standalone_touch := false
var running_controls := false
var clench_is_prompt := false

func _ready() -> void:
	root = Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Style.theme()
	gate_white = ColorRect.new()
	root.add_child(gate_white)
	gate_white.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gate_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_gate_white(0)
	gameplay = Control.new()
	root.add_child(gameplay)
	gameplay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gameplay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var metrics := HBoxContainer.new()
	gameplay.add_child(metrics)
	metrics.position = Vector2(HUD_MARGIN, HUD_TOP)
	metrics.size.y = HUD_HEIGHT
	metrics.add_theme_constant_override("separation", 18)
	distance_label = make_counter(metrics, 155, Color("#fff8e8"))
	coin_label = make_counter(metrics, 117, Color("#ffe0a0"))
	lap_label = make_counter(gameplay, 132, Color("#fff8e8"))
	lap_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	lap_label.offset_left = -HUD_MARGIN - 132
	lap_label.offset_right = -HUD_MARGIN
	lap_label.offset_top = HUD_TOP
	lap_label.offset_bottom = HUD_TOP + HUD_HEIGHT
	lap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lap_label.hide()
	build_effect_list()
	health_bar = HealthBar.new()
	gameplay.add_child(health_bar)
	health_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	health_bar.offset_left = -160
	health_bar.offset_right = 160
	health_bar.offset_top = HUD_TOP
	health_bar.offset_bottom = HUD_TOP + HUD_HEIGHT
	_build_cold_meter()
	_make_play_controls()
	vault_prompt = VaultPrompt.new()
	gameplay.add_child(vault_prompt)
	vault_prompt.hide()
	message = Style.label(gameplay, "", 25)
	message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	message.offset_left = -380
	message.offset_right = 380
	message.offset_top = -59
	message.offset_bottom = -20
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_color_override("font_color", Style.CREAM)
	message.add_theme_color_override("font_outline_color", Style.INK)
	message.add_theme_constant_override("outline_size", 6)
	shade = ColorRect.new()
	shade.color = Color(0.025, 0.065, 0.05, 0.72)
	root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_center = CenterContainer.new()
	shade.add_child(menu_center)
	menu_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel = ScanMenu.new()
	panel.custom_minimum_size.x = Style.MENU_WIDTH
	menu_center.add_child(panel)
	panel.chosen.connect(menu_selected.emit)
	panel.pointer_confirm.connect(pointer_select)
	countdown = Style.label(root, "", 52)
	countdown.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	countdown.offset_left = -300
	countdown.offset_right = 300
	countdown.offset_top = -80
	countdown.offset_bottom = 85
	countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	countdown.add_theme_color_override("font_color", Style.CREAM)
	countdown.add_theme_color_override("font_outline_color", Style.INK)
	countdown.add_theme_constant_override("outline_size", 11)
	countdown.hide()

func _build_cold_meter() -> void:
	cold_plate = PanelContainer.new()
	cold_plate.name = "ColdMeter"
	cold_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay.add_child(cold_plate)
	cold_plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	cold_plate.offset_left = -153
	cold_plate.offset_right = 153
	cold_plate.offset_top = HUD_TOP + HUD_HEIGHT + 8
	cold_plate.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 2)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cold_plate.add_child(stack)
	cold_label = Style.label(stack, "", 16)
	cold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cold_label.add_theme_color_override("font_outline_color", Color("#26304b"))
	cold_label.add_theme_constant_override("outline_size", 5)
	cold_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cold_progress = ProgressBar.new()
	cold_progress.max_value = Model.COLD_LIMIT
	cold_progress.step = 0.0
	cold_progress.show_percentage = false
	cold_progress.custom_minimum_size.y = 7.0
	cold_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#34435ddd")
	track.set_corner_radius_all(3)
	cold_fill = StyleBoxFlat.new()
	cold_fill.set_corner_radius_all(3)
	cold_progress.add_theme_stylebox_override("background", track)
	cold_progress.add_theme_stylebox_override("fill", cold_fill)
	stack.add_child(cold_progress)
	cold_plate.hide()

func _update_cold_meter(model: RefCounted) -> void:
	var hot := Route.is_hot(model.distance,model.branch)
	cold_plate.visible = (Route.is_cold(model.distance,model.branch) or hot) and not model.dead
	if not cold_plate.visible:
		return
	var full: bool = model.exposure >= Model.COLD_LIMIT
	var warming: bool = model.simulation_time < model.warmth_until
	var status := "拾取水源降温" if hot else "捡火种取暖"
	if warming:
		status = "水源已降温" if hot else "火种已取暖"
	elif full:
		status = "无敌模式" if model.max_health < 0 else ("正在受热伤害" if hot else "正在冻伤")
	var caption := "%s %d%%  ·  %s" % ["炎热" if hot else "寒冷",floori(model.exposure),status]
	if cold_label.text != caption:
		cold_label.text = caption
		cold_label.add_theme_color_override("font_color", Color("#e3f5ff") if (hot and warming) or (not hot and not (full or warming)) else Color("#ffd28c"))
		cold_fill.bg_color = Color("#f69b70") if full or hot else Color("#8ed0ed")
	cold_progress.value = model.exposure

func make_counter(parent: Control, width: float, color: Color) -> Label:
	var counter := Label.new()
	parent.add_child(counter)
	counter.custom_minimum_size.x = width
	counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	counter.add_theme_font_override("font", Style.FONT)
	counter.add_theme_font_size_override("font_size", HUD_FONT_SIZE)
	counter.add_theme_color_override("font_color", color)
	counter.add_theme_color_override("font_outline_color", Color("#272a3c"))
	counter.add_theme_constant_override("outline_size", 6)
	counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counter.clip_text = true
	counter.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return counter


func _fit_counter(counter: Label, value: String) -> void:
	if counter.text == value:
		return
	counter.text = value
	var pts := HUD_FONT_SIZE
	var font := counter.get_theme_font("font")
	while pts > 15 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, pts).x > counter.custom_minimum_size.x - 2:
		pts -= 1
	counter.add_theme_font_size_override("font_size", pts)


func _make_play_controls() -> void:
	clench_button = Style.button("咬牙")
	clench_button.custom_minimum_size.x = 118
	gameplay.add_child(clench_button)
	clench_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	clench_button.offset_left = -59
	clench_button.offset_right = 59
	clench_button.offset_top = -80
	clench_button.offset_bottom = -24
	clench_button.pressed.connect(func(): action_requested.emit("clench"))
	for i in 2:
		var button := Style.button("← 左" if i == 0 else "右 →")
		button.custom_minimum_size.x = 118
		gameplay.add_child(button)
		button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT if i == 0 else Control.PRESET_BOTTOM_RIGHT)
		button.offset_left = 24 if i == 0 else -142
		button.offset_right = 142 if i == 0 else -24
		button.offset_top = -80
		button.offset_bottom = -24
		var action := "look_left" if i == 0 else "look_right"
		button.pressed.connect(func(): action_requested.emit(action))
		action_buttons.append(button)
	_update_play_controls()


func enable_touch_actions(enabled: bool) -> void:
	standalone_touch = enabled
	_update_play_controls()


func _update_play_controls() -> void:
	clench_button.visible = running_controls and standalone_touch and clench_is_prompt
	for button in action_buttons:
		button.visible = running_controls and standalone_touch

func build_effect_list() -> void:
	effect_list = VBoxContainer.new()
	effect_list.name = "ActiveEffects"
	gameplay.add_child(effect_list)
	effect_list.position = Vector2(25, 98)
	effect_list.add_theme_constant_override("separation", 10)
	effect_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for kind in ["shield", "magnet", "kite"]:
		var row := HBoxContainer.new()
		row.name = kind
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		effect_list.add_child(row)
		var icon := TextureRect.new()
		icon.texture = load("res://assets/ui/pickup_%s.svg" % kind)
		icon.custom_minimum_size = Vector2(44, 44)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		var label := Label.new()
		label.custom_minimum_size.x = 108
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", distance_label.get_theme_font("font"))
		label.add_theme_font_size_override("font_size", 24)
		label.add_theme_color_override("font_color", Style.CREAM)
		label.add_theme_constant_override("outline_size", 4)
		label.add_theme_color_override("font_outline_color", Color("4a3827"))
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(label)
		effect_rows[kind] = row
		effect_labels[kind] = label
		row.hide()
	effect_list.hide()

func update_effects(model: RefCounted) -> void:
	var any_active := false
	for kind in effect_rows:
		var active: bool = not model.dead and model.is_effect_active(kind)
		effect_rows[kind].visible = active
		if active:
			var remaining: float = model.effect_remaining(kind)
			effect_labels[kind].text = "%d 秒" % ceili(remaining) if remaining > 0 else "降落中"
			any_active = true
		else:
			effect_labels[kind].text = ""
	effect_list.visible = any_active

func update_vault(model: RefCounted, camera: Camera3D) -> void:
	vault_prompt.visible = not model.dead and (model.vault_phase == "prompt" or model.choosing_route)
	if not vault_prompt.visible: vault_prompt.retry_left = 0.0
	if model.choosing_route and vault_prompt.visible:
		var fork := Route.relative_point(model.distance,Route.FORK_START,0,1.2,model.branch)
		var y := camera.unproject_position(fork).y
		vault_prompt.position = Vector2((root.size.x-360.0)*0.5,clampf(y-202.0,88.0,root.size.y-180.0))
		vault_prompt.update_fork(model.fork_left,model.vault_seconds)
		return
	if vault_prompt.visible:
		var at: float = model.distance + 8.0
		for obstacle in model.obstacles:
			if obstacle.id == model.vault_id: at = obstacle.distance
		var point := camera.unproject_position(Route.relative_point(model.distance, at, 0.0, 2.0, model.branch))
		vault_prompt.position = Vector2(clampf(point.x - 130, 14, root.size.x - 276), clampf(point.y - 154, 88, root.size.y - 180))
		var obstacle_name := Route.barrier_name(at,model.branch)
		vault_prompt.update_prompt(model.vault_left, model.vault_seconds, model.vault_action, obstacle_name)

func show_menu(title: String, copy: String, entries: Array[Dictionary], focus_id: String,
		in_session: bool, is_home: bool = false) -> void:
	shade.color = Color("#25392f8a")
	if is_home:
		shade.color = Color("#25392f52")
	running_controls = false
	_update_play_controls()
	gameplay.visible = in_session
	shade.show()
	panel.show()
	countdown.hide()
	# CenterContainer fits the card to its title, optional copy and buttons.
	panel.display(title, copy, entries, focus_id)
	panel.title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if is_home else HORIZONTAL_ALIGNMENT_LEFT
	panel.copy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if is_home else HORIZONTAL_ALIGNMENT_LEFT

func show_intro() -> void:
	gameplay.hide()
	shade.hide()
	panel.hide()
	panel.active = false
	running_controls = false
	_update_play_controls()
	countdown.hide()

func show_dying() -> void:
	show_intro()
	vault_prompt.hide()
	gameplay.show()

func pointer_select(index: int) -> void:
	if not panel.active or not panel.window_focused or index != panel.selected or index < 0 or index >= panel.entries.size() or panel.buttons[index].disabled:
		return
	# A tap confirms the scan highlight through the same action as keyboard and headset input.
	action_requested.emit("clench")

func menu_action(action: String) -> void:
	panel.action(action)

func tick_scan(delta: float) -> void:
	panel.tick(delta)

func show_countdown(remaining: float) -> void:
	shade.color = Color("#233a3088")
	gameplay.show()
	shade.show()
	panel.active = false
	panel.hide()
	running_controls = false
	_update_play_controls()
	countdown.show()
	countdown.text = "%d\n准备出发" % ceili(remaining)

func show_running() -> void:
	gameplay.show()
	panel.active = false
	shade.hide()
	countdown.hide()
	running_controls = true
	_update_play_controls()

func set_gate_white(amount: float, ink: Color = Color.WHITE) -> void:
	gate_white.color = Color(ink,amount)
	gate_white.visible = amount > 0.0

func update_stats(model: RefCounted) -> void:
	_fit_counter(distance_label, "里程 %s 米" % RecordPanel.compact(model.total_distance))
	_fit_counter(coin_label, "金币 %s" % RecordPanel.compact(model.coins_collected))
	health_bar.update_health(model.health, model.max_health)
	_update_cold_meter(model)
	lap_label.visible = model.lap > 1
	if lap_label.visible: _fit_counter(lap_label, "第 %d 周目" % model.lap)
	update_effects(model)
	clench_is_prompt = model.vault_mode == 2 and model.vault_phase == "prompt"
	_update_play_controls()
	if not running_controls or model.choosing_route:
		message.text = ""
	elif model.island_retry_left > 0.0:
		message.text = "没有翅膀，回到起飞点再试"
	elif model.wing_flight >= 0:
		message.text = ""
	elif model.wing_owned >= 0:
		message.text = "翅膀已就绪 · 到边缘自动飞渡"
	elif model.distance >= Route.SNOW_WING_ROW - 16.0 and model.distance < Route.SNOW_LIP:
		message.text = "拾取翅膀，飞向第一座岩岛" if model.is_volcano else "拾取前方一排翅膀，飞向第一座岛"
	elif model.thorn_feedback_left > 0.0:
		message.text = "荆棘刺伤，请换道"
		match Route.habitat_at(model.distance,model.branch):
			Route.Habitat.MARSH: message.text = "缠到芦苇了，请换道"
			Route.Habitat.TOWN: message.text = "踩到碎石了，请换道"
			Route.Habitat.FOREST: message.text = "踩到盘根了，请换道"
			Route.Habitat.SNOW_PASS: message.text = "踩到冻石了，请换道"
			Route.Habitat.SNOWFIELD: message.text = "踩到碎冰了，请换道"
			Route.Habitat.RUINS: message.text = "踩到断砖了，请换道"
			Route.Habitat.STARS: message.text = "踩到星屑了，请换道"
			Route.Habitat.ASH_PASS, Route.Habitat.LAVA_PLATEAU, Route.Habitat.MAGMA_LAKE: message.text = "踩到碎火山石了，请换道"
			Route.Habitat.REBIRTH: message.text = "踩到散落的火羽了，请换道"
	elif model.recovery_left > 0.0:
		message.text = "碰到障碍了，放松后再继续"
	elif model.distance >= Route.RUINS_BEGIN and model.distance < Route.STARS_BEGIN:
		message.text = "拾取翅膀，飞往下一座岩岛" if model.is_volcano else "拾取一对翅膀，飞往下一座岛"
	elif model.lap == 1 and model.distance < 32.0 and not standalone_touch:
		message.text = "←  →  换道   ·   空格暂停"
	else:
		message.text = ""
