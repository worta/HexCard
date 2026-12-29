extends Control

func _ready():
	_setup_dynamic_backdrop()
	var start_btn: Button = %StartButton
	var mp_btn: Button = %MultiplayerButton
	var editor_btn: Button = %CardEditorButton
	var tut_btn: Button = %TutorialButton
	start_btn.pressed.connect(_on_start)
	mp_btn.pressed.connect(_on_multiplayer)
	editor_btn.pressed.connect(_on_card_editor)
	tut_btn.pressed.connect(_on_tutorial)
	if SaveManager.is_first_launch():
		_highlight_tutorial_for_first_launch(tut_btn)
	if has_node("%BestiaryButton"):
		(%BestiaryButton as Button).pressed.connect(_on_bestiary)
	if has_node("%ContinueButton"):
		var cont_btn := %ContinueButton as Button
		cont_btn.visible = SaveManager.has_save(false)
		cont_btn.pressed.connect(func():
			if SaveManager.load_run(false):
				EventBus.scene_change_requested.emit(Main.SCENES.LEVEL_SELECT, {})
		)
	if has_node("%SettingsButton"):
		(%SettingsButton as Button).pressed.connect(func(): SaveManager.open_pause_menu(true))
	if has_node("%QuitButton"):
		(%QuitButton as Button).pressed.connect(_on_quit)

	var ver_lbl := Label.new()
	ver_lbl.theme_type_variation = &"MutedLabel"
	ver_lbl.text = "v%s" % UpdateManager.get_current_version()
	ver_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver_lbl.offset_left = -160
	ver_lbl.offset_top = -38
	ver_lbl.offset_right = -20
	ver_lbl.offset_bottom = -12
	ver_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver_lbl.add_theme_font_size_override("font_size", 15)
	add_child(ver_lbl)

	UpdateManager.check_on_startup()

func _setup_dynamic_backdrop() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var bg := get_node_or_null("Background") as TextureRect
	if bg != null:
		if ResourceLoader.exists("res://assets/backgrounds/main_menu_wrath.jpg"):
			var bg_tex := load("res://assets/backgrounds/main_menu_wrath.jpg") as Texture2D
			if bg_tex != null:
				bg.texture = bg_tex
				bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		if ResourceLoader.exists("res://main_game/shaders/menu_wrath_bg.gdshader"):
			var sh := load("res://main_game/shaders/menu_wrath_bg.gdshader") as Shader
			if sh != null:
				var mat := ShaderMaterial.new()
				mat.shader = sh
				bg.material = mat

	# Rising molten ember sparks behind the menu UI
	var embers := CPUParticles2D.new()
	embers.position = Vector2(960, 1080)
	embers.amount = 48
	embers.lifetime = 5.5
	embers.preprocess = 3.0
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(960, 40)
	embers.direction = Vector2(0.08, -1.0)
	embers.spread = 22.0
	embers.gravity = Vector2(0, -14.0)
	embers.initial_velocity_min = 45.0
	embers.initial_velocity_max = 115.0
	embers.scale_amount_min = 1.8
	embers.scale_amount_max = 4.5
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.75, 1.0])
	grad.colors = PackedColorArray([Color(1.0, 0.90, 0.45, 0.85), Color(1.0, 0.42, 0.12, 0.75), Color(0.65, 0.12, 0.08, 0.35), Color(0.15, 0.05, 0.05, 0.0)])
	embers.color_ramp = grad
	embers.emitting = true
	add_child(embers)
	move_child(embers, 1)

	# Slow drifting ash motes
	var ash := CPUParticles2D.new()
	ash.position = Vector2(960, 540)
	ash.amount = 28
	ash.lifetime = 8.0
	ash.preprocess = 4.0
	ash.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ash.emission_rect_extents = Vector2(960, 540)
	ash.direction = Vector2(1.0, -0.25)
	ash.spread = 35.0
	ash.gravity = Vector2(0, 4.0)
	ash.initial_velocity_min = 10.0
	ash.initial_velocity_max = 26.0
	ash.scale_amount_min = 1.2
	ash.scale_amount_max = 2.8
	ash.color = Color(0.85, 0.68, 0.60, 0.22)
	ash.emitting = true
	add_child(ash)
	move_child(ash, 2)

