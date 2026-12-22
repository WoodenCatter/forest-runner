extends Control
## The entire difficulty-sized group is centered, including empty heart slots.
const FULL = preload("res://assets/ui/heart_full.svg")
const EMPTY = preload("res://assets/ui/heart_empty.svg")
var health := 6
var maximum := 6
var infinity_font := SystemFont.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	infinity_font.font_names = PackedStringArray(["Segoe UI", "Noto Sans", "sans-serif"])
	queue_redraw()

func update_health(value: int, total: int) -> void:
	if health != value or maximum != total:
		health = value
		maximum = total
		queue_redraw()

const SIZE := 24.0
const GAP := 6.0

func group_rect() -> Rect2:
	var width := SIZE + GAP + infinity_font.get_string_size("∞", HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x if maximum < 0 else maximum * SIZE + maxi(0, maximum - 1) * GAP
	return Rect2((size.x - width) * 0.5, (size.y - SIZE) * 0.5, width, SIZE)

func _draw() -> void:
	var group := group_rect()
	if maximum < 0:
		draw_texture_rect(FULL, Rect2(group.position, Vector2.ONE * SIZE), false)
		var baseline := (SIZE - infinity_font.get_height(28)) * 0.5 + infinity_font.get_ascent(28)
		var text_at := group.position + Vector2(SIZE + GAP, baseline)
		draw_string_outline(infinity_font, text_at, "∞", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 6, Color("#272a3c"))
		draw_string(infinity_font, text_at, "∞", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("#fff0cf"))
	else:
		for index in range(maximum):
			var rect := Rect2(group.position + Vector2(index * (SIZE + GAP), 0), Vector2.ONE * SIZE)
			draw_texture_rect(FULL if index < health else EMPTY, rect, false)
