extends Control
const Style = preload("res://game/ui_style.gd")
var fraction := 1.0
var seconds := 7.0
var action := "look_left"
var obstacle_name := "树干"
var route_choice := false
var retry_left := 0.0
var skin: StyleBox
var font: Font

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(260, 148)
	skin = Style.panel(16)
	font = Style.FONT

func update_prompt(remaining: float, total: float, required: String, name_to_clear: String = "树干") -> void:
	route_choice = false
	size = Vector2(260,148)
	seconds = remaining
	fraction = clampf(remaining / total, 0, 1)
	action = required
	obstacle_name = name_to_clear
	queue_redraw()

func update_fork(remaining: float, total: float) -> void:
	route_choice = true
	size = Vector2(360,150)
	seconds = remaining
	fraction = clampf(remaining / total,0,1)
	retry_left = 0.0
	queue_redraw()

func _draw() -> void:
	if route_choice:
		_draw_fork()
		return
	draw_style_box(skin, Rect2(0, 0, 260, 132))
	draw_colored_polygon(PackedVector2Array([Vector2(116, 127), Vector2(144, 127), Vector2(130, 146)]), Style.PAPER)
	var tint := Style.RUST if fraction < 0.3 or retry_left > 0 else (Color("#96622d") if fraction < 0.6 else Style.FIR)
	draw_string(font, Vector2(25, 35), "翻越" + obstacle_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Style.MUTED)
	var title: String = {"look_left": "← 左看", "look_right": "右看 →", "clench": "咬牙"}.get(action, "")
	draw_string(font, Vector2(25, 79), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 33, Style.INK)
	var time := "%d秒" % ceili(seconds)
	if retry_left > 0: time = "重试"
	# Align the complete string to the inner edge, including wider Chinese retries.
	var status_width := font.get_string_size(time, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
	draw_string(font, Vector2(235 - status_width, 76), time, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, tint)
	draw_line(Vector2(25, 104), Vector2(235, 104), Color("#dab881"), 6)
	draw_line(Vector2(25, 104), Vector2(25 + 210 * fraction, 104), tint, 6)

func _draw_fork() -> void:
	draw_style_box(skin,Rect2(0,0,360,132))
	draw_colored_polygon(PackedVector2Array([Vector2(168,127),Vector2(192,127),Vector2(180,147)]),Style.PAPER)
	draw_string(font,Vector2(22,34),"森林岔路",HORIZONTAL_ALIGNMENT_LEFT,-1,22,Style.INK)
	var time := "%d 秒" % ceili(seconds)
	var time_width := font.get_string_size(time,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
	draw_string(font,Vector2(338-time_width,34),time,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Style.MUTED)
	draw_line(Vector2(180,51),Vector2(180,103),Color("#bc9b72"),1.0)
	draw_string(font,Vector2(22,73),"← 左看",HORIZONTAL_ALIGNMENT_LEFT,-1,26,Color("#315b6d"))
	draw_string(font,Vector2(204,73),"右看 →",HORIZONTAL_ALIGNMENT_LEFT,-1,26,Color("#974d34"))
	draw_string(font,Vector2(22,101),"雪山",HORIZONTAL_ALIGNMENT_LEFT,-1,21,Style.INK)
	draw_string(font,Vector2(204,101),"火山",HORIZONTAL_ALIGNMENT_LEFT,-1,21,Style.INK)
	draw_line(Vector2(22,114),Vector2(338,114),Color("#dab881"),5)
	draw_line(Vector2(22,114),Vector2(22+316*fraction,114),Style.FIR,5)
