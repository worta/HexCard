@tool
extends MarginContainer

const EFFECTS_DIR := "res://main_game/cards/effects"
const CARDS_DATA_DIR := "res://main_game/cards/data"

const SKIP_EFFECT_FILES: Array[String] = ["Effect.gd", "EffectContext.gd", "Fx.gd"]
const IGNORED_PROPS: Array[String] = ["target_type", "ai_info", "script", "resource_local_to_scene", "resource_path", "resource_name"]

const SIN_ORDER: Array[int] = [
	Card.Sin.LUST,
	Card.Sin.GLUTTONY,
	Card.Sin.WRATH,
	Card.Sin.ENVY,
	Card.Sin.GREED,
	Card.Sin.SLOTH,
	Card.Sin.PRIDE,
]

const RARITIES: Array[String] = ["Common", "Rare", "Forbidden"]
const TARGET_CAT_NAMES: Array[String] = ["Self", "Enemy", "Ally", "Empty Hex", "Any Hex", "Unit"]
const AREA_TYPE_NAMES: Array[String] = ["Single", "Line", "Ring", "Radius"]
const AI_INFO_NAMES: Array[String] = ["Neutral", "Move", "Attack", "Defend", "Buff", "Debuff"]

# Discovered effect scripts: Array of { "name": String, "path": String, "script": GDScript }
var _effect_defs: Array[Dictionary] = []
# Browser entries: Array of { "card": Card, "source": String ("tres" or "builtin"), "path": String }
var _browser_entries: Array[Dictionary] = []

var _current_card: Card = null
var _current_path: String = ""
var _updating_ui: bool = false

# Browser UI
var _search_edit: LineEdit
var _sin_filter: OptionButton
var _card_list: ItemList
var _status_label: Label

# Editor UI
var _id_edit: LineEdit
var _name_edit: LineEdit
var _cost_spin: SpinBox
var _rarity_opt: OptionButton
var _weight_spin: SpinBox
var _exhaust_check: CheckBox
var _pack_id_edit: LineEdit
var _flavor_edit: LineEdit
var _custom_desc_edit: LineEdit
var _sin_checks: Dictionary = {} # sin_int -> CheckBox
var _add_effect_opt: OptionButton
var _effects_box: VBoxContainer
var _delete_btn: Button

# Preview UI
var _preview_host: Control

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("margin_left", 10)
	add_theme_constant_override("margin_right", 10)
	add_theme_constant_override("margin_top", 10)
	add_theme_constant_override("margin_bottom", 10)

	_build_ui()
	refresh_all()
	if _browser_entries.size() > 0:
		_load_entry(0)
	else:
		_on_new_card()

