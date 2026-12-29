extends Control

enum PileKind { DRAW, DISCARD }

@export var kind: int = PileKind.DRAW
var count: int = 0
var primary_color: Color = Color(0.84, 0.58, 0.96)
var accent_color: Color = Color(0.95, 0.78, 0.35)
var character_tex: Texture2D = null
var top_card: Card = null
var _is_hovered: bool = false

func _ready() -> void:
	custom_minimum_size = Vector2(112, 156)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(func():
		_is_hovered = true
		queue_redraw()
	)
	mouse_exited.connect(func():
		_is_hovered = false
		queue_redraw()
	)

func update_state(new_count: int, p_col: Color, a_col: Color, char_tex: Texture2D, card_top: Card = null, extra_tip: String = "") -> void:
	count = new_count
	primary_color = p_col
	accent_color = a_col
	character_tex = char_tex
	top_card = card_top
	var title := "Draw Pile" if kind == PileKind.DRAW else "Discard Pile"
	var tip := "%s: %d card%s" % [title, count, "s" if count != 1 else ""]
	if kind == PileKind.DISCARD and top_card != null:
		tip += "\nTop: %s" % top_card.name
	if extra_tip != "":
		tip += "\n" + extra_tip
	tooltip_text = tip
	queue_redraw()

func _draw() -> void:
	var project_theme := ThemeDB.get_project_theme()
	var font: Font = project_theme.default_font if (project_theme != null and project_theme.default_font != null) else ThemeDB.fallback_font
	var w := 100.0
	var h := 140.0
	var base_pos := Vector2(6.0, 10.0)

	if count <= 0:
		var empty_rect := Rect2(base_pos, Vector2(w, h))
		draw_rect(empty_rect, Color(0.06, 0.04, 0.08, 0.55), true)
		var border_col := Color(1.0, 0.90, 0.42, 0.9) if _is_hovered else Color(0.45, 0.40, 0.50, 0.55)
		draw_rect(empty_rect, border_col, false, 2.0)
		var lbl := "DRAW" if kind == PileKind.DRAW else "DISCARD"
		draw_string(font, base_pos + Vector2(6, h * 0.5 + 4), lbl, HORIZONTAL_ALIGNMENT_CENTER, w - 12, 12, Color(0.65, 0.60, 0.70, 0.75))
	else:
		var layers := clampi(int(ceil(float(count) / 3.0)), 1, 4)
		for i in range(layers - 1, -1, -1):
			var off := Vector2(-2.2 * float(i), -2.2 * float(i))
			var r := Rect2(base_pos + off, Vector2(w, h))
			draw_rect(r, Color(0.08, 0.05, 0.11, 0.96), true)
			draw_rect(r, Color(0.28, 0.22, 0.34, 0.90), false, 1.5)

		var top_rect := Rect2(base_pos, Vector2(w, h))
		var frame_col := Color(1.0, 0.90, 0.42) if _is_hovered else (top_card.get_primary_color() if (kind == PileKind.DISCARD and top_card != null) else primary_color)

		if kind == PileKind.DRAW:
			# MTG-style ornate card back with character sprite & Venial Sin accent
			draw_rect(top_rect, Color(0.08, 0.05, 0.10, 0.98), true)
			draw_rect(top_rect, frame_col, false, 2.6 if _is_hovered else 2.0)
			var inner_rect := Rect2(base_pos + Vector2(5, 5), Vector2(w - 10, h - 10))
			draw_rect(inner_rect, Color(accent_color.r, accent_color.g, accent_color.b, 0.72), false, 1.4)
			var center := base_pos + Vector2(w * 0.5, h * 0.5)
			draw_circle(center, 31.0, Color(accent_color.r, accent_color.g, accent_color.b, 0.22))
			draw_arc(center, 31.0, 0, TAU, 28, primary_color.lightened(0.15), 2.0, true)
			if character_tex != null:
				var tex_rect := Rect2(center - Vector2(27, 27), Vector2(54, 54))
				draw_texture_rect(character_tex, tex_rect, false)
			else:
				draw_circle(center, 9.0, accent_color)
			# Corner diamond pips
			for py in [base_pos.y + 12.0, base_pos.y + h - 12.0]:
				var dpts := PackedVector2Array([
					Vector2(center.x, py - 4.0), Vector2(center.x + 4.0, py),
					Vector2(center.x, py + 4.0), Vector2(center.x - 4.0, py)
				])
				draw_colored_polygon(dpts, accent_color)
		else:
			# Top discarded card face miniature
			draw_rect(top_rect, Color(0.11, 0.08, 0.14, 0.98), true)
			draw_rect(top_rect, frame_col, false, 2.6 if _is_hovered else 2.0)
			if top_card != null:
				if top_card.texture != null:
					var art_r := Rect2(base_pos + Vector2(6, 24), Vector2(w - 12, 64))
					draw_texture_rect(top_card.texture, art_r, false)
				draw_rect(Rect2(base_pos + Vector2(4, 4), Vector2(w - 8, 18)), Color(0.05, 0.03, 0.08, 0.85), true)
				draw_string(font, base_pos + Vector2(6, 18), top_card.name, HORIZONTAL_ALIGNMENT_LEFT, w - 12, 12, Color(0.96, 0.92, 0.82))
				draw_string(font, base_pos + Vector2(6, h - 10), "⚡%d  Wt %d" % [top_card.cost, top_card.weight], HORIZONTAL_ALIGNMENT_CENTER, w - 12, 12, Color(0.86, 0.82, 0.74))

	# Hover count badge
	if _is_hovered:
		var badge_r := Rect2(base_pos + Vector2(6, h * 0.5 - 14), Vector2(w - 12, 28))
		draw_rect(badge_r, Color(0.05, 0.03, 0.08, 0.94), true)
		draw_rect(badge_r, Color(1.0, 0.90, 0.42, 0.95), false, 1.8)
		draw_string(font, badge_r.position + Vector2(2, 19), "%d" % count, HORIZONTAL_ALIGNMENT_CENTER, badge_r.size.x - 4, 16, Color(1.0, 0.94, 0.72))
