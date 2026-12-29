@tool
extends PanelContainer

class_name CardUI

signal clicked(card_ui: CardUI)
signal right_clicked(card_ui: CardUI)

var card: Card
var selected: bool = false
var playable: bool = true
var base_style: StyleBoxFlat
var _desc_label: RichTextLabel = null
var _kw_tooltip_text: String = ""
var _hover_tip_layer: CanvasLayer = null

const CARD_BG_COLOR := Color(0.10, 0.07, 0.11, 0.98)

func setup(card_data: Card, can_play: bool = true, bonus_range: int = 0) -> void:
	card = card_data
	playable = can_play
	var has_art := card.texture != null
	custom_minimum_size = Vector2(192, 278 if has_art else 248)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = true

	var accent := Color(0.42, 0.38, 0.42) if card.tainted else card.get_primary_color()
	base_style = StyleBoxFlat.new()
	base_style.bg_color = Color(0.08, 0.06, 0.08, 0.98) if card.tainted else CARD_BG_COLOR
	base_style.border_color = accent.lerp(Color(0.82, 0.68, 0.40), 0.25)
	base_style.border_width_left = 3
	base_style.border_width_top = 3
	base_style.border_width_right = 3
	base_style.border_width_bottom = 3
	base_style.corner_radius_top_left = 10
	base_style.corner_radius_top_right = 10
	base_style.corner_radius_bottom_left = 10
	base_style.corner_radius_bottom_right = 10
	base_style.content_margin_left = 0
	base_style.content_margin_right = 0
	base_style.content_margin_top = 0
	base_style.content_margin_bottom = 0
	add_theme_stylebox_override("panel", base_style)

	for child in get_children():
		child.queue_free()

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 0)
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_vbox)

	if has_art:
		# --- TOP ZONE: Full-bleed art banner that melts seamlessly into the card body ---
		var art_zone := Control.new()
		art_zone.custom_minimum_size = Vector2(0, 126)
		art_zone.clip_contents = true
		art_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root_vbox.add_child(art_zone)

		var tex_rect := TextureRect.new()
		tex_rect.texture = card.texture
		tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_zone.add_child(tex_rect)

		# Subtle top vignette for header readability (leaves painting center clear)
		var top_grad := Gradient.new()
		top_grad.colors = PackedColorArray([Color(0.06, 0.03, 0.07, 0.72), Color(0.06, 0.03, 0.07, 0.0)])
		top_grad.offsets = PackedFloat32Array([0.0, 1.0])
		var top_tex := GradientTexture2D.new()
		top_tex.gradient = top_grad
		top_tex.fill_from = Vector2(0.5, 0.0)
		top_tex.fill_to = Vector2(0.5, 1.0)
		var top_scrim := TextureRect.new()
		top_scrim.texture = top_tex
		top_scrim.set_anchors_preset(Control.PRESET_TOP_WIDE)
		top_scrim.offset_bottom = 42
		top_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		top_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_zone.add_child(top_scrim)

		# Bottom melt gradient blending the painting seamlessly into CARD_BG_COLOR
		var bot_grad := Gradient.new()
		bot_grad.colors = PackedColorArray([
			Color(CARD_BG_COLOR.r, CARD_BG_COLOR.g, CARD_BG_COLOR.b, 0.0),
			Color(CARD_BG_COLOR.r, CARD_BG_COLOR.g, CARD_BG_COLOR.b, 0.78),
			Color(CARD_BG_COLOR.r, CARD_BG_COLOR.g, CARD_BG_COLOR.b, 1.0),
		])
		bot_grad.offsets = PackedFloat32Array([0.0, 0.72, 1.0])
		var bot_tex := GradientTexture2D.new()
		bot_tex.gradient = bot_grad
		bot_tex.fill_from = Vector2(0.5, 0.0)
		bot_tex.fill_to = Vector2(0.5, 1.0)
		var bot_scrim := TextureRect.new()
		bot_scrim.texture = bot_tex
		bot_scrim.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		bot_scrim.offset_top = -48
		bot_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bot_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_zone.add_child(bot_scrim)

		# Header floating neatly at the very top edge of the banner
		var hdr_margin := MarginContainer.new()
		hdr_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
		hdr_margin.add_theme_constant_override("margin_left", 8)
		hdr_margin.add_theme_constant_override("margin_right", 8)
		hdr_margin.add_theme_constant_override("margin_top", 7)
		hdr_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_zone.add_child(hdr_margin)
		hdr_margin.add_child(_build_header(accent))
	else:
		# Non-art card header with subtle Sin-tinted crest band so cards without paintings still feel rich
		var crest_box := PanelContainer.new()
		var crest_st := StyleBoxFlat.new()
		crest_st.bg_color = Color(accent.r, accent.g, accent.b, 0.14)
		crest_st.border_color = Color(accent.r, accent.g, accent.b, 0.32)
		crest_st.border_width_bottom = 1
		crest_st.content_margin_left = 10
		crest_st.content_margin_right = 10
		crest_st.content_margin_top = 10
		crest_st.content_margin_bottom = 6
		crest_box.add_theme_stylebox_override("panel", crest_st)
		crest_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root_vbox.add_child(crest_box)
		crest_box.add_child(_build_header(accent))

	# --- BOTTOM ZONE: Solid dark obsidian text plate (zero text over painting!) ---
	var body_margin := MarginContainer.new()
	body_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_margin.add_theme_constant_override("margin_left", 11)
	body_margin.add_theme_constant_override("margin_right", 11)
	body_margin.add_theme_constant_override("margin_top", 4 if has_art else 6)
	body_margin.add_theme_constant_override("margin_bottom", 9)
	body_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(body_margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_margin.add_child(vbox)

	# Sin Badge(s) anchoring the art seam to the card's Sin identity
	var sin_bar := HBoxContainer.new()
	sin_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sin_bar.add_theme_constant_override("separation", 4)
	vbox.add_child(sin_bar)
	if card.sins.is_empty():
		_add_sin_pill(sin_bar, "Neutral", Color(0.55, 0.50, 0.45))
	else:
		for s in card.sins:
			_add_sin_pill(sin_bar, Card.SIN_NAMES.get(s, "?"), Card.SIN_COLORS.get(s, accent))

	# Subtle brass/Sin divider
	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = Color(accent.r, accent.g, accent.b, 0.42)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(sep)

	# Description (RichTextLabel with italic tinted Keywords + custom opaque hover tooltip)
	var plain_desc := card.get_description()
	_kw_tooltip_text = Keywords.build_tooltip(plain_desc)
	tooltip_text = ""

	var desc := RichTextLabel.new()
	_desc_label = desc
	desc.bbcode_enabled = true
	desc.fit_content = false
	desc.scroll_active = true
	desc.scroll_following = false
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc.add_theme_font_size_override("normal_font_size", 14 if has_art else 15)
	desc.add_theme_font_size_override("italics_font_size", 14 if has_art else 15)
	desc.add_theme_color_override("default_color", Color(0.93, 0.90, 0.86))
	desc.text = Keywords.format_bbcode(plain_desc)
	desc.tooltip_text = ""
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(desc)

	# Flavor
	if card.flavor != "":
		var flv := Label.new()
		flv.theme_type_variation = &"MutedLabel"
		flv.text = '"%s"' % card.flavor
		flv.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		flv.add_theme_font_size_override("font_size", 11)
		flv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(flv)

	# Range & Rarity footer (Weight is now prominently shown in the top-right header badge)
	var footer := HBoxContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(footer)

	var range_lbl := Label.new()
	range_lbl.theme_type_variation = &"MutedLabel"
	var primary_tt := card.get_primary_target_type()
	var show_rng := (card.targets_enemy() or (primary_tt != null and primary_tt.type in [TargetType.TargetCategory.ALLY, TargetType.TargetCategory.UNIT, TargetType.TargetCategory.ANY_HEX] and not card.is_movement_card())) and not card.tainted
	var disp_rng := card.get_max_range() + bonus_range
	range_lbl.text = ("Rng %d" % disp_rng) if show_rng else ""
	range_lbl.add_theme_font_size_override("font_size", 11)
	range_lbl.modulate = Color(0.72, 0.90, 1.0) if (show_rng and bonus_range > 0) else Color(0.84, 0.80, 0.76)
	range_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	range_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(range_lbl)

	var rar := Label.new()
	rar.theme_type_variation = &"MutedLabel"
	rar.text = card.rarity
	rar.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rar.add_theme_font_size_override("font_size", 11)
	rar.modulate = Color(1.0, 0.82, 0.35) if card.rarity == "Forbidden" else (Color(0.75, 0.88, 1.0) if card.rarity == "Rare" else Color(0.65, 0.62, 0.6))
	rar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(rar)

	set_playable(can_play)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))