func _build_ui() -> void:
	var root_split := HSplitContainer.new()
	root_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(root_split)

	# --- LEFT: Card Browser ---
	var left_panel := VBoxContainer.new()
	left_panel.custom_minimum_size = Vector2(280, 0)
	left_panel.add_theme_constant_override("separation", 6)
	root_split.add_child(left_panel)

	var browser_hdr := Label.new()
	browser_hdr.text = "Card Browser"
	browser_hdr.add_theme_font_size_override("font_size", 18)
	left_panel.add_child(browser_hdr)

	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "Search name or id..."
	_search_edit.text_changed.connect(func(_t): _rebuild_card_list())
	left_panel.add_child(_search_edit)

	_sin_filter = OptionButton.new()
	_sin_filter.add_item("All Sins", 99)
	for s in SIN_ORDER:
		_sin_filter.add_item(Card.SIN_NAMES[s], s)
	_sin_filter.item_selected.connect(func(_i): _rebuild_card_list())
	left_panel.add_child(_sin_filter)

	_card_list = ItemList.new()
	_card_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card_list.item_selected.connect(_on_list_item_selected)
	left_panel.add_child(_card_list)

	var list_btns := HBoxContainer.new()
	list_btns.add_theme_constant_override("separation", 6)
	left_panel.add_child(list_btns)

	var new_btn := Button.new()
	new_btn.text = "New"
	new_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_btn.pressed.connect(_on_new_card)
	list_btns.add_child(new_btn)

	var dup_btn := Button.new()
	dup_btn.text = "Duplicate"
	dup_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dup_btn.pressed.connect(_on_duplicate_card)
	list_btns.add_child(dup_btn)

	var ref_btn := Button.new()
	ref_btn.text = "Refresh"
	ref_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ref_btn.pressed.connect(refresh_all)
	list_btns.add_child(ref_btn)

	# --- RIGHT: Editor + Live Preview ---
	var right_split := HSplitContainer.new()
	right_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_split.add_child(right_split)

	# CENTER: Card & Effects Editor
	var editor_outer := VBoxContainer.new()
	editor_outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	editor_outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	editor_outer.add_theme_constant_override("separation", 8)
	right_split.add_child(editor_outer)

	var top_actions := HBoxContainer.new()
	top_actions.add_theme_constant_override("separation", 6)
	editor_outer.add_child(top_actions)

	var save_btn := Button.new()
	save_btn.text = "Save .tres"
	save_btn.visible = Engine.is_editor_hint()
	save_btn.pressed.connect(_on_save_card)
	top_actions.add_child(save_btn)

	_pack_id_edit = LineEdit.new()
	_pack_id_edit.custom_minimum_size = Vector2(120, 0)
	_pack_id_edit.placeholder_text = "mod_pack_id"
	_pack_id_edit.text = "my_pack"
	_pack_id_edit.tooltip_text = "Mod pack folder under mods/<pack_id>/"
	top_actions.add_child(_pack_id_edit)

	var export_pack_btn := Button.new()
	export_pack_btn.text = "Save Mod (.json)"
	export_pack_btn.pressed.connect(_on_save_to_mod_pack)
	top_actions.add_child(export_pack_btn)

	var open_mods_btn := Button.new()
	open_mods_btn.text = "Mods Dir"
	open_mods_btn.pressed.connect(func():
		var mm := _get_mod_manager()
		if mm != null:
			mm.call("open_mods_folder")
		else:
			var p := ProjectSettings.globalize_path("res://mods")
			DirAccess.make_dir_recursive_absolute(p)
			OS.shell_open(p)
	)
	top_actions.add_child(open_mods_btn)

	_delete_btn = Button.new()
	_delete_btn.text = "Delete .tres"
	_delete_btn.visible = Engine.is_editor_hint()
	_delete_btn.pressed.connect(_on_delete_card)
	top_actions.add_child(_delete_btn)

	_status_label = Label.new()
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.clip_text = true
	_status_label.modulate = Color(0.85, 0.85, 0.72)
	editor_outer.add_child(_status_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	editor_outer.add_child(scroll)

	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 8)
	scroll.add_child(form)

	var meta_grid := GridContainer.new()
	meta_grid.columns = 2
	meta_grid.add_theme_constant_override("h_separation", 12)
	meta_grid.add_theme_constant_override("v_separation", 6)
	form.add_child(meta_grid)

	# ID row with auto-slugify
	meta_grid.add_child(_make_label("ID"))
	var id_row := HBoxContainer.new()
	id_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_grid.add_child(id_row)
	_id_edit = LineEdit.new()
	_id_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_id_edit.placeholder_text = "snake_case_id"
	_id_edit.text_changed.connect(func(t):
		if _updating_ui or _current_card == null:
			return
		_current_card.id = StringName(t.strip_edges())
		_update_preview()
	)
	id_row.add_child(_id_edit)
	var slug_btn := Button.new()
	slug_btn.text = "From Name"
	slug_btn.pressed.connect(func():
		if _current_card == null:
			return
		_id_edit.text = String(Card.slugify(_name_edit.text))
		_current_card.id = StringName(_id_edit.text)
		_update_preview()
	)
	id_row.add_child(slug_btn)

	# Name
	meta_grid.add_child(_make_label("Name"))
	_name_edit = LineEdit.new()
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text_changed.connect(func(t):
		if _updating_ui or _current_card == null:
			return
		_current_card.name = t
		_update_preview()
	)
	meta_grid.add_child(_name_edit)

	# Cost
	meta_grid.add_child(_make_label("Cost"))
	_cost_spin = SpinBox.new()
	_cost_spin.min_value = 0
	_cost_spin.max_value = 10
	_cost_spin.step = 1
	_cost_spin.value_changed.connect(func(v):
		if _updating_ui or _current_card == null:
			return
		_current_card.cost = int(v)
		_update_preview()
	)
	meta_grid.add_child(_cost_spin)

	# Rarity
	meta_grid.add_child(_make_label("Rarity"))
	_rarity_opt = OptionButton.new()
	for r in RARITIES:
		_rarity_opt.add_item(r)
	_rarity_opt.item_selected.connect(func(idx):
		if _updating_ui or _current_card == null:
			return
		_current_card.rarity = RARITIES[idx]
		_update_preview()
	)
	meta_grid.add_child(_rarity_opt)

	# Weight
	meta_grid.add_child(_make_label("Weight"))
	_weight_spin = SpinBox.new()
	_weight_spin.min_value = 0
	_weight_spin.max_value = 100
	_weight_spin.step = 1
	_weight_spin.value_changed.connect(func(v):
		if _updating_ui or _current_card == null:
			return
		_current_card.weight = int(v)
		_update_preview()
	)
	meta_grid.add_child(_weight_spin)

	# Exhaust
	meta_grid.add_child(_make_label("Exhaust"))
	_exhaust_check = CheckBox.new()
	_exhaust_check.text = "Destroy after playing this combat"
	_exhaust_check.toggled.connect(func(on: bool):
		if _updating_ui or _current_card == null:
			return
		_current_card.exhaust = on
		_update_preview()
	)
	meta_grid.add_child(_exhaust_check)

	# Flavor
	meta_grid.add_child(_make_label("Flavor"))
	_flavor_edit = LineEdit.new()
	_flavor_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_flavor_edit.text_changed.connect(func(t):
		if _updating_ui or _current_card == null:
			return
		_current_card.flavor = t
		_update_preview()
	)
	meta_grid.add_child(_flavor_edit)

	# Custom description
	meta_grid.add_child(_make_label("Custom Desc"))
	_custom_desc_edit = LineEdit.new()
	_custom_desc_edit.placeholder_text = "(Optional override; auto-generated from effects if empty)"
	_custom_desc_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_custom_desc_edit.text_changed.connect(func(t):
		if _updating_ui or _current_card == null:
			return
		_current_card.custom_description = t
		_update_preview()
	)
	meta_grid.add_child(_custom_desc_edit)

	# Sins checkboxes
	var sin_hdr := Label.new()
	sin_hdr.text = "Sins"
	sin_hdr.add_theme_font_size_override("font_size", 15)
	form.add_child(sin_hdr)

	var sin_row := HFlowContainer.new()
	sin_row.add_theme_constant_override("h_separation", 10)
	form.add_child(sin_row)
	for s in SIN_ORDER:
		var cb := CheckBox.new()
		cb.text = Card.SIN_NAMES[s]
		cb.modulate = Card.SIN_COLORS[s].lightened(0.25)
		cb.toggled.connect(func(_pressed):
			if _updating_ui or _current_card == null:
				return
			var arr: Array[int] = []
			for sin_val in SIN_ORDER:
				if (_sin_checks[sin_val] as CheckBox).button_pressed:
					arr.append(sin_val)
			_current_card.sins = arr
			_update_preview()
		)
		sin_row.add_child(cb)
		_sin_checks[s] = cb

	form.add_child(HSeparator.new())

	# Effects section
	var eff_bar := HBoxContainer.new()
	eff_bar.add_theme_constant_override("separation", 8)
	form.add_child(eff_bar)

	var eff_hdr := Label.new()
	eff_hdr.text = "Effects (auto-discovered)"
	eff_hdr.add_theme_font_size_override("font_size", 16)
	eff_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eff_bar.add_child(eff_hdr)

	_add_effect_opt = OptionButton.new()
	_add_effect_opt.custom_minimum_size = Vector2(190, 0)
	eff_bar.add_child(_add_effect_opt)

	var add_eff_btn := Button.new()
	add_eff_btn.text = "+ Add Effect"
	add_eff_btn.pressed.connect(_on_add_effect)
	eff_bar.add_child(add_eff_btn)

	_effects_box = VBoxContainer.new()
	_effects_box.add_theme_constant_override("separation", 10)
	form.add_child(_effects_box)

	# --- RIGHT: Live Card Preview ---
	var preview_col := VBoxContainer.new()
	preview_col.custom_minimum_size = Vector2(240, 0)
	preview_col.add_theme_constant_override("separation", 10)
	right_split.add_child(preview_col)

	var prev_hdr := Label.new()
	prev_hdr.text = "Live Preview"
	prev_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prev_hdr.add_theme_font_size_override("font_size", 16)
	preview_col.add_child(prev_hdr)

	var prev_center := CenterContainer.new()
	prev_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_col.add_child(prev_center)

	_preview_host = Control.new()
	_preview_host.custom_minimum_size = Vector2(196, 260)
	prev_center.add_child(_preview_host)

