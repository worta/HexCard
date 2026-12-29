@tool
extends Resource

class_name Card

enum Sin {
	LUST,
	GLUTTONY,
	WRATH,
	ENVY,
	GREED,
	SLOTH,
	PRIDE
}

const SIN_NAMES: Dictionary = {
	Sin.LUST: "Lust",
	Sin.GLUTTONY: "Gluttony",
	Sin.WRATH: "Wrath",
	Sin.ENVY: "Envy",
	Sin.GREED: "Greed",
	Sin.SLOTH: "Sloth",
	Sin.PRIDE: "Pride",
}

const SIN_COLORS: Dictionary = {
	Sin.LUST: Color(0.88, 0.25, 0.60),
	Sin.GLUTTONY: Color(0.55, 0.78, 0.20),
	Sin.WRATH: Color(0.90, 0.22, 0.18),
	Sin.ENVY: Color(0.18, 0.72, 0.56),
	Sin.GREED: Color(0.94, 0.74, 0.18),
	Sin.SLOTH: Color(0.45, 0.55, 0.85),
	Sin.PRIDE: Color(0.70, 0.35, 0.92),
}

@export var id: StringName = &""
@export var name: String = ""
@export var flavor: String = ""
@export var effects: Array[Effect] = []
@export var alt_effects: Array[Effect] = []
@export var alt_label: String = ""
@export var cost: int = 1
@export var weight: int = 1
@export var exhaust: bool = false
@export var pride_purist: bool = false
@export var tainted: bool = false
@export var texture: Texture2D
@export var tags: Array = []
@export var custom_description: String = ""
@export var sins: Array[int] = []
@export var rarity: String = "Common" # Common, Rare, Forbidden

