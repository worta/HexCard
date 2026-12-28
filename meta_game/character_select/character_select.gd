extends MarginContainer

@export var characters: Player

const ARCHETYPES: Array[Dictionary] = [
	{
		"name": "Velvet Dancer",
		"sin": Card.Sin.LUST,
		"hp": 42,
		"base_wt": 2,
		"souls": 20,
		"sprite": "hero_velvet_dancer",
		"tint": Color.WHITE,
		"lore": "She slipped past the Choir's wardens with a smile and a borrowed ribbon.",
		"role": "Agile skirmisher • Elusive & movement chains",
		"starter": "Starter (10): 3× Strike, 4× Run, Velvet Step, Silk Feint, Skirmish Waltz",
		"color": Color(0.92, 0.30, 0.64),
	},
	{
		"name": "Hollow Maw",
		"sin": Card.Sin.GLUTTONY,
		"hp": 56,
		"base_wt": 5,
		"souls": 20,
		"sprite": "hero_hollow_maw",
		"tint": Color.WHITE,
		"lore": "Once a keeper of the salt-cellars; now nothing fills him except the climb itself.",
		"role": "Sustain bruiser • Healing & Temp HP",
		"starter": "Starter (10): 4× Strike, 3× Run, Flesh Cushion, Bitter Feast, Gorge on Cinders",
		"color": Color(0.56, 0.78, 0.24),
	},
	{
		"name": "Cinder Zealot",
		"sin": Card.Sin.WRATH,
		"hp": 46,
		"base_wt": 4,
		"souls": 20,
		"sprite": "hero_heretic",
		"tint": Color.WHITE,
		"lore": "He burned his own name out of the ledger before the Seven fell.",
		"role": "Aggressive brawler • +1 STR, Burn & multi-hit",
		"starter": "Starter (10): 4× Strike, 3× Run, Flurry of Ash, Cauterize, Reckless Cleave",
		"color": Color(0.92, 0.28, 0.24),
	},
	{
		"name": "Mirror Thief",
		"sin": Card.Sin.ENVY,
		"hp": 40,
		"base_wt": 3,
		"souls": 25,
		"sprite": "hero_turncoat",
		"tint": Color.WHITE,
		"lore": "Carries shards of a glass that once hung above the throne.",
		"role": "Ranged sniper • Vulnerable & card stealing",
		"starter": "Starter (10): 3× Bolt, 4× Run, Green Gaze, Expose Weakness, Borrowed Allure",
		"color": Color(0.24, 0.80, 0.62),
	},
	{
		"name": "Gilded Broker",
		"sin": Card.Sin.GREED,
		"hp": 48,
		"base_wt": 4,
		"souls": 45,
		"sprite": "hero_gilded_broker",
		"tint": Color.WHITE,
		"lore": "Collects tolls on roads no one remembers building.",
		"role": "Economy tactician • +45 Souls & Souls-scaling",
		"starter": "Starter (10): 4× Strike, 3× Run, Midas' Toll, Gilded Knuckles, Sleight of Coin",
		"color": Color(0.96, 0.78, 0.24),
	},
	{
		"name": "Iron Sleeper",
		"sin": Card.Sin.SLOTH,
		"hp": 54,
		"base_wt": 6,
		"souls": 20,
		"sprite": "hero_iron_sleeper",
		"tint": Color.WHITE,
		"lore": "Stood guard for an age and refused to yield even after the bell stopped.",
		"role": "Fortress tank • Heavy Shield & Thorns",
		"starter": "Starter (10): 4× Strike, 3× Run, Briar Mantle, Iron Apathy, Heavy Hand",
		"color": Color(0.46, 0.54, 0.84),
	},
	{
		"name": "Fallen Sovereign",
		"sin": Card.Sin.PRIDE,
		"hp": 50,
		"base_wt": 4,
		"souls": 25,
		"sprite": "hero_penitent",
		"tint": Color(0.92, 0.80, 1.0),
		"lore": "Remembers a crown the Seven tried hard to erase from memory.",
		"role": "Apex duelist • Shield/STR finishers",
		"starter": "Starter (10): 4× Strike, 3× Run, Crown's Decree, Crown of Nails, Immaculate Blade",
		"color": Color(0.84, 0.58, 0.96),
	},
	{
		"name": "Apostate",
		"sin": -1,
		"hp": 48,
		"base_wt": 3,
		"souls": 20,
		"sprite": "hero_apostate",
		"tint": Color.WHITE,
		"lore": "Tore up every vow and wrote a darker one in the margins.",
		"role": "Wildcard • Forges a custom card & drafts from ALL 7 Sins",
		"starter": "Starter (8): 4× Strike, 2× Run, Velvet Step, Burden",
		"color": Color(0.74, 0.44, 0.96),
	},
]