func _make_label(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.custom_minimum_size = Vector2(96, 0)
	return l

func refresh_all() -> void:
	_discover_effects()
	_populate_effect_dropdown()
	_load_browser_entries()
	_rebuild_card_list()
	if _current_card != null:
		_rebuild_effects_ui()
		_update_preview()

func _discover_effects() -> void:
	_effect_defs.clear()
	var seen: Dictionary = {}
	var base_effect_script := load("res://main_game/cards/effects/Effect.gd") as GDScript
	var dir := DirAccess.open(EFFECTS_DIR)
	if dir != null:
		dir.list_dir_begin()
		var fname := dir.get_next()
		while fname != "":
			if not dir.current_is_dir():
				var clean := fname
				if clean.ends_with(".remap"):
					clean = clean.substr(0, clean.length() - 6)
				if clean.ends_with(".gdc"):
					clean = clean.substr(0, clean.length() - 4) + ".gd"
				if clean.ends_with(".gd") and not (clean in SKIP_EFFECT_FILES) and not seen.has(clean):
					seen[clean] = true
					var path := EFFECTS_DIR.path_join(clean)
					if ResourceLoader.exists(path):
						var scr := load(path)
						if scr is GDScript and _inherits_from_effect(scr, base_effect_script):
							var cls := String(scr.get_global_name())
							if cls == "":
								cls = clean.get_basename()
							_effect_defs.append({
								"name": cls,
								"path": path,
								"script": scr,
							})
			fname = dir.get_next()
		dir.list_dir_end()
	# Fallback explicit list so exported standalone builds always show every built-in effect
	if _effect_defs.is_empty():
		var fallback_files: Array[String] = [
			"AddCardEffect.gd", "AddPowerEffect.gd", "BetrayalEffect.gd", "BurnEffect.gd",
			"DamageEffect.gd", "DrawEffect.gd", "ElusiveEffect.gd", "EnergyEffect.gd",
			"ExhaustCardEffect.gd", "HealEffect.gd", "IncreaseWeightEffect.gd", "MoveSteps.gd",
			"PullEffect.gd", "PushEffect.gd", "SelfDamageEffect.gd", "ShieldEffect.gd",
			"SoulScaleDamageEffect.gd", "StealCardEffect.gd", "StrengthEffect.gd", "SwapEffect.gd",
			"TauntEffect.gd", "TempHpEffect.gd", "ThornsEffect.gd", "TransferDebuffsEffect.gd",
			"VulnerableEffect.gd",
		]
		for clean in fallback_files:
			var path := EFFECTS_DIR.path_join(clean)
			if ResourceLoader.exists(path):
				var scr := load(path)
				if scr is GDScript:
					var cls := String(scr.get_global_name())
					if cls == "":
						cls = clean.get_basename()
					_effect_defs.append({"name": cls, "path": path, "script": scr})
	_effect_defs.sort_custom(func(a, b): return a["name"] < b["name"])

func _inherits_from_effect(scr: Script, base_eff: Script) -> bool:
	var curr := scr.get_base_script()
	while curr != null:
		if curr == base_eff:
			return true
		curr = curr.get_base_script()
	return false

func _populate_effect_dropdown() -> void:
	if _add_effect_opt == null:
		return
	_add_effect_opt.clear()
	for i in range(_effect_defs.size()):
		_add_effect_opt.add_item(_effect_defs[i]["name"], i)

func _load_browser_entries() -> void:
	_browser_entries.clear()
	var seen_ids: Dictionary = {}

	# Custom .tres cards first (take priority over built-in defaults)
	if DirAccess.dir_exists_absolute(CARDS_DATA_DIR):
		var dir := DirAccess.open(CARDS_DATA_DIR)
		if dir != null:
			dir.list_dir_begin()
			var fname := dir.get_next()
			while fname != "":
				if not dir.current_is_dir() and fname.ends_with(".tres"):
					var path := CARDS_DATA_DIR.path_join(fname)
					var res := load(path)
					if res is Card:
						var c := (res as Card).duplicate(true) as Card
						var cid := c.get_effective_id()
						c.id = cid
						seen_ids[cid] = true
						_browser_entries.append({
							"card": c,
							"source": "tres",
							"path": path,
						})
				fname = dir.get_next()
			dir.list_dir_end()

	# Built-in code cards from CardLibrary
	var builtins: Array[Card] = [CardLibrary.create_walk(), CardLibrary.create_strike(), CardLibrary.create_ward(), CardLibrary.create_burden()]
	builtins.append_array(CardLibrary.create_all_draftable_cards())
	for c in builtins:
		var cid := c.get_effective_id()
		if seen_ids.has(cid):
			continue
		seen_ids[cid] = true
		_browser_entries.append({
			"card": c.duplicate(true) as Card,
			"source": "builtin",
			"path": "",
		})

func _rebuild_card_list() -> void:
	if _card_list == null:
		return
	_card_list.clear()
	var query := _search_edit.text.strip_edges().to_lower()
	var sin_idx := _sin_filter.selected
	var filter_sin: int = -1 if sin_idx <= 0 else _sin_filter.get_item_id(sin_idx)

	for i in range(_browser_entries.size()):
		var entry: Dictionary = _browser_entries[i]
		var c: Card = entry["card"]
		if filter_sin >= 0 and not (filter_sin in c.sins):
			continue
		if query != "":
			var hay := (c.name + " " + String(c.get_effective_id())).to_lower()
			if not hay.contains(query):
				continue
		var tag := "[.tres]" if entry["source"] == "tres" else "[built-in]"
		var item_idx := _card_list.add_item("%s (%s) %s" % [c.name, String(c.get_effective_id()), tag])
		_card_list.set_item_metadata(item_idx, i)

func _on_list_item_selected(item_idx: int) -> void:
	var entry_idx: int = _card_list.get_item_metadata(item_idx)
	_load_entry(entry_idx)

func _load_entry(entry_idx: int) -> void:
	if entry_idx < 0 or entry_idx >= _browser_entries.size():
		return
	var entry: Dictionary = _browser_entries[entry_idx]
	_current_card = (entry["card"] as Card).duplicate(true) as Card
	_current_path = entry["path"]
	_sync_card_fields_to_ui()
	_status_label.text = ("Loaded: " + _current_path) if _current_path != "" else "Editing built-in card (Save creates .tres override)"

func _on_new_card() -> void:
	_current_card = Card.new()
	_current_card.name = "New Card"
	_current_card.id = &"new_card"
	_current_card.cost = 1
	_current_card.rarity = "Common"
	_current_card.weight = 1
	_current_path = ""
	_sync_card_fields_to_ui()
	_status_label.text = "New unsaved card"

func _on_duplicate_card() -> void:
	if _current_card == null:
		return
	_current_card = _current_card.duplicate(true) as Card
	_current_card.name += " Copy"
	_current_card.id = Card.slugify(_current_card.name)
	_current_path = ""
	_sync_card_fields_to_ui()
	_status_label.text = "Duplicated card (unsaved)"

func _get_mod_manager() -> Node:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("ModManager")
	return null

func _on_save_to_mod_pack() -> void:
	if _current_card == null:
		return
	var pack_id := _pack_id_edit.text.strip_edges() if _pack_id_edit != null else "my_pack"
	if pack_id == "":
		pack_id = "my_pack"
	var mm := _get_mod_manager()
	if mm != null:
		var out_path := str(mm.call("save_card_to_pack", pack_id, _current_card, pack_id, "Community"))
		if out_path != "":
			_status_label.text = "Exported to mod pack: " + out_path.get_file()
		else:
			_status_label.text = "Failed to export card JSON."
		refresh_all()
	else:
		# Fallback when running inside Godot Editor plugin (@tool mode without autoloads)
		var mod_script: GDScript = load("res://main_game/mods/mod_manager.gd") as GDScript
		var temp_mm := mod_script.new()
		var out_path := str(temp_mm.call("save_card_to_pack", pack_id, _current_card, pack_id, "Community"))
		temp_mm.free()
		_status_label.text = ("Saved mod JSON: " + out_path.get_file()) if out_path != "" else "Failed to export card JSON."

func _on_save_card() -> void:
	if _current_card == null:
		return
	if _current_card.id == &"":
		_current_card.id = Card.slugify(_current_card.name)
		_id_edit.text = String(_current_card.id)
	if _current_card.id == &"":
		_status_label.text = "Error: Card ID cannot be empty!"
		return
	DirAccess.make_dir_recursive_absolute(CARDS_DATA_DIR)
	var save_path := CARDS_DATA_DIR.path_join(String(_current_card.id) + ".tres")
	var to_save := _current_card.duplicate(true) as Card
	var err := ResourceSaver.save(to_save, save_path)
	if err == OK:
		_current_path = save_path
		_delete_btn.disabled = false
		_status_label.text = "Saved: " + save_path
		if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
			var ei := Engine.get_singleton("EditorInterface")
			var rfs = ei.call("get_resource_filesystem")
			if rfs != null:
				rfs.call("scan")
		refresh_all()
	else:
		_status_label.text = "Save failed (error %d)" % err

func _on_delete_card() -> void:
	if _current_path == "" or not FileAccess.file_exists(_current_path):
		return
	var err := DirAccess.remove_absolute(ProjectSettings.globalize_path(_current_path))
	if err == OK:
		_status_label.text = "Deleted: " + _current_path
		_current_path = ""
		if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
			var ei := Engine.get_singleton("EditorInterface")
			var rfs = ei.call("get_resource_filesystem")
			if rfs != null:
				rfs.call("scan")
		refresh_all()
		_on_new_card()
	else:
		_status_label.text = "Delete failed (error %d)" % err

func _sync_card_fields_to_ui() -> void:
	_updating_ui = true
	_id_edit.text = String(_current_card.get_effective_id())
	_name_edit.text = _current_card.name
	_cost_spin.value = _current_card.cost
	var r_idx := RARITIES.find(_current_card.rarity)
	_rarity_opt.selected = r_idx if r_idx >= 0 else 0
	_weight_spin.value = _current_card.weight
	if _exhaust_check != null:
		_exhaust_check.button_pressed = _current_card.exhaust
	_flavor_edit.text = _current_card.flavor
	_custom_desc_edit.text = _current_card.custom_description
	for s in SIN_ORDER:
		(_sin_checks[s] as CheckBox).button_pressed = s in _current_card.sins
	_delete_btn.disabled = (_current_path == "")
	_updating_ui = false
	_rebuild_effects_ui()
	_update_preview()

func _on_add_effect() -> void:
	if _current_card == null or _effect_defs.is_empty():
		return
	var idx := _add_effect_opt.selected
	if idx < 0 or idx >= _effect_defs.size():
		return
	var scr: GDScript = _effect_defs[idx]["script"]
	var eff := scr.new() as Effect
	if eff == null:
		return
	# Sensible default TargetType
	var ename: String = _effect_defs[idx]["name"]
	if ename == "MoveSteps":
		eff.target_type = TargetType.make_move(3)
		eff.ai_info = Effect.AIInfo.MOVE
	elif ename in ["DamageEffect", "PushEffect", "BurnEffect"]:
		eff.target_type = TargetType.make_enemy(1)
		eff.ai_info = Effect.AIInfo.ATTACK if ename == "DamageEffect" else Effect.AIInfo.DEBUFF
	else:
		eff.target_type = TargetType.make_self()
		eff.ai_info = Effect.AIInfo.DEFEND if ename == "ShieldEffect" else Effect.AIInfo.BUFF

	_current_card.effects.append(eff)
	_rebuild_effects_ui()
	_update_preview()

func _rebuild_effects_ui() -> void:
	for c in _effects_box.get_children():
		c.queue_free()
	if _current_card == null:
		return

	for i in range(_current_card.effects.size()):
		var eff := _current_card.effects[i]
		if eff == null:
			continue
		if eff.target_type == null:
			eff.target_type = TargetType.make_self()
		_effects_box.add_child(_build_effect_card(eff, i))

func _build_effect_card(eff: Effect, idx: int) -> PanelContainer:
	var panel := PanelContainer.new()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vbox.add_child(hdr)

	var eff_script := eff.get_script() as GDScript
	var title := Label.new()
	var gname := String(eff_script.get_global_name()) if eff_script != null else "Effect"
	title.text = "%d. %s" % [idx + 1, gname if gname != "" else "Effect"]
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 15)
	hdr.add_child(title)

	var up_btn := Button.new()
	up_btn.text = "↑"
	up_btn.disabled = (idx == 0)
	up_btn.pressed.connect(func():
		var tmp := _current_card.effects[idx - 1]
		_current_card.effects[idx - 1] = _current_card.effects[idx]
		_current_card.effects[idx] = tmp
		_rebuild_effects_ui()
		_update_preview()
	)
	hdr.add_child(up_btn)

	var dn_btn := Button.new()
	dn_btn.text = "↓"
	dn_btn.disabled = (idx >= _current_card.effects.size() - 1)
	dn_btn.pressed.connect(func():
		var tmp := _current_card.effects[idx + 1]
		_current_card.effects[idx + 1] = _current_card.effects[idx]
		_current_card.effects[idx] = tmp
		_rebuild_effects_ui()
		_update_preview()
	)
	hdr.add_child(dn_btn)

	var rm_btn := Button.new()
	rm_btn.text = "Remove"
	rm_btn.pressed.connect(func():
		_current_card.effects.remove_at(idx)
		_rebuild_effects_ui()
		_update_preview()
	)
	hdr.add_child(rm_btn)

	# Auto-discovered @export properties
	var prop_grid := GridContainer.new()
	prop_grid.columns = 2
	prop_grid.add_theme_constant_override("h_separation", 10)
	prop_grid.add_theme_constant_override("v_separation", 4)
	vbox.add_child(prop_grid)

	if eff_script != null:
		for prop in eff_script.get_script_property_list():
			var pname: String = prop["name"]
			var usage: int = prop["usage"]
			if (usage & PROPERTY_USAGE_EDITOR) == 0 or pname in IGNORED_PROPS:
				continue
			prop_grid.add_child(_make_label(pname))
			prop_grid.add_child(_build_property_control(eff, prop))

	# TargetType controls
	var tt := eff.target_type
	var tt_grid := GridContainer.new()
	tt_grid.columns = 4
	tt_grid.add_theme_constant_override("h_separation", 8)
	tt_grid.add_theme_constant_override("v_separation", 4)
	vbox.add_child(tt_grid)

	tt_grid.add_child(_make_label("Target"))
	var cat_opt := OptionButton.new()
	for cname in TARGET_CAT_NAMES:
		cat_opt.add_item(cname)
	cat_opt.selected = clampi(tt.type, 0, TARGET_CAT_NAMES.size() - 1)
	cat_opt.item_selected.connect(func(sel):
		tt.type = sel
		_update_preview()
	)
	tt_grid.add_child(cat_opt)

	tt_grid.add_child(_make_label("Range"))
	var rng_spin := SpinBox.new()
	rng_spin.min_value = 0
	rng_spin.max_value = 10
	rng_spin.value = tt.cell_range
	rng_spin.value_changed.connect(func(v):
		tt.cell_range = int(v)
		_update_preview()
	)
	tt_grid.add_child(rng_spin)

	tt_grid.add_child(_make_label("Area"))
	var area_opt := OptionButton.new()
	for aname in AREA_TYPE_NAMES:
		area_opt.add_item(aname)
	area_opt.selected = clampi(tt.area_type, 0, AREA_TYPE_NAMES.size() - 1)
	area_opt.item_selected.connect(func(sel):
		tt.area_type = sel
		_update_preview()
	)
	tt_grid.add_child(area_opt)

	tt_grid.add_child(_make_label("Area Size"))
	var size_spin := SpinBox.new()
	size_spin.min_value = 0
	size_spin.max_value = 6
	size_spin.value = tt.size
	size_spin.value_changed.connect(func(v):
		tt.size = int(v)
		_update_preview()
	)
	tt_grid.add_child(size_spin)

	tt_grid.add_child(_make_label("Movement"))
	var mv_cb := CheckBox.new()
	mv_cb.button_pressed = tt.movement
	mv_cb.toggled.connect(func(p):
		tt.movement = p
		_update_preview()
	)
	tt_grid.add_child(mv_cb)

	tt_grid.add_child(_make_label("AI Hint"))
	var ai_opt := OptionButton.new()
	for ain in AI_INFO_NAMES:
		ai_opt.add_item(ain)
	ai_opt.selected = clampi(eff.ai_info, 0, AI_INFO_NAMES.size() - 1)
	ai_opt.item_selected.connect(func(sel):
		eff.ai_info = sel
	)
	tt_grid.add_child(ai_opt)

	return panel