static func slugify(text: String) -> StringName:
	var s := text.strip_edges().to_lower()
	s = s.replace("'", "").replace('"', "")
	var out := ""
	var last_underscore := false
	for i in range(s.length()):
		var ch := s[i]
		var is_alnum := (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9")
		if is_alnum:
			out += ch
			last_underscore = false
		elif not last_underscore and out.length() > 0:
			out += "_"
			last_underscore = true
	if out.ends_with("_"):
		out = out.substr(0, out.length() - 1)
	return StringName(out)

func get_effective_id() -> StringName:
	if id != &"":
		return id
	return slugify(name)

func has_alt_choice() -> bool:
	if tainted:
		return false
	for e in alt_effects:
		if e != null:
			return true
	return false

func get_effects_for_mode(use_alt: bool) -> Array[Effect]:
	return alt_effects if (use_alt and has_alt_choice()) else effects

func get_alt_button_label() -> String:
	if alt_label != "":
		return alt_label
	if get_highlight_kind_for_mode(true) == &"move":
		return "Move (%d)" % get_max_range_for_mode(true)
	return "Alt Option"

func get_description_for_mode(use_alt: bool) -> String:
	var parts: Array[String] = []
	for e in get_effects_for_mode(use_alt):
		if e != null:
			var d := e.get_description()
			if d != "":
				parts.append(d)
	var enemy_rng := get_enemy_target_range(use_alt)
	if enemy_rng > 0:
		parts.append("Range %d." % enemy_rng)
	return " ".join(parts)

func get_description() -> String:
	if tainted:
		return "Shattered: Does nothing. Heavy. Exhaust."
	if custom_description != "":
		return custom_description
	var parts: Array[String] = []
	for e in effects:
		if e != null:
			var d := e.get_description()
			if d != "":
				parts.append(d)
	var primary := "\n".join(parts)
	var enemy_rng := get_enemy_target_range(false)
	if enemy_rng > 0:
		primary += ("\n" if primary != "" else "") + "Range %d." % enemy_rng
	if has_alt_choice():
		var alt_txt := get_alt_button_label()
		if alt_txt != "":
			primary += "\nOR: " + alt_txt + "."
	if pride_purist:
		primary += ("\n" if primary != "" else "") + "Vow of Pride."
	if exhaust:
		primary += ("\n" if primary != "" else "") + "Exhaust."
	return primary

func get_primary_color() -> Color:
	if sins.size() > 0:
		return SIN_COLORS.get(sins[0], Color(0.72, 0.58, 0.35))
	return Color(0.72, 0.58, 0.35)

func get_sin_label() -> String:
	if sins.is_empty():
		return "Neutral"
	var names: Array[String] = []
	for s in sins:
		names.append(SIN_NAMES.get(s, "?"))
	return " / ".join(names)

func get_primary_effect(use_alt: bool = false) -> Effect:
	for e in get_effects_for_mode(use_alt):
		if e != null and e.target_type != null:
			return e
	return null

func get_followup_effect(use_alt: bool = false) -> Effect:
	var primary := get_primary_effect(use_alt)
	if primary == null or not (primary is MoveSteps):
		return null
	var fallback: Effect = null
	for e in get_effects_for_mode(use_alt):
		if e == null or e is MoveSteps or e.target_type == null or e.is_self_effect():
			continue
		if fallback == null:
			fallback = e
		if e.target_type.type in [TargetType.TargetCategory.ENEMY, TargetType.TargetCategory.UNIT, TargetType.TargetCategory.ANY_HEX]:
			return e
	return fallback

func has_followup_after_move(use_alt: bool = false) -> bool:
	return get_followup_effect(use_alt) != null

func get_followup_target_type(use_alt: bool = false) -> TargetType:
	var eff := get_followup_effect(use_alt)
	return eff.target_type if eff != null else null

func get_followup_highlight_kind(use_alt: bool = false) -> StringName:
	var tt := get_followup_target_type(use_alt)
	return tt.get_highlight_kind() if tt != null else &"self"

func get_followup_valid_cells(caster: Unit, board: HexField, use_alt: bool = false) -> Array[Vector2i]:
	var eff := get_followup_effect(use_alt)
	if eff == null or eff.target_type == null:
		return []
	var rng := eff.get_range()
	if caster != null and not eff.target_type.movement and eff.target_type.type in [TargetType.TargetCategory.ENEMY, TargetType.TargetCategory.ALLY, TargetType.TargetCategory.UNIT, TargetType.TargetCategory.ANY_HEX]:
		rng += caster.bonus_range
	return eff.target_type.get_valid_cells(caster, board, rng)

func get_primary_target_type(use_alt: bool = false) -> TargetType:
	var eff := get_primary_effect(use_alt)
	return eff.target_type if eff != null else null

func get_max_range_for_mode(use_alt: bool) -> int:
	var eff := get_primary_effect(use_alt)
	return eff.get_range() if eff != null else 0

func get_max_range() -> int:
	return get_max_range_for_mode(false)

func get_enemy_target_range(use_alt: bool = false) -> int:
	var best := 0
	for e in get_effects_for_mode(use_alt):
		if e != null and e.target_type != null and e.target_type.type == TargetType.TargetCategory.ENEMY:
			best = maxi(best, e.get_range())
	return best

func get_valid_cells_for_mode(caster: Unit, board: HexField, use_alt: bool) -> Array[Vector2i]:
	if tainted and caster != null:
		var self_only_tainted: Array[Vector2i] = [caster.board_pos]
		return self_only_tainted
	var eff := get_primary_effect(use_alt)
	if eff == null or eff.target_type == null:
		if exhaust and caster != null:
			var self_only: Array[Vector2i] = [caster.board_pos]
			return self_only
		return []
	var rng := eff.get_range()
	if caster != null and not eff.target_type.movement and eff.target_type.type in [TargetType.TargetCategory.ENEMY, TargetType.TargetCategory.ALLY, TargetType.TargetCategory.UNIT, TargetType.TargetCategory.ANY_HEX]:
		rng += caster.bonus_range
	return eff.target_type.get_valid_cells(caster, board, rng)

func get_valid_cells(caster: Unit, board: HexField) -> Array[Vector2i]:
	return get_valid_cells_for_mode(caster, board, false)

func get_highlight_kind_for_mode(use_alt: bool) -> StringName:
	if tainted:
		return &"self"
	var tt := get_primary_target_type(use_alt)
	return tt.get_highlight_kind() if tt != null else &"self"

func get_highlight_kind() -> StringName:
	return get_highlight_kind_for_mode(false)

func is_movement_card() -> bool:
	return get_highlight_kind() == &"move"

func targets_self() -> bool:
	var tt := get_primary_target_type()
	return tt != null and tt.type == TargetType.TargetCategory.SELF

func targets_enemy() -> bool:
	var tt := get_primary_target_type()
	return tt != null and tt.type == TargetType.TargetCategory.ENEMY
