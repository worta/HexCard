extends Node

signal mods_reloaded(pack_count: int, card_count: int)

const SCHEMA_VERSION: int = 1
const EFFECTS_DIR: String = "res://main_game/cards/effects"
const IGNORED_PROPS: Array[String] = ["target_type", "ai_info", "script", "resource_local_to_scene", "resource_path", "resource_name"]

var loaded_packs: Array[Dictionary] = []
var loaded_cards: Array[Card] = []
var last_error: String = ""

func _ready() -> void:
	reload_mods()

static func get_mods_root() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://mods")
	return OS.get_executable_path().get_base_dir().path_join("mods")

func ensure_mods_root() -> String:
	var root := get_mods_root()
	if not DirAccess.dir_exists_absolute(root):
		DirAccess.make_dir_recursive_absolute(root)
	return root

func open_mods_folder() -> void:
	var root := ensure_mods_root()
	OS.shell_open(root)

func reload_mods() -> void:
	loaded_packs.clear()
	loaded_cards.clear()
	last_error = ""

	var root := get_mods_root()
	if not DirAccess.dir_exists_absolute(root):
		mods_reloaded.emit(0, 0)
		return

	var da := DirAccess.open(root)
	if da == null:
		mods_reloaded.emit(0, 0)
		return

	da.list_dir_begin()
	var entry := da.get_next()
	while entry != "":
		if da.current_is_dir() and not entry.begins_with("."):
			_load_pack(root.path_join(entry), entry)
		entry = da.get_next()
	da.list_dir_end()

	mods_reloaded.emit(loaded_packs.size(), loaded_cards.size())

func _load_pack(pack_dir: String, folder_name: String) -> void:
	var manifest_path := pack_dir.path_join("mod.json")
	var meta: Dictionary = {
		"schema_version": SCHEMA_VERSION,
		"id": folder_name,
		"name": folder_name,
		"author": "Unknown",
		"version": "1.0.0",
		"content": ["cards"],
	}
	if FileAccess.file_exists(manifest_path):
		var parsed: Variant = _read_json(manifest_path)
		if parsed is Dictionary:
			for k in parsed.keys():
				meta[k] = parsed[k]

	var pack_card_count := 0
	var cards_dir := pack_dir.path_join("cards")
	if DirAccess.dir_exists_absolute(cards_dir):
		var cda := DirAccess.open(cards_dir)
		if cda != null:
			cda.list_dir_begin()
			var f := cda.get_next()
			while f != "":
				if not cda.current_is_dir() and f.ends_with(".json"):
					var raw: Variant = _read_json(cards_dir.path_join(f))
					if raw is Dictionary:
						var card := card_from_dict(raw, pack_dir)
						if card != null:
							card.tags.append("Mod:" + str(meta["id"]))
							loaded_cards.append(card)
							pack_card_count += 1
				f = cda.get_next()
			cda.list_dir_end()

	# Reserved hook for future enemy JSON packs: mods/<pack_id>/enemies/*.json
	var enemy_count := 0
	var enemies_dir := pack_dir.path_join("enemies")
	if DirAccess.dir_exists_absolute(enemies_dir):
		var eda := DirAccess.open(enemies_dir)
		if eda != null:
			eda.list_dir_begin()
			var ef := eda.get_next()
			while ef != "":
				if not eda.current_is_dir() and ef.ends_with(".json"):
					enemy_count += 1
				ef = eda.get_next()
			eda.list_dir_end()

	loaded_packs.append({
		"id": str(meta["id"]),
		"name": str(meta["name"]),
		"author": str(meta["author"]),
		"version": str(meta["version"]),
		"path": pack_dir,
		"card_count": pack_card_count,
		"enemy_count": enemy_count,
	})

static func _read_json(abs_path: String) -> Variant:
	var fa := FileAccess.open(abs_path, FileAccess.READ)
	if fa == null:
		return null
	var text := fa.get_as_text()
	fa.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data

static func _write_json(abs_path: String, data: Variant) -> bool:
	var fa := FileAccess.open(abs_path, FileAccess.WRITE)
	if fa == null:
		return false
	fa.store_string(JSON.stringify(data, "\t"))
	fa.close()
	return true

static func _effect_to_dict(eff: Effect) -> Dictionary:
	var script_res: Script = eff.get_script() as Script
	var type_name := "Effect"
	if script_res != null:
		type_name = script_res.resource_path.get_file().get_basename()
	var params: Dictionary = {}
	for prop in eff.get_property_list():
		var pname: String = prop["name"]
		var usage: int = prop["usage"]
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0 or (usage & PROPERTY_USAGE_EDITOR) == 0:
			continue
		if pname in IGNORED_PROPS:
			continue
		var val: Variant = eff.get(pname)
		if val is StringName:
			params[pname] = String(val)
		elif val is int or val is float or val is bool or val is String:
			params[pname] = val
	var t_dict: Dictionary = {}
	if eff.target_type != null:
		t_dict = {
			"category": int(eff.target_type.category),
			"range": int(eff.target_type.range),
			"area_type": int(eff.target_type.area_type),
			"size": int(eff.target_type.size),
		}
	return {
		"type": type_name,
		"ai_info": int(eff.ai_info),
		"target_type": t_dict,
		"params": params,
	}