var _current_index: int = 0
var _stage_cards: Array[Control] = []
var _dots_row: HBoxContainer = null
var _venial_overlay: Control = null
var _animating: bool = false

func _ready() -> void:
	var old_container: BoxContainer = $VBoxContainer/CharacterSelect
	old_container.visible = false

	var wrapper := VBoxContainer.new()
	wrapper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrapper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrapper.add_theme_constant_override("separation", 18)
	wrapper.alignment = BoxContainer.ALIGNMENT_CENTER
	old_container.get_parent().add_child(wrapper)
	old_container.get_parent().move_child(wrapper, old_container.get_index())

	var carousel_row := HBoxContainer.new()
	carousel_row.alignment = BoxContainer.ALIGNMENT_CENTER
	carousel_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	carousel_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	carousel_row.add_theme_constant_override("separation", 22)
	wrapper.add_child(carousel_row)

	var left_btn := Button.new()
	left_btn.theme_type_variation = &"SecondaryButton"
	left_btn.text = "◀"
	left_btn.custom_minimum_size = Vector2(64, 140)
	left_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left_btn.add_theme_font_size_override("font_size", 32)
	left_btn.pressed.connect(func(): _rotate(-1))
	carousel_row.add_child(left_btn)

	# 3-slot stage: previous peek, center spotlight, next peek
	var stage_row := HBoxContainer.new()
	stage_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stage_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_row.add_theme_constant_override("separation", 26)
	carousel_row.add_child(stage_row)

	for slot in range(3):
		var slot_host := CenterContainer.new()
		slot_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slot_host.custom_minimum_size = Vector2(540 if slot == 1 else 310, 520 if slot == 1 else 420)
		stage_row.add_child(slot_host)
		_stage_cards.append(slot_host)

	var right_btn := Button.new()
	right_btn.theme_type_variation = &"SecondaryButton"
	right_btn.text = "▶"
	right_btn.custom_minimum_size = Vector2(64, 140)
	right_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right_btn.add_theme_font_size_override("font_size", 32)
	right_btn.pressed.connect(func(): _rotate(1))
	carousel_row.add_child(right_btn)

	# Dot indicator bar to jump directly to any of the 8 characters
	_dots_row = HBoxContainer.new()
	_dots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots_row.add_theme_constant_override("separation", 10)
	wrapper.add_child(_dots_row)
	for i in range(ARCHETYPES.size()):
		var dot := Button.new()
		dot.text = "●"
		dot.custom_minimum_size = Vector2(36, 36)
		dot.flat = true
		dot.pressed.connect(func(): _jump_to(i))
		_dots_row.add_child(dot)

	var back_btn: Button = $VBoxContainer/BackButton
	back_btn.pressed.connect(func(): EventBus.scene_change_requested.emit(Main.SCENES.TITLE, {}))

	_rebuild_stage()

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_venial_overlay):
		return
	if event.is_action_pressed("ui_left"):
		_rotate(-1)
	elif event.is_action_pressed("ui_right"):
		_rotate(1)

func _rotate(delta: int) -> void:
	if _animating:
		return
	_current_index = posmod(_current_index + delta, ARCHETYPES.size())
	_rebuild_stage(delta)

func _jump_to(idx: int) -> void:
	if _animating or idx == _current_index:
		return
	var dir := 1 if idx > _current_index else -1
	_current_index = idx
	_rebuild_stage(dir)