func _highlight_tutorial_for_first_launch(tut_btn: Button) -> void:
	if tut_btn == null:
		return
	tut_btn.theme_type_variation = &"AccentButton"
	tut_btn.text = "★  Tutorial  (Start Here)"
	tut_btn.tooltip_text = "First time playing? Try the quick tutorials to learn combat, turn order, and co-op targeting."
	var glow_style := StyleBoxFlat.new()
	glow_style.bg_color = Color(0.28, 0.14, 0.08, 0.96)
	glow_style.border_color = Color(1.0, 0.86, 0.34, 1.0)
	glow_style.set_border_width_all(3)
	glow_style.set_corner_radius_all(8)
	glow_style.shadow_color = Color(1.0, 0.78, 0.22, 0.55)
	glow_style.shadow_size = 10
	glow_style.content_margin_left = 14
	glow_style.content_margin_right = 14
	glow_style.content_margin_top = 8
	glow_style.content_margin_bottom = 8
	tut_btn.add_theme_stylebox_override("normal", glow_style)
	if DisplayServer.get_name() != "headless":
		var tw := create_tween().set_loops()
		tw.tween_property(tut_btn, "modulate", Color(1.18, 1.12, 0.88, 1.0), 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(tut_btn, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _on_start():
	SaveManager.mark_first_launch_seen()
	EventBus.scene_change_requested.emit(Main.SCENES.CHARACTER_SELECT, {})

func _on_multiplayer():
	SaveManager.mark_first_launch_seen()
	EventBus.scene_change_requested.emit(Main.SCENES.LOBBY, {})

func _on_quit():
	get_tree().quit()

func _on_card_editor():
	EventBus.scene_change_requested.emit(Main.SCENES.CARD_EDITOR, {})

func _on_tutorial():
	SaveManager.mark_first_launch_seen()
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.02, 0.01, 0.03, 0.84)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)

	var panel := PanelContainer.new()
	panel.theme_type_variation = &"OverlayPanel"
	panel.custom_minimum_size = Vector2(680, 0)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	panel.add_child(vb)

	var hdr := Label.new()
	hdr.theme_type_variation = &"HeaderLabel"
	hdr.text = "SELECT TUTORIAL"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.modulate = Color(1.0, 0.88, 0.42)
	vb.add_child(hdr)

	var sub := Label.new()
	sub.theme_type_variation = &"MutedLabel"
	sub.text = "Choose which training encounter to enter:"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	vb.add_child(sub)

	var basic_btn := Button.new()
	basic_btn.theme_type_variation = &"AccentButton"
	basic_btn.text = "Basic Combat"
	basic_btn.custom_minimum_size = Vector2(0, 54)
	basic_btn.pressed.connect(func():
		layer.queue_free()
		_start_basic_tutorial()
	)
	vb.add_child(basic_btn)

	var basic_desc := Label.new()
	basic_desc.theme_type_variation = &"MutedLabel"
	basic_desc.text = "Learn Energy, step-by-step movement, targeting, intents, and combat basics."
	basic_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	basic_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	basic_desc.add_theme_font_size_override("font_size", 15)
	vb.add_child(basic_desc)

	var turn_btn := Button.new()
	turn_btn.theme_type_variation = &"AccentButton"
	turn_btn.text = "Turn Order & Card Weight"
	turn_btn.custom_minimum_size = Vector2(0, 54)
	turn_btn.pressed.connect(func():
		layer.queue_free()
		_start_turn_order_tutorial()
	)
	vb.add_child(turn_btn)

	var turn_desc := Label.new()
	turn_desc.theme_type_variation = &"MutedLabel"
	turn_desc.text = "Survive at 4 HP: play heavy cards to draw light ones and steal a second turn before the enemy strikes."
	turn_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	turn_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	turn_desc.add_theme_font_size_override("font_size", 15)
	vb.add_child(turn_desc)

	var mp_tgt_btn := Button.new()
	mp_tgt_btn.theme_type_variation = &"AccentButton"
	mp_tgt_btn.text = "Co-op Enemy Targeting"
	mp_tgt_btn.custom_minimum_size = Vector2(0, 54)
	mp_tgt_btn.pressed.connect(func():
		layer.queue_free()
		_start_mp_targeting_tutorial()
	)
	vb.add_child(mp_tgt_btn)

	var mp_tgt_desc := Label.new()
	mp_tgt_desc.theme_type_variation = &"MutedLabel"
	mp_tgt_desc.text = "Master all 6 co-op targeting modes (Nearest, Stalker, Hunter, Rival, Zealot, Breaker) and reach the Bag of Gold unscathed."
	mp_tgt_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mp_tgt_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mp_tgt_desc.add_theme_font_size_override("font_size", 15)
	vb.add_child(mp_tgt_desc)

	var back_btn := Button.new()
	back_btn.theme_type_variation = &"SecondaryButton"
	back_btn.text = "Back"
	back_btn.custom_minimum_size = Vector2(180, 44)
	back_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back_btn.pressed.connect(func(): layer.queue_free())
	vb.add_child(back_btn)

