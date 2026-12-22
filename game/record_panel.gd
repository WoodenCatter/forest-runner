extends VBoxContainer
const Style = preload("res://game/ui_style.gd")
const Model = preload("res://game/run_model.gd")
var wallet_label: Label
var distance_labels: Array[Label] = []
var coin_labels: Array[Label] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 10)
	wallet_label = Style.label(self, "总金币  0", 22)
	wallet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wallet_label.add_theme_color_override("font_color", Color("#8d5b2c"))
	var header := HBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 8)
	add_child(header)
	cell(header, "难度", 52, 19)
	cell(header, "最远距离", 100, 18)
	cell(header, "最多金币", 92, 18)
	var colors := [Style.FIR, Style.INK, Color("#8d5b2c"), Style.RUST]
	for index in range(1, 5):
		var row := HBoxContainer.new()
		row.custom_minimum_size.y = 33
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		add_child(row)
		var name_label := cell(row, Model.DIFFICULTY_NAMES[index], 52, 25)
		name_label.add_theme_color_override("font_color", colors[index - 1])
		var distance := cell(row, "—", 100, 22)
		distance.add_theme_color_override("font_color", Style.INK)
		distance_labels.append(distance)
		var coins := cell(row, "—", 92, 22)
		coins.add_theme_color_override("font_color", Color("#89592d"))
		coin_labels.append(coins)

func cell(parent: Node, text: String, width: int, font_size: int) -> Label:
	var label := Style.label(parent, text, font_size)
	label.custom_minimum_size.x = width
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

func update_records(wallet: int, records: Dictionary) -> void:
	wallet_label.text = "总金币  %s" % compact(wallet)
	for index in range(1, 5):
		var record: Dictionary = records.get(str(index), {"distance": 0.0, "coins": 0})
		distance_labels[index - 1].text = compact(record.distance) + " 米" if record.distance > 0 else "—"
		coin_labels[index - 1].text = compact(record.coins) if record.distance > 0 or record.coins > 0 else "—"
		for label in [distance_labels[index - 1], coin_labels[index - 1]]:
			var font: Font = label.get_theme_font("font")
			var font_size := 22
			while font_size > 16 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > label.custom_minimum_size.x:
				font_size -= 1
			label.add_theme_font_size_override("font_size", font_size)

static func compact(value: float) -> String:
	if value >= 1000000000000.0: return "%.1f万亿" % (value / 1000000000000.0)
	if value >= 100000000.0: return "%.1f亿" % (value / 100000000.0)
	if value >= 100000.0: return "%.1f万" % (value / 10000.0)
	return str(int(value))