func _build_header(accent: Color) -> HBoxContainer:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var cost_panel := PanelContainer.new()
	cost_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cost_style := StyleBoxFlat.new()
	cost_style.bg_color = accent.darkened(0.32)
	cost_style.border_color = Color(1.0, 0.92, 0.72)
	cost_style.border_width_left = 2
	cost_style.border_width_right = 2
	cost_style.border_width_top = 2
	cost_style.border_width_bottom = 2
	cost_style.corner_radius_top_left = 12
	cost_style.corner_radius_top_right = 12
	cost_style.corner_radius_bottom_left = 12
	cost_style.corner_radius_bottom_right = 12
	cost_style.content_margin_left = 8
	cost_style.content_margin_right = 8
	cost_style.content_margin_top = 1
	cost_style.content_margin_bottom = 1
	cost_panel.add_theme_stylebox_override("panel", cost_style)
	header.add_child(cost_panel)

	var cost_lbl := Label.new()
	cost_lbl.text = str(card.cost)
	cost_lbl.add_theme_font_size_override("font_size", 17)
	cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_panel.add_child(cost_lbl)

	var name_lbl := Label.new()
	name_lbl.text = card.name
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	name_lbl.add_theme_constant_override("shadow_offset_x", 1)
	name_lbl.add_theme_constant_override("shadow_offset_y", 2)
	name_lbl.modulate = Color(1.0, 0.95, 0.85)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(name_lbl)

	# Top-right prominent Weight badge (negative=velvet-pink, light=cyan, normal=slate, heavy=amber)
	var wt_col := Color(1.0, 0.54, 0.88) if card.weight < 0 else (Color(0.55, 0.86, 1.0) if card.weight <= 1 else (Color(0.98, 0.62, 0.34) if card.weight >= 4 else Color(0.76, 0.74, 0.72)))
	var wt_panel := PanelContainer.new()
	wt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wt_panel.tooltip_text = "Weight: %d (added to your Turn Order score when drawn)" % card.weight
	var wt_style := StyleBoxFlat.new()
	wt_style.bg_color = Color(0.08, 0.08, 0.12, 0.90)
	wt_style.border_color = wt_col
	wt_style.border_width_left = 2
	wt_style.border_width_right = 2
	wt_style.border_width_top = 2
	wt_style.border_width_bottom = 2
	wt_style.corner_radius_top_left = 6
	wt_style.corner_radius_top_right = 6
	wt_style.corner_radius_bottom_left = 6
	wt_style.corner_radius_bottom_right = 6
	wt_style.content_margin_left = 6
	wt_style.content_margin_right = 6
	wt_style.content_margin_top = 1
	wt_style.content_margin_bottom = 1
	wt_panel.add_theme_stylebox_override("panel", wt_style)
	header.add_child(wt_panel)

	var wt_lbl := Label.new()
	wt_lbl.text = str(card.weight)
	wt_lbl.add_theme_font_size_override("font_size", 15)
	wt_lbl.modulate = wt_col.lightened(0.22)
	wt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wt_panel.add_child(wt_lbl)

	return header