func _start_basic_tutorial():
	GameStateNode.reset_run("Velvet Dancer")
	GameStateNode.is_tutorial_mode = true
	GameStateNode.tutorial_kind = "basic"
	var tut_lvl := Level.new()
	tut_lvl.act_number = 1
	tut_lvl.level_name = "Tutorial — The First Gate"
	tut_lvl.sin_type = Card.Sin.WRATH
	tut_lvl.demon_name = "Training Imp"
	tut_lvl.description = "Learn the basics and defeat a single Training Imp."
	tut_lvl.demon_offer = ""
	tut_lvl.is_boss = false
	tut_lvl.board_radius = 2
	tut_lvl.reward_souls = 0
	var imp := EnemyEncounters.create_chaff_imp(Vector2i(1, 0), 0.85)
	imp["name"] = "Training Imp"
	tut_lvl.enemy_configs = [imp]
	EventBus.scene_change_requested.emit(Main.SCENES.GAME, {"level": tut_lvl})

func _start_turn_order_tutorial():
	GameStateNode.reset_run("Cinder Zealot")
	GameStateNode.is_tutorial_mode = true
	GameStateNode.tutorial_kind = "turn_order"
	var tut_lvl := Level.new()
	tut_lvl.act_number = 1
	tut_lvl.level_name = "Tutorial — Turn Order & Weight"
	tut_lvl.sin_type = Card.Sin.WRATH
	tut_lvl.demon_name = "Training Executioner"
	tut_lvl.description = "Play heavy cards first, redraw light cards, and steal an extra turn before the Executioner strikes."
	tut_lvl.demon_offer = ""
	tut_lvl.is_boss = false
	tut_lvl.board_radius = 2
	tut_lvl.reward_souls = 0
	tut_lvl.enemy_configs = [{
		"name": "Training Executioner",
		"tier": Unit.EnemyTier.STANDARD,
		"hand_size": 1,
		"fixed_order": true,
		"hp": 26,
		"atk": 8,
		"range": 1,
		"base_weight": 4,
		"sin": Card.Sin.WRATH,
		"color": Color(0.85, 0.20, 0.18),
		"pos": Vector2i(0, 0),
		"deck_cards": [
			CardLibrary.make_card("Executioner's Chop", 1, [Card.Sin.WRATH], [Fx.damage(8, 1)], "Lethal strike.", "Common", &"tut_exec_strike", 4),
		],
	}]
	EventBus.scene_change_requested.emit(Main.SCENES.GAME, {"level": tut_lvl})