static func _effect_from_dict(data: Dictionary) -> Effect:
	var type_name := str(data.get("type", ""))
	if type_name == "" or type_name.contains("/") or type_name.contains(".."):
		return null
	var script_path := EFFECTS_DIR.path_join(type_name + ".gd")
	if not ResourceLoader.exists(script_path):
		return null
	var scr: Script = load(script_path) as Script
	if scr == null:
		return null
	var inst: Object = scr.new()
	if not (inst is Effect):
		return null
	var eff: Effect = inst as Effect
	eff.ai_info = int(data.get("ai_info", Effect.AIInfo.NEUTRAL)) as Effect.AIInfo
	var td: Variant = data.get("target_type", {})
	if td is Dictionary and not td.is_empty():
		var tt := TargetType.new()
		tt.category = int(td.get("category", TargetType.TargetCategory.SELF)) as TargetType.TargetCategory
		tt.range = int(td.get("range", 1))
		tt.area_type = int(td.get("area_type", TargetType.AreaType.SINGLE)) as TargetType.AreaType
		tt.size = int(td.get("size", 0))
		eff.target_type = tt
	else:
		eff.target_type = TargetType.make_self()
	var params: Variant = data.get("params", {})
	if params is Dictionary:
		for k in params.keys():
			if str(k) in IGNORED_PROPS:
				continue
			eff.set(str(k), params[k])
	return eff

static func export_card_to_dict(card: Card) -> Dictionary:
	var effs: Array = []
	for e in card.effects:
		if e != null:
			effs.append(_effect_to_dict(e))
	var alts: Array = []
	for ae in card.alt_effects:
		if ae != null:
			alts.append(_effect_to_dict(ae))
	var sins_arr: Array = []
	for s in card.sins:
		sins_arr.append(int(s))
	return {
		"schema_version": SCHEMA_VERSION,
		"id": String(card.get_effective_id()),
		"name": card.name,
		"cost": card.cost,
		"weight": card.weight,
		"rarity": card.rarity,
		"exhaust": card.exhaust,
		"sins": sins_arr,
		"tags": card.tags.duplicate(),
		"flavor": card.flavor,
		"custom_description": card.custom_description,
		"alt_label": card.alt_label,
		"art": "",
		"effects": effs,
		"alt_effects": alts,
	}

static func card_from_dict(data: Dictionary, pack_dir: String = "") -> Card:
	var c := Card.new()
	c.name = str(data.get("name", "Unnamed Card"))
	c.id = StringName(str(data.get("id", Card.slugify(c.name))))
	c.cost = int(data.get("cost", 1))
	c.weight = int(data.get("weight", 2))
	c.rarity = str(data.get("rarity", "Common"))
	c.exhaust = bool(data.get("exhaust", false))
	c.flavor = str(data.get("flavor", ""))
	c.custom_description = str(data.get("custom_description", ""))
	c.alt_label = str(data.get("alt_label", ""))

	var sins_typed: Array[int] = []
	var raw_sins: Variant = data.get("sins", [])
	if raw_sins is Array:
		for s in raw_sins:
			sins_typed.append(int(s))
	c.sins = sins_typed

	var effs_typed: Array[Effect] = []
	var raw_effs: Variant = data.get("effects", [])
	if raw_effs is Array:
		for ed in raw_effs:
			if ed is Dictionary:
				var e := _effect_from_dict(ed)
				if e != null:
					effs_typed.append(e)
	c.effects = effs_typed

	var alts_typed: Array[Effect] = []
	var raw_alts: Variant = data.get("alt_effects", [])
	if raw_alts is Array:
		for aed in raw_alts:
			if aed is Dictionary:
				var ae := _effect_from_dict(aed)
				if ae != null:
					alts_typed.append(ae)
	c.alt_effects = alts_typed

	# Safe relative art loading from mods/<pack_id>/art/<filename>
	var art_file := str(data.get("art", "")).get_file()
	if art_file != "" and pack_dir != "":
		var abs_art := pack_dir.path_join("art").path_join(art_file)
		if FileAccess.file_exists(abs_art):
			var img := Image.load_from_file(abs_art)
			if img != null and not img.is_empty():
				c.texture = ImageTexture.create_from_image(img)
	return c

func save_card_to_pack(pack_id: String, card: Card, pack_name: String = "", author: String = "") -> String:
	if card == null:
		return ""
	var clean_pack := String(Card.slugify(pack_id))
	if clean_pack == "":
		clean_pack = "custom_cards"
	var root := ensure_mods_root()
	var pack_dir := root.path_join(clean_pack)
	var cards_dir := pack_dir.path_join("cards")
	DirAccess.make_dir_recursive_absolute(cards_dir)

	var manifest_path := pack_dir.path_join("mod.json")
	if not FileAccess.file_exists(manifest_path):
		_write_json(manifest_path, {
			"schema_version": SCHEMA_VERSION,
			"id": clean_pack,
			"name": pack_name if pack_name != "" else clean_pack,
			"author": author if author != "" else "Player",
			"version": "1.0.0",
			"content": ["cards"],
		})

	var card_path := cards_dir.path_join(String(card.get_effective_id()) + ".json")
	if _write_json(card_path, export_card_to_dict(card)):
		reload_mods()
		return card_path
	return ""