func _add_sin_pill(parent: Node, label_text: String, col: Color) -> void:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = col.darkened(0.45)
	st.border_color = col
	st.border_width_left = 1
	st.border_width_right = 1
	st.border_width_top = 1
	st.border_width_bottom = 1
	st.corner_radius_top_left = 5
	st.corner_radius_top_right = 5
	st.corner_radius_bottom_left = 5
	st.corner_radius_bottom_right = 5
	st.content_margin_left = 6
	st.content_margin_right = 6
	st.content_margin_top = 1
	st.content_margin_bottom = 1
	pill.add_theme_stylebox_override("panel", st)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.modulate = col.lightened(0.35)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(lbl)
	parent.add_child(pill)

func set_selected(val: bool) -> void:
	selected = val
	if base_style != null:
		base_style.border_color = Color(1.0, 0.92, 0.45) if selected else card.get_primary_color().lerp(Color(0.82, 0.68, 0.40), 0.25)
		base_style.border_width_left = 4 if selected else 3
		base_style.border_width_right = 4 if selected else 3
		base_style.border_width_top = 4 if selected else 3
		base_style.border_width_bottom = 4 if selected else 3
	modulate = Color(1.08, 1.05, 1.0) if selected else (Color(1, 1, 1) if playable else Color(0.65, 0.65, 0.65, 0.85))
	scale = Vector2(1.06, 1.06) if selected else Vector2.ONE