func _rebuild_stage(anim_dir: int = 0) -> void:
	var n := ARCHETYPES.size()
	var indices := [
		posmod(_current_index - 1, n),
		_current_index,
		posmod(_current_index + 1, n),
	]
	for slot in range(3):
		var host := _stage_cards[slot]
		for c in host.get_children():
			c.queue_free()
		var info: Dictionary = ARCHETYPES[indices[slot]]
		var is_center := (slot == 1)
		var card := _build_carousel_card(info, is_center, indices[slot])
		host.add_child(card)
		if anim_dir != 0:
			card.modulate.a = 0.25 if is_center else 0.15
			card.scale = Vector2(0.94, 0.94) if is_center else Vector2(0.88, 0.88)
			card.pivot_offset = card.custom_minimum_size * 0.5
			var tw := create_tween()
			tw.tween_property(card, "modulate:a", 1.0 if is_center else 0.62, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(card, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			card.modulate.a = 1.0 if is_center else 0.62

	if _dots_row != null:
		for i in range(_dots_row.get_child_count()):
			var d := _dots_row.get_child(i) as Button
			var active := (i == _current_index)
			d.modulate = (ARCHETYPES[i]["color"] as Color).lightened(0.20) if active else Color(0.55, 0.50, 0.58, 0.55)
			d.add_theme_font_size_override("font_size", 22 if active else 14)

func _build_carousel_card(info: Dictionary, is_center: bool, idx: int) -> PanelContainer:
	var panel := PanelContainer.new()
	var w := 520 if is_center else 290
	var h := 510 if is_center else 390
	panel.custom_minimum_size = Vector2(w, h)
	var accent: Color = info["color"]
	var st := panel.get_theme_stylebox("panel", "PanelContainer").duplicate() as StyleBoxFlat
	if st != null:
		st.border_color = accent if is_center else accent.darkened(0.35)
		st.set_border_width_all(3 if is_center else 2)
		st.bg_color = Color(0.11, 0.08, 0.14, 0.96) if is_center else Color(0.08, 0.06, 0.10, 0.85)
		st.content_margin_left = 26 if is_center else 16
		st.content_margin_right = 26 if is_center else 16
		st.content_margin_top = 22 if is_center else 14
		st.content_margin_bottom = 22 if is_center else 14
		st.corner_radius_top_left = 14
		st.corner_radius_top_right = 14
		st.corner_radius_bottom_left = 14
		st.corner_radius_bottom_right = 14
		panel.add_theme_stylebox_override("panel", st)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12 if is_center else 8)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vb)

	# Sin banner pill
	var sin_id: int = int(info["sin"])
	var sin_name := str(Card.SIN_NAMES.get(sin_id, "All Sins")) if sin_id >= 0 else "Unbound • All 7 Sins"
	var sin_lbl := Label.new()
	sin_lbl.text = sin_name.to_upper()
	sin_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sin_lbl.modulate = accent.lightened(0.25)
	sin_lbl.add_theme_font_size_override("font_size", 14 if is_center else 12)
	vb.add_child(sin_lbl)

	# Title
	var name_lbl := Label.new()
	name_lbl.theme_type_variation = &"HeaderLabel"
	name_lbl.text = info["name"]
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.modulate = accent
	name_lbl.add_theme_font_size_override("font_size", 32 if is_center else 22)
	vb.add_child(name_lbl)

	# Animated sprite preview pedestal
	var spr_stage := Control.new()
	spr_stage.custom_minimum_size = Vector2(180 if is_center else 110, 128 if is_center else 92)
	spr_stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(spr_stage)
	var spr := _make_hero_preview_sprite(str(info["sprite"]), info["tint"] as Color, 118.0 if is_center else 82.0)
	if spr != null:
		spr.position = Vector2(spr_stage.custom_minimum_size.x * 0.5, spr_stage.custom_minimum_size.y * 0.56)
		spr_stage.add_child(spr)

	# Stats strip
	var stats := Label.new()
	stats.text = "HP %d   •   Wt %d   •   %d Souls" % [info["hp"], info["base_wt"], info["souls"]]
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.modulate = Color(0.96, 0.88, 0.68)
	stats.add_theme_font_size_override("font_size", 18 if is_center else 14)
	vb.add_child(stats)

	if is_center:
		var role_lbl := Label.new()
		role_lbl.text = info["role"]
		role_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		role_lbl.modulate = accent.lightened(0.30)
		role_lbl.add_theme_font_size_override("font_size", 16)
		vb.add_child(role_lbl)

		var lore_lbl := Label.new()
		lore_lbl.text = "\"%s\"" % str(info["lore"])
		lore_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lore_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lore_lbl.modulate = Color(0.86, 0.82, 0.78)
		lore_lbl.add_theme_font_size_override("font_size", 17)
		vb.add_child(lore_lbl)

		var deck_lbl := Label.new()
		deck_lbl.text = info["starter"]
		deck_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		deck_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		deck_lbl.modulate = Color(0.78, 0.76, 0.84)
		deck_lbl.add_theme_font_size_override("font_size", 15)
		deck_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(deck_lbl)

		var choose_btn := Button.new()
		choose_btn.theme_type_variation = &"AccentButton"
		choose_btn.text = "Choose " + str(info["name"])
		choose_btn.custom_minimum_size = Vector2(300, 52)
		choose_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		choose_btn.pressed.connect(_on_character_clicked.bind(str(info["name"]), sin_id))
		vb.add_child(choose_btn)
	else:
		var peek_btn := Button.new()
		peek_btn.theme_type_variation = &"SecondaryButton"
		peek_btn.text = "View"
		peek_btn.custom_minimum_size = Vector2(140, 38)
		peek_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		peek_btn.pressed.connect(func(): _jump_to(idx))
		vb.add_child(peek_btn)

	return panel

