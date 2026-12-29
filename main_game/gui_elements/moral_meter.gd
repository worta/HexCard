extends Control

const TEX_PURE_PATH := "res://assets/ui/icons/moral_pure.png"
const TEX_BALANCE_PATH := "res://assets/ui/icons/relic_weight.png"
const TEX_CORRUPTED_PATH := "res://assets/ui/icons/moral_corrupted.png"

var _corruption: int = 0
var _state_id: String = "balance"
var _state_label: String = "On the Balance"
var _state_color: Color = Color(0.96, 0.84, 0.44)
var _tex_pure: Texture2D = null
var _tex_balance: Texture2D = null
var _tex_corrupted: Texture2D = null

func _ready() -> void:
	custom_minimum_size = Vector2(218, 42)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists(TEX_PURE_PATH):
		_tex_pure = ResourceLoader.load(TEX_PURE_PATH) as Texture2D
	if ResourceLoader.exists(TEX_BALANCE_PATH):
		_tex_balance = ResourceLoader.load(TEX_BALANCE_PATH) as Texture2D
	if ResourceLoader.exists(TEX_CORRUPTED_PATH):
		_tex_corrupted = ResourceLoader.load(TEX_CORRUPTED_PATH) as Texture2D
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
	var w := size.x if size.x > 40.0 else 218.0
	var h := size.y if size.y > 20.0 else 42.0

	var pill := Rect2(Vector2.ZERO, Vector2(w, h))
	draw_rect(pill, Color(0.08, 0.05, 0.10, 0.92), true)
	draw_rect(pill, Color(_state_color.r, _state_color.g, _state_color.b, 0.78), false, 1.5)

	# Side emblems: Pure (left) and Corrupted (right)
	var side_pad := 6.0
	var icon_sz := 26.0
	var icon_y := (h - icon_sz) * 0.5
	if _tex_pure != null:
		var pure_mod := Color(1, 1, 1, 1.0) if _state_id == "pure" else Color(0.7, 0.75, 0.82, 0.36)
		draw_texture_rect(_tex_pure, Rect2(side_pad, icon_y, icon_sz, icon_sz), false, pure_mod)
	if _tex_corrupted != null:
		var corr_mod := Color(1, 1, 1, 1.0) if _state_id == "corrupted" else Color(0.82, 0.65, 0.65, 0.36)
		draw_texture_rect(_tex_corrupted, Rect2(w - side_pad - icon_sz, icon_y, icon_sz, icon_sz), false, corr_mod)

	var inner_x := side_pad + icon_sz + 6.0
	var inner_w := w - inner_x * 2.0
	if _state_id == "balance" and _tex_balance != null:
		draw_texture_rect(_tex_balance, Rect2(inner_x - 2.0, 4.0, 14.0, 14.0), false, Color(1.0, 0.92, 0.65, 0.90))
	draw_string(font, Vector2(inner_x, 16), _state_label, HORIZONTAL_ALIGNMENT_CENTER, inner_w, 13, _state_color)

	# Segmented moral spectrum bar: Pure (cyan-white) -> Balance (gold) -> Corrupted (crimson)
	var bar_x := inner_x
	var bar_y := 27.0
	var bar_w := inner_w
	var bar_h := 5.0
	draw_rect(Rect2(bar_x, bar_y, bar_w * 0.34, bar_h), Color(0.42, 0.84, 0.94, 0.68), true)
	draw_rect(Rect2(bar_x + bar_w * 0.34, bar_y, bar_w * 0.32, bar_h), Color(0.90, 0.78, 0.40, 0.68), true)
	draw_rect(Rect2(bar_x + bar_w * 0.66, bar_y, bar_w * 0.34, bar_h), Color(0.90, 0.24, 0.26, 0.72), true)

	# Marker position across [-6 .. +10]
	var t := clampf((float(_corruption) + 6.0) / 16.0, 0.0, 1.0)
	var mx := bar_x + bar_w * t
	var my := bar_y + bar_h * 0.5
	var mpts := PackedVector2Array([
		Vector2(mx, my - 5.0), Vector2(mx + 5.0, my),
		Vector2(mx, my + 5.0), Vector2(mx - 5.0, my),
	])
	draw_colored_polygon(mpts, Color(1.0, 0.98, 0.90))
