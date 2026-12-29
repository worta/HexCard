extends Control

var _corruption: int = 0
var _state_id: String = "balance"
var _state_label: String = "On the Balance"
var _state_color: Color = Color(0.96, 0.84, 0.44)

func _ready() -> void:
	custom_minimum_size = Vector2(178, 36)
	mouse_filter = Control.MOUSE_FILTER_STOP
	refresh()

func refresh() -> void:
	_corruption = GameStateNode.corruption
	var st := GameStateNode.get_moral_state()
	_state_id = str(st.get("id", "balance"))
	_state_label = str(st.get("label", "On the Balance"))
	_state_color = st.get("color", Color(0.96, 0.84, 0.44)) as Color
	tooltip_text = str(st.get("tooltip", ""))
	queue_redraw()

func _draw() -> void:
	var project_theme := ThemeDB.get_project_theme()
	var font: Font = project_theme.default_font if (project_theme != null and project_theme.default_font != null) else ThemeDB.fallback_font
	var w := size.x if size.x > 40.0 else 178.0
	var h := size.y if size.y > 20.0 else 36.0

	var pill := Rect2(Vector2.ZERO, Vector2(w, h))
	draw_rect(pill, Color(0.08, 0.05, 0.10, 0.90), true)
	draw_rect(pill, Color(_state_color.r, _state_color.g, _state_color.b, 0.72), false, 1.5)

	draw_string(font, Vector2(8, 15), _state_label, HORIZONTAL_ALIGNMENT_CENTER, w - 16, 13, _state_color)

	# Segmented moral spectrum bar: Pure (cyan-white) -> Balance (gold) -> Corrupted (crimson)
	var bar_x := 12.0
	var bar_y := 24.0
	var bar_w := w - 24.0
	var bar_h := 5.0
	draw_rect(Rect2(bar_x, bar_y, bar_w * 0.34, bar_h), Color(0.42, 0.84, 0.94, 0.65), true)
	draw_rect(Rect2(bar_x + bar_w * 0.34, bar_y, bar_w * 0.32, bar_h), Color(0.90, 0.78, 0.40, 0.65), true)
	draw_rect(Rect2(bar_x + bar_w * 0.66, bar_y, bar_w * 0.34, bar_h), Color(0.90, 0.24, 0.26, 0.70), true)

	# Marker position across [-6 .. +10]
	var t := clampf((float(_corruption) + 6.0) / 16.0, 0.0, 1.0)
	var mx := bar_x + bar_w * t
	var my := bar_y + bar_h * 0.5
	var mpts := PackedVector2Array([
		Vector2(mx, my - 5.0), Vector2(mx + 5.0, my),
		Vector2(mx, my + 5.0), Vector2(mx - 5.0, my),
	])
	draw_colored_polygon(mpts, Color(1.0, 0.98, 0.90))
