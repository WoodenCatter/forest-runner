extends PanelContainer
## All pages use the same selectable-item rules, including disabled-item skipping.
signal chosen(id: String)
signal pointer_confirm(index: int)
const Style = preload("res://game/ui_style.gd")
const RecordPanel = preload("res://game/record_panel.gd")
const PaperPet = preload("res://game/paper_pet.gd")

var title_label: Label
var copy_label: Label
var grid: GridContainer
var result_stats: VBoxContainer
var result_values: Array[Label] = []
var record_panel: RecordPanel
var pet_preview: SubViewportContainer
var preview_pet: Node3D
var preview_clock := 0.0
var buttons: Array[Button] = []
var entries: Array[Dictionary] = []
var selected := -1
var direction := 1
var elapsed := 0.0
var period := 1.5
var automatic := true
var active := true
var window_focused := true

func _ready() -> void:
	var skin := Style.panel(32)
	skin.content_margin_left = Style.MENU_INSET
	skin.content_margin_right = Style.MENU_INSET
	skin.content_margin_top = 28
	skin.content_margin_bottom = 28
	add_theme_stylebox_override("panel", skin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	add_child(column)
	title_label = Style.label(column, "", 38)
	var rule := HSeparator.new()
	var divider := StyleBoxFlat.new()
	divider.bg_color = Color("#cdaa75")
	divider.content_margin_top = 1
	rule.add_theme_stylebox_override("separator", divider)
	column.add_child(rule)
	copy_label = Style.label(column, "", 19)
	copy_label.add_theme_color_override("font_color", Style.MUTED)
	copy_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	record_panel = RecordPanel.new()
	column.add_child(record_panel)
	record_panel.hide()
	result_stats = VBoxContainer.new()
	result_stats.add_theme_constant_override("separation", 8)
	column.add_child(result_stats)
	for entry in [["已跑里程", "米", Style.FIR], ["捡到金币", "枚", Color("#89592d")], ["使用技能", "次", Style.RUST]]:
		var row := HBoxContainer.new()
		row.custom_minimum_size.y = 52
		result_stats.add_child(row)
		var caption := Style.label(row, entry[0], 22)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var value := Style.label(row, "0", 40)
		value.add_theme_color_override("font_color", entry[2])
		result_values.append(value)
		var unit := Style.label(row, entry[1], 22)
		unit.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		unit.add_theme_color_override("font_color", entry[2])
	result_stats.hide()
	grid = GridContainer.new()
	grid.columns = 1
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	for i in range(8):
		var button := Style.button("")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(button)
		button.pressed.connect(func(): pointer_confirm.emit(i))
		buttons.append(button)

func display(title: String, copy: String, items: Array[Dictionary], focus_id: String = "") -> void:
	assert(items.size() <= buttons.size())
	title_label.text = title
	copy_label.text = copy
	copy_label.visible = not copy.is_empty()
	record_panel.hide()
	result_stats.hide()
	if pet_preview != null: pet_preview.hide()
	entries = items
	grid.columns = 1
	direction = 1
	elapsed = 0.0
	selected = -1
	active = true
	for i in range(buttons.size()):
		buttons[i].visible = i < items.size()
		buttons[i].disabled = i >= items.size() or not bool(items[i].get("enabled", true))
		if i < items.size() and not buttons[i].disabled and selected == -1:
			selected = i
	select_id(focus_id)
	refresh()

func show_pet_preview(kind: String, paper: Material) -> void:
	if pet_preview == null:
		pet_preview = SubViewportContainer.new()
		pet_preview.custom_minimum_size.y = 152
		pet_preview.stretch = true
		pet_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var column := grid.get_parent()
		column.add_child(pet_preview)
		column.move_child(pet_preview,grid.get_index())
		var view := SubViewport.new()
		view.own_world_3d = true
		view.handle_input_locally = false
		view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		pet_preview.add_child(view)
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 2.70
		camera.environment = Environment.new()
		camera.environment.background_mode = Environment.BG_COLOR
		camera.environment.background_color = Color("#d8bc8f")
		camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		camera.environment.ambient_light_color = Color("#f1dfca")
		camera.environment.ambient_light_energy = 0.82
		view.add_child(camera)
		camera.position = Vector3(1.14,1.02,-6.6)
		camera.look_at(Vector3(0,0.13,0))
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-38,152,0)
		sun.light_color = Color("#ffe8bd")
		sun.light_energy = 0.82
		view.add_child(sun)
		preview_pet = PaperPet.new()
		view.add_child(preview_pet)
		preview_pet.assemble(paper)
	preview_pet.wear(kind)
	preview_pet.fly(preview_clock,Vector3.ZERO,0)
	pet_preview.show()

func show_records(wallet: int, records: Dictionary) -> void:
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	record_panel.update_records(wallet, records)
	record_panel.show()

func show_result_stats(values: Array) -> void:
	copy_label.hide()
	result_stats.show()
	for index in range(3):
		var value := result_values[index]
		value.text = str(values[index])
		var font: Font = value.get_theme_font("font")
		var font_size := 40
		while font_size > 20 and font.get_string_size(value.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > Style.BUTTON_WIDTH - 140:
			font_size -= 1
		value.add_theme_font_size_override("font_size", font_size)

func select_id(id: String) -> bool:
	for i in range(entries.size()):
		if str(entries[i].id) == id and not buttons[i].disabled:
			selected = i
			elapsed = 0.0
			refresh()
			return true
	return false

func selected_id() -> String:
	return str(entries[selected].id) if selected >= 0 and selected < entries.size() else ""

func configure(scan_period: float, automatic_mode: bool = true) -> void:
	period = clampf(scan_period, 1.1, 3.0) if is_finite(scan_period) else 1.5
	automatic = automatic_mode
	elapsed = 0.0
	refresh()

func refresh() -> void:
	for i in range(entries.size()):
		var focused := i == selected and not buttons[i].disabled
		buttons[i].text = str(entries[i].text)
		buttons[i].add_theme_stylebox_override("normal", Style.button_surface("selected" if focused else "normal"))
		buttons[i].add_theme_stylebox_override("hover", Style.button_surface("selected" if focused else "normal"))
	update_progress()

func update_progress() -> void:
	for i in range(entries.size()):
		buttons[i].set_scan_state(i == selected, automatic, direction, elapsed / period)

func advance_selection() -> void:
	if entries.is_empty():
		return
	for offset in range(1, entries.size() + 1):
		var candidate := posmod(selected + direction * offset, entries.size())
		if not buttons[candidate].disabled:
			selected = candidate
			break
	elapsed = 0.0
	refresh()

func action(action_name: String) -> void:
	if not active or not window_focused:
		return
	if action_name == "clench":
		activate(selected)
	elif action_name in ["look_left", "look_right"]:
		var next_direction := -1 if action_name == "look_left" else 1
		if not automatic:
			direction = next_direction
			advance_selection()
			return
		if next_direction != direction:
			elapsed = 0.0
		direction = next_direction
		update_progress()

func activate(index: int) -> void:
	if not active or not window_focused or index < 0 or index >= entries.size() or buttons[index].disabled:
		return
	chosen.emit(str(entries[index].id))

func tick(delta: float) -> void:
	if pet_preview != null and pet_preview.is_visible_in_tree() and window_focused:
		preview_clock += delta
		preview_pet.fly(preview_clock,Vector3.ZERO,sin(preview_clock*1.2)*0.58)
	if not active or not window_focused or not automatic:
		return
	elapsed += maxf(delta, 0.0)
	if elapsed >= period:
		# Advance once after a stall; never race through several items at once.
		elapsed = 0.0
		advance_selection()
	update_progress()