func _build_property_control(eff: Effect, prop: Dictionary) -> Control:
	var pname: String = prop["name"]
	var ptype: int = prop["type"]
	var hint: int = prop["hint"]
	var hint_str: String = prop["hint_string"]
	var current_val = eff.get(pname)

	# Special friendly dropdown for AddCardEffect.card_id
	if pname == "card_id" and (ptype == TYPE_STRING_NAME or ptype == TYPE_STRING):
		var opt := OptionButton.new()
		opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ids: Array[StringName] = []
		for entry in _browser_entries:
			var c: Card = entry["card"]
			ids.append(c.get_effective_id())
		var sel_idx := -1
		for i in range(ids.size()):
			var cid := String(ids[i])
			opt.add_item(cid)
			if cid == String(current_val):
				sel_idx = i
		if sel_idx >= 0:
			opt.selected = sel_idx
		elif String(current_val) != "":
			opt.add_item(String(current_val))
			opt.selected = opt.item_count - 1
		opt.item_selected.connect(func(i):
			var chosen := opt.get_item_text(i)
			eff.set(pname, StringName(chosen) if ptype == TYPE_STRING_NAME else chosen)
			_update_preview()
		)
		return opt

	# Enum OptionButton
	if ptype == TYPE_INT and hint == PROPERTY_HINT_ENUM and hint_str != "":
		var opt := OptionButton.new()
		var opts := hint_str.split(",")
		for o in opts:
			opt.add_item(o.split(":")[0])
		opt.selected = clampi(int(current_val), 0, opts.size() - 1)
		opt.item_selected.connect(func(i):
			eff.set(pname, i)
			_update_preview()
		)
		return opt

	match ptype:
		TYPE_INT:
			var sp := SpinBox.new()
			sp.min_value = -999
			sp.max_value = 999
			sp.step = 1
			sp.value = int(current_val)
			sp.value_changed.connect(func(v):
				eff.set(pname, int(v))
				_update_preview()
			)
			return sp
		TYPE_FLOAT:
			var sp := SpinBox.new()
			sp.min_value = -999.0
			sp.max_value = 999.0
			sp.step = 0.1
			sp.value = float(current_val)
			sp.value_changed.connect(func(v):
				eff.set(pname, float(v))
				_update_preview()
			)
			return sp
		TYPE_BOOL:
			var cb := CheckBox.new()
			cb.button_pressed = bool(current_val)
			cb.toggled.connect(func(p):
				eff.set(pname, p)
				_update_preview()
			)
			return cb
		_:
			var le := LineEdit.new()
			le.text = str(current_val)
			le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			le.text_changed.connect(func(t):
				eff.set(pname, StringName(t) if ptype == TYPE_STRING_NAME else t)
				_update_preview()
			)
			return le

func _update_preview() -> void:
	if _preview_host == null:
		return
	for c in _preview_host.get_children():
		c.queue_free()
	if _current_card == null:
		return
	var ui := CardUI.new()
	ui.setup(_current_card, true)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_host.add_child(ui)
