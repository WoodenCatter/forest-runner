extends RefCounted

const PaperButton = preload("res://game/paper_menu_button.gd")
const FONT = preload("res://assets/fonts/LXGWWenKaiGBScreen.ttf")
const INK := Color("#263c33")
const CREAM := Color("#fff0cf")
const PAPER := Color("#f3e0b6")
const GOLD := Color("#efba69")
const MUTED := Color("#5e5846")
const FIR := Color("#335a49")
const RUST := Color("#a85138")
const MENU_WIDTH := 354
const MENU_INSET := 25
const BUTTON_WIDTH := MENU_WIDTH - MENU_INSET * 2
const BUTTON_HEIGHT := 47
const BUTTON_FONT_SIZE := 22


static func panel(padding: int = 20) -> StyleBoxFlat:
	var skin := StyleBoxFlat.new()
	skin.bg_color = PAPER
	skin.border_color = Color("#d1ae77")
	skin.set_border_width_all(1)
	skin.border_width_bottom = 4
	skin.set_corner_radius_all(8)
	skin.corner_detail = 1
	skin.shadow_color = Color("#292a224e")
	skin.shadow_size = 4
	skin.shadow_offset = Vector2(1, 4)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		skin.set_content_margin(side, padding)
	return skin


static func button_surface(state: String) -> StyleBoxFlat:
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("#ead2a3")
	skin.border_color = Color("#ccac7a")
	match state:
		"selected":
			skin.bg_color = FIR
			skin.border_color = Color("#253d32")
		"pressed":
			skin.bg_color = Color("#cdaf80")
			skin.border_color = Color("#a98357")
		"disabled":
			skin.bg_color = Color("#e8d6af")
			skin.border_color = Color("#d8c197")
	skin.set_corner_radius_all(6)
	skin.corner_detail = 1
	skin.border_width_bottom = 3
	skin.set_content_margin(SIDE_LEFT, 34)
	skin.set_content_margin(SIDE_RIGHT, 34)
	return skin


static func theme() -> Theme:
	var result := Theme.new()
	result.default_font = FONT
	result.default_font_size = 22
	result.set_color("font_color", "Label", INK)
	return result


static func button(text_value: String) -> Button:
	var result := PaperButton.new()
	result.text = text_value
	result.custom_minimum_size = Vector2(BUTTON_WIDTH, BUTTON_HEIGHT)
	result.focus_mode = Control.FOCUS_NONE
	result.add_theme_font_size_override("font_size", BUTTON_FONT_SIZE)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color", "font_hover_pressed_color"]:
		result.add_theme_color_override(key, Color.TRANSPARENT)
	result.add_theme_stylebox_override("normal", button_surface("normal"))
	result.add_theme_stylebox_override("hover", button_surface("normal"))
	result.add_theme_stylebox_override("pressed", button_surface("pressed"))
	result.add_theme_stylebox_override("disabled", button_surface("disabled"))
	return result


static func label(parent: Node, value: String, pts: int) -> Label:
	var result := Label.new()
	result.text = value
	result.add_theme_font_size_override("font_size", pts)
	result.add_theme_color_override("font_color", INK)
	parent.add_child(result)
	return result