func _start_mp_targeting_tutorial():
	GameStateNode.reset_run("Velvet Dancer")
	GameStateNode.is_tutorial_mode = true
	GameStateNode.tutorial_kind = "mp_targeting"
	var tut_lvl := Level.new()
	tut_lvl.act_number = 1
	tut_lvl.level_name = "Tutorial — Co-op Enemy Targeting"
	tut_lvl.sin_type = Card.Sin.ENVY
	tut_lvl.demon_name = "Targeting Gauntlet"
	tut_lvl.description = "Use movement cards to evade every enemy targeting mode alongside your allies and reach the Bag of Gold."
	tut_lvl.demon_offer = ""
	tut_lvl.is_boss = false
	tut_lvl.board_radius = 3
	tut_lvl.reward_souls = 0
	tut_lvl.enemy_configs = [
		{
			"name": "Nearest Hound",
			"tier": Unit.EnemyTier.STANDARD,
			"hand_size": 1,
			"fixed_order": true,
			"hp": 40, "atk": 30, "range": 3, "base_weight": 30,
			"sin": Card.Sin.WRATH, "color": Color(0.88, 0.34, 0.24),
			"pos": Vector2i(-3, 2),
			"ai_targeting": Unit.AITargeting.NEAREST,
			"sprite": "res://assets/sprites/enemy_hellhound.png",
			"deck_cards": [
				CardLibrary.make_card("Pounce", 1, [Card.Sin.WRATH], [Fx.damage(30, 3)], "Strikes the closest hero in Range 3.", "Common", &"tut_tgt_nearest", 1),
			],
		},
		{
			"name": "Stalker Shade",
			"tier": Unit.EnemyTier.STANDARD,
			"hand_size": 1,
			"fixed_order": true,
			"hp": 40, "atk": 30, "range": 4, "base_weight": 30,
			"sin": Card.Sin.ENVY, "color": Color(0.68, 0.34, 0.92),
			"pos": Vector2i(0, -3),
			"ai_targeting": Unit.AITargeting.STALKER,
			"sprite": "res://assets/sprites/enemy_reaper.png",
			"deck_cards": [
				CardLibrary.make_card("Far Snipe", 1, [Card.Sin.ENVY], [Fx.damage(30, 4)], "Strikes the farthest hero in Range 4.", "Common", &"tut_tgt_stalker", 1),
			],
		},
		{
			"name": "Hunter Imp",
			"tier": Unit.EnemyTier.STANDARD,
			"hand_size": 1,
			"fixed_order": true,
			"hp": 40, "atk": 30, "range": 2, "base_weight": 30,
			"sin": Card.Sin.LUST, "color": Color(0.95, 0.28, 0.44),
			"pos": Vector2i(2, -3),
			"ai_targeting": Unit.AITargeting.HUNTER,
			"sprite": "res://assets/sprites/enemy_imp.png",
			"deck_cards": [
				CardLibrary.make_card("Cull the Weak", 1, [Card.Sin.LUST], [Fx.damage(30, 2)], "Strikes the lowest-HP hero in Range 2.", "Common", &"tut_tgt_hunter", 1),
			],
		},
		{
			"name": "Rival Brute",
			"tier": Unit.EnemyTier.STANDARD,
			"hand_size": 1,
			"fixed_order": true,
			"hp": 40, "atk": 30, "range": 2, "base_weight": 30,
			"sin": Card.Sin.PRIDE, "color": Color(0.96, 0.72, 0.24),
			"pos": Vector2i(1, 2),
			"ai_targeting": Unit.AITargeting.RIVAL,
			"sprite": "res://assets/sprites/enemy_brute.png",
			"deck_cards": [
				CardLibrary.make_card("Challenge", 1, [Card.Sin.PRIDE], [Fx.damage(30, 2)], "Strikes the highest-HP hero in Range 2.", "Common", &"tut_tgt_rival", 1),
			],
		},
		{
			"name": "Zealot Cultist",
			"tier": Unit.EnemyTier.STANDARD,
			"hand_size": 1,
			"fixed_order": true,
			"hp": 40, "atk": 30, "range": 2, "base_weight": 30,
			"sin": Card.Sin.WRATH, "color": Color(0.96, 0.46, 0.18),
			"pos": Vector2i(2, 0),
			"ai_targeting": Unit.AITargeting.ZEALOT,
			"sprite": "res://assets/sprites/enemy_cultist.png",
			"deck_cards": [
				CardLibrary.make_card("Purge Afflicted", 1, [Card.Sin.WRATH], [Fx.damage(30, 2)], "Strikes the most debuffed hero in Range 2.", "Common", &"tut_tgt_zealot", 1),
			],
		},
		{
			"name": "Breaker Golem",
			"tier": Unit.EnemyTier.STANDARD,
			"hand_size": 1,
			"fixed_order": true,
			"hp": 40, "atk": 30, "range": 2, "base_weight": 30,
			"sin": Card.Sin.SLOTH, "color": Color(0.42, 0.80, 0.96),
			"pos": Vector2i(1, -2),
			"ai_targeting": Unit.AITargeting.BREAKER,
			"sprite": "res://assets/sprites/enemy_golem.png",
			"deck_cards": [
				CardLibrary.make_card("Shatter Ward", 1, [Card.Sin.SLOTH], [Fx.damage(30, 2)], "Strikes the most shielded hero in Range 2.", "Common", &"tut_tgt_breaker", 1),
			],
		},
	]
	EventBus.scene_change_requested.emit(Main.SCENES.GAME, {"level": tut_lvl})