func _make_hero_preview_sprite(slug: String, tint: Color, desired_h: float) -> AnimatedSprite2D:
	var path := "res://assets/sprites/%s.png" % slug
	if not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	if tex == null:
		return null
	var h := tex.get_height()
	var w := tex.get_width()
	if h <= 0 or w <= 0:
		return null
	var fw_override: int = int(Unit.SPRITE_FRAME_WIDTH_OVERRIDES.get(slug, 0))
	var frame_count := maxi(1, int(round(float(w) / float(fw_override if fw_override > 0 else h))))
	var fw := fw_override if fw_override > 0 else int(float(w) / float(frame_count))
	var sf := SpriteFrames.new()
	sf.add_animation("idle")
	sf.set_animation_speed("idle", 7.0)
	sf.set_animation_loop("idle", true)
	for i in range(frame_count):
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(i * fw, 0, fw, h)
		sf.add_frame("idle", at)

	var char_min_y := h
	var char_max_y := 0
	var img := tex.get_image()
	if img != null:
		for y in range(h):
			for x in range(mini(fw, img.get_width())):
				if img.get_pixel(x, y).a > 0.08:
					if y < char_min_y: char_min_y = y
					if y > char_max_y: char_max_y = y
	var char_h := maxi(16, (char_max_y - char_min_y + 1) if char_max_y >= char_min_y else int(h * 0.35))
	var sc := desired_h / float(char_h)

	var spr := AnimatedSprite2D.new()
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.sprite_frames = sf
	spr.modulate = tint
	spr.scale = Vector2(sc, sc)
	spr.play("idle")
	return spr

func _on_character_clicked(character_name: String, primary_sin: int) -> void:
	if primary_sin < 0:
		GameStateNode.reset_run(character_name, -1)
		EventBus.scene_change_requested.emit(Main.SCENES.LEVEL_SELECT, {})
		return
	_open_venial_sin_picker(character_name, primary_sin)

func _open_venial_sin_picker(character_name: String, primary_sin: int) -> void:
	if is_instance_valid(_venial_overlay):
		_venial_overlay.queue_free()
	_venial_overlay = Control.new()
	_venial_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_venial_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.01, 0.03, 0.80)
	_venial_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_venial_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.theme_type_variation = &"OverlayPanel"
	panel.custom_minimum_size = Vector2(680, 360)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	panel.add_child(vb)

	var hdr := Label.new()
	hdr.theme_type_variation = &"HeaderLabel"
	hdr.text = "CHOOSE A VENIAL SIN"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hdr)

	var sub := Label.new()
	sub.text = "%s (%s) will draft combat rewards only from %s and your chosen Venial Sin.\n(Shops still stock cards from every Sin.)" % [
		character_name,
		str(Card.SIN_NAMES.get(primary_sin, "")),
		str(Card.SIN_NAMES.get(primary_sin, "")),
	]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(sub)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	vb.add_child(grid)

	for s in [Card.Sin.LUST, Card.Sin.GLUTTONY, Card.Sin.WRATH, Card.Sin.ENVY, Card.Sin.GREED, Card.Sin.SLOTH, Card.Sin.PRIDE]:
		if s == primary_sin:
			continue
		var btn := Button.new()
		btn.text = str(Card.SIN_NAMES.get(s, "Sin"))
		btn.custom_minimum_size = Vector2(180, 54)
		btn.modulate = (Card.SIN_COLORS.get(s, Color.WHITE) as Color).lightened(0.25)
		btn.pressed.connect(func():
			GameStateNode.reset_run(character_name, int(s))
			EventBus.scene_change_requested.emit(Main.SCENES.LEVEL_SELECT, {})
		)
		grid.add_child(btn)

	var cancel := Button.new()
	cancel.theme_type_variation = &"SecondaryButton"
	cancel.text = "Back"
	cancel.custom_minimum_size = Vector2(160, 42)
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel.pressed.connect(func(): _venial_overlay.queue_free())
	vb.add_child(cancel)
