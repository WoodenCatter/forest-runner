extends Button

var scan_selected := false
var scan_timed := false
var scan_direction := 1
var scan_fraction := 0.0
const TIMER_COLOR := Color("#efb867")


func set_scan_state(selected: bool, timed: bool, direction: int, fraction: float) -> void:
	scan_selected = selected and not disabled
	scan_timed = timed
	scan_direction = direction
	scan_fraction = clampf(fraction, 0.0, 1.0)
	queue_redraw()


func timer_track_rect() -> Rect2:
	return Rect2(15, size.y - 8, maxf(0.0, size.x - 30), 3)


func timer_fill_rect() -> Rect2:
	var track := timer_track_rect()
	var width := track.size.x * scan_fraction
	var x := track.position.x if scan_direction > 0 else track.end.x - width
	return Rect2(x, track.position.y, width, track.size.y)


func _draw() -> void:
	var font := get_theme_font("font")
	var pts := get_theme_font_size("font_size")
	while pts > 15 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pts).x > size.x - 68:
		pts -= 1
	var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pts).x
	var baseline := (size.y - font.get_height(pts)) * 0.5 + font.get_ascent(pts) - 1.5
	var ink := Color("#ffedd0") if scan_selected and not button_pressed else Color("#293f35")
	if disabled:
		ink = Color("#76664a")
	draw_string(font, Vector2((size.x - text_width) * 0.5, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, pts, ink)
	if not scan_selected:
		return
	var center := Vector2(22, size.y * 0.5 - 1)
	var tip := Vector2(0, 5 * scan_direction)
	draw_colored_polygon(PackedVector2Array([center+Vector2(-4,0)-tip*0.61, center+Vector2(4,0)-tip*0.61, center+tip]), TIMER_COLOR)
	if scan_timed:
		draw_rect(timer_track_rect(), Color("#527263"))
		draw_rect(timer_fill_rect(), TIMER_COLOR)