func set_playable(val: bool) -> void:
	playable = val
	if not selected:
		modulate = Color(1, 1, 1) if playable else Color(0.65, 0.65, 0.65, 0.85)

func _exit_tree() -> void:
	_hide_hover_tooltip()

func _on_hover(entered: bool) -> void:
	if not selected:
		scale = Vector2(1.04, 1.04) if entered else Vector2.ONE
	if entered and _kw_tooltip_text != "":
		_show_hover_tooltip()
	else:
		_hide_hover_tooltip()

func _show_hover_tooltip() -> void:
	_hide_hover_tooltip()
	if _kw_tooltip_text == "" or not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	_hover_tip_layer = CanvasLayer.new()
	_hover_tip_layer.layer = 100
	add_child(_hover_tip_layer)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.02, 0.07, 1.0)
	st.border_color = Color(0.92, 0.76, 0.38, 1.0)
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.85)
	st.shadow_size = 10
	st.shadow_offset = Vector2(0, 4)
	panel.add_theme_stylebox_override("panel", st)

	var lbl := Label.new()
	lbl.text = _kw_tooltip_text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(340, 0)
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88, 1.0))
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 1.0))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(lbl)
	_hover_tip_layer.add_child(panel)

	# Position cleanly above the card, clamped inside the viewport (re-clamp after layout for wrapped text)
	var position_tip := func():
		if not is_instance_valid(panel) or not is_inside_tree():
			return
		var card_rect := get_global_rect()
		var vp_size := get_viewport_rect().size
		var tip_size := panel.size if panel.size.y > 10.0 else panel.get_combined_minimum_size()
		var x := clampf(card_rect.position.x + (card_rect.size.x - tip_size.x) * 0.5, 16.0, vp_size.x - tip_size.x - 16.0)
		var y := card_rect.position.y - tip_size.y - 12.0
		if y < 16.0:
			y = minf(card_rect.end.y + 12.0, vp_size.y - tip_size.y - 16.0)
		panel.position = Vector2(x, y)
	position_tip.call()
	position_tip.call_deferred()

func _hide_hover_tooltip() -> void:
	if _hover_tip_layer != null and is_instance_valid(_hover_tip_layer):
		_hover_tip_layer.queue_free()
	_hover_tip_layer = null

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit(self)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			right_clicked.emit(self)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if _desc_label != null and is_instance_valid(_desc_label):
				var vbar := _desc_label.get_v_scroll_bar()
				if vbar != null and vbar.max_value > vbar.page:
					var delta_y := -22.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 22.0
					vbar.value = clampf(vbar.value + delta_y, vbar.min_value, vbar.max_value - vbar.page)
					accept_event()