func _on_bestiary() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.02, 0.01, 0.03, 0.84)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)

	var panel := PanelContainer.new()
	panel.theme_type_variation = &"OverlayPanel"
	panel.custom_minimum_size = Vector2(920, 620)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var hdr := Label.new()
	hdr.theme_type_variation = &"TitleLabel"
	hdr.text = "BESTIARY & CHRONICLE"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.modulate = Color(1.0, 0.88, 0.45)
	vb.add_child(hdr)

	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 12)
	vb.add_child(tabs)

	var bosses_tab_btn := Button.new()
	bosses_tab_btn.theme_type_variation = &"AccentButton"
	bosses_tab_btn.text = "Bosses & Endings"
	bosses_tab_btn.custom_minimum_size = Vector2(200, 38)
	tabs.add_child(bosses_tab_btn)

	var glossary_tab_btn := Button.new()
	glossary_tab_btn.theme_type_variation = &"SecondaryButton"
	glossary_tab_btn.text = "Keyword Glossary"
	glossary_tab_btn.custom_minimum_size = Vector2(200, 38)
	tabs.add_child(glossary_tab_btn)

	var bosses_box := VBoxContainer.new()
	bosses_box.add_theme_constant_override("separation", 10)
	bosses_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(bosses_box)

	var endings_list: Array[String] = []
	for e in GameStateNode.unlocked_endings.keys():
		endings_list.append(str(e))
	var end_lbl := Label.new()
	end_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_lbl.text = "Endings Unlocked: " + (", ".join(endings_list) if not endings_list.is_empty() else "None yet")
	end_lbl.modulate = Color(0.82, 0.90, 1.0)
	bosses_box.add_child(end_lbl)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 6)
	bosses_box.add_child(grid)

	var all_sins: Array[int] = [
		Card.Sin.LUST, Card.Sin.GLUTTONY, Card.Sin.WRATH,
		Card.Sin.ENVY, Card.Sin.GREED, Card.Sin.SLOTH, Card.Sin.PRIDE
	]
	for s in all_sins:
		var sname: String = Card.SIN_NAMES.get(s, "Sin")
		var scol: Color = Card.SIN_COLORS.get(s, Color.WHITE)
		for b_cfg in EnemyEncounters.get_bosses_for_sin(s, Vector2i.ZERO, 1.0):
			var bname: String = str(b_cfg.get("name", "Boss"))
			var defeated := GameStateNode.bestiary_defeated.has(bname)
			var seen := GameStateNode.bestiary_seen.has(bname)
			var lbl := Label.new()
			if defeated:
				lbl.text = "✓  [%s] %s  — Defeated" % [sname, bname]
				lbl.modulate = scol.lightened(0.30)
			elif seen:
				lbl.text = "◉  [%s] %s  — Seen" % [sname, bname]
				lbl.modulate = Color(0.85, 0.82, 0.78)
			else:
				lbl.text = "?  [%s] Unencountered Sovereign" % sname
				lbl.modulate = Color(0.50, 0.46, 0.52)
			lbl.add_theme_font_size_override("font_size", 16)
			grid.add_child(lbl)

	# --- KEYWORD & STACKING GLOSSARY TAB ---
	var glossary_scroll := ScrollContainer.new()
	glossary_scroll.custom_minimum_size = Vector2(860, 400)
	glossary_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	glossary_scroll.visible = false
	vb.add_child(glossary_scroll)

	var glossary_list := VBoxContainer.new()
	glossary_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	glossary_list.add_theme_constant_override("separation", 8)
	glossary_scroll.add_child(glossary_list)

	var entries: Array = [
		["Shield (SHD)", Color(0.42, 0.84, 0.98), "Blocks incoming damage before Temp HP and HP. Stacks additively. Resets to 0 at the start of the unit's next turn."],
		["Temp HP", Color(0.56, 0.92, 0.62), "Bonus hit points absorbed after Shield and before real HP. Stacks additively and lasts for the entire combat."],
		["Strength (STR)", Color(1.0, 0.66, 0.28), "Adds flat bonus damage to each attack hit (per hit on multi-hit cards!). Stacks additively; duration is stated on the card (This Turn or This Combat)."],
		["Burn (BRN)", Color(1.0, 0.52, 0.16), "Stacks additively. At the start of the unit's turn, deals FULL stacks as damage to self and HALF stacks (floor) to all adjacent units, then decays by 1 stack."],
		["Vulnerable (VUL)", Color(0.96, 0.44, 0.44), "Unit takes +50% incoming damage (rounded up). Stacks represent turns remaining; decreases by 1 at the start of the unit's turn."],
		["Thorns (THN)", Color(0.84, 0.64, 0.98), "When hit by an attacker, deals stacks back as damage to the attacker. Stacks additively for the combat."],
		["Taunt", Color(0.96, 0.82, 0.34), "In co-op, enemies prioritize living players with Taunt over other AI targeting rules. Stacks are turns remaining; decreases by 1 at turn start."],
		["Elusive (ELV)", Color(0.76, 0.54, 0.98), "Automatically dodges/sidesteps when an enemy steps adjacent (consuming 1 stack). Stacks additively."],
		["Weight (Wt) & Turn Order", Color(0.92, 0.86, 0.72), "Lower total Weight acts sooner! Each unit's next turn adds its Base Wt + remaining Hand Wt. Ties go to whoever waited longest since their last turn."],
		["Hand Size & Refill", Color(0.82, 0.88, 0.96), "At turn end you keep unplayed cards and draw only enough to refill up to 5. Maximum hand size is 8 (excess must be discarded at turn end)."],
		["Exhaust", Color(0.78, 0.64, 0.56), "Removed from combat after being played (never reshuffled into Discard). Applies to both player and enemy cards."],
		["Devour", Color(0.68, 0.90, 0.36), "Exhausts a random other card in your Hand to trigger a bonus (e.g. draw, energy, or stats)."],
		["Venial Sin", Color(0.96, 0.78, 0.42), "Your chosen secondary Sin at character select. Combat draft rewards only pull from your Primary Sin, Venial Sin, and any Sins unlocked via Pact events. Shops stock all Sins."],
		["Corruption", Color(0.86, 0.34, 0.52), "Tracks dark bargains taken during the run. Affects your ending when you clear the final Act."],
		["Ember Pit", Color(1.0, 0.50, 0.16), "Hazard tile: stepping or being pushed onto it deals 3 damage and applies 2 Burn."],
		["Cursed Mire", Color(0.66, 0.54, 0.96), "Hazard tile: moving onto it adds +2 Weight to the movement card."],
		["Cracked Pillar", Color(0.72, 0.68, 0.74), "Obstacle tile: blocks movement and unit placement."],
		["Soul Urn", Color(0.96, 0.80, 0.38), "Interactable tile: stepping onto it shatters the urn and heals 5 HP."],
		["Mirror Shard", Color(0.32, 0.86, 0.74), "Interactable tile: standing here reflects 3 damage back to attackers."],
		["Bell of Ash", Color(0.90, 0.72, 0.34), "Interactable tile: stepping onto it rings the bell and pushes all units within 2 hexes back by 1."],
		["Abyssal Pit", Color(0.72, 0.42, 0.98), "Lethal Hazard: stepping or being pushed here strips Shield/Temp HP and kills the unit instantly!"],
		["Powder Keg", Color(0.98, 0.36, 0.28), "Explosive tile: stepping or being pushed here detonates in radius 1 for 14 damage + 2 Burn to all units nearby."],
	]
	for item in entries:
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		var k_lbl := Label.new()
		k_lbl.text = str(item[0])
		k_lbl.modulate = item[1] as Color
		k_lbl.add_theme_font_size_override("font_size", 17)
		row.add_child(k_lbl)
		var d_lbl := Label.new()
		d_lbl.text = str(item[2])
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.modulate = Color(0.88, 0.85, 0.82)
		d_lbl.add_theme_font_size_override("font_size", 14)
		row.add_child(d_lbl)
		var sep := HSeparator.new()
		row.add_child(sep)
		glossary_list.add_child(row)

	bosses_tab_btn.pressed.connect(func():
		bosses_box.visible = true
		glossary_scroll.visible = false
		bosses_tab_btn.theme_type_variation = &"AccentButton"
		glossary_tab_btn.theme_type_variation = &"SecondaryButton"
	)
	glossary_tab_btn.pressed.connect(func():
		bosses_box.visible = false
		glossary_scroll.visible = true
		bosses_tab_btn.theme_type_variation = &"SecondaryButton"
		glossary_tab_btn.theme_type_variation = &"AccentButton"
	)

	var close_btn := Button.new()
	close_btn.theme_type_variation = &"AccentButton"
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(200, 44)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func(): layer.queue_free())
	vb.add_child(close_btn)
