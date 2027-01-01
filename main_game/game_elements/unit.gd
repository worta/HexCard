extends Node2D

class_name Unit

signal died(unit: Unit)

enum EnemyTier { CHAFF, STANDARD, ELITE, BOSS }
enum AITargeting { NEAREST, HUNTER, RIVAL, STALKER, BREAKER, ZEALOT }
enum AIPathing { NORMAL, MAD, CAREFUL }

@export var unit_name: String = "Demon"
@export var flavor_text: String = ""
@export var max_hp: int = 20
@export var hp: int = 20
@export var shield: int = 0
var _ally_shield_preserve: int = 0
@export var burn: int = 0
@export var strength: int = 0
@export var elusive: int = 0
@export var thorns: int = 0
@export var temp_hp: int = 0
@export var taunt: int = 0
@export var vulnerable: int = 0
@export var cleanse_every: int = 0
@export var add_burden_every: int = 0
@export var add_obsession_every: int = 0
@export var ignite_hex_every: int = 0
@export var buff_on_exhaust: bool = false
@export var scale_str_every: int = 0
@export var scale_str_amount: int = 2
@export var scale_if_shield_kept: int = 0
@export var scale_if_not_damaged: bool = false
@export var scale_str_on_hit_taken: int = 0
@export var enrage_on_obsession: bool = false
var took_hp_damage_since_turn: bool = true
var stolen_souls: int = 0
var _boss_turn_counter: int = 0
var hexes_moved_this_turn: int = 0
@export var attack_damage: int = 6
@export var attack_range: int = 1
@export var bonus_range: int = 0
@export var move_steps: int = 2
@export var base_turn_weight: int = 4
@export var enemy_tier: int = EnemyTier.STANDARD
@export var ai_targeting: int = AITargeting.NEAREST
@export var ai_pathing: int = AIPathing.NORMAL
@export var hand_size: int = 2
@export var fixed_deck_order: bool = false
@export var deck_archetype: String = "balanced"
@export var is_player: bool = false
@export var sin_color: Color = Color(0.9, 0.25, 0.25)
@export var board: HexField
@export var board_pos: Vector2i = Vector2i.ZERO

const ENEMY_HAND_SIZE: int = 2

const UNIT_SHADER_PATH := "res://main_game/shaders/unit_token.gdshader"
static var _sprite_bounds_cache: Dictionary = {} # slug -> Vector2i(min_y, max_y)

var turn_order_value: int = 0
var last_turn_seq: int = 0
var footprint_offsets: Array[Vector2i] = [Vector2i.ZERO]
var _anim_time: float = 0.0
var _anim_phase: float = 0.0
var _hit_squash: float = 0.0
var _base_scale: Vector2 = Vector2.ONE
var _shader_mat: ShaderMaterial = null
var _sprite_node: AnimatedSprite2D = null
var _sprite_base_scale: float = 2.0
var _sprite_foot_offset_y: float = -10.0
var _is_flying_unit: bool = false
var _motion_style: String = "standard" # "float", "heavy", "skitter", "standard"
var _recoil_tilt: float = 0.0
var _is_dissolving: bool = false
var _burn_particles: CPUParticles2D = null
var _aura_light: PointLight2D = null
static var _radial_light_tex: GradientTexture2D = null
const BOSS_FOOTPRINT_2X2: Array[Vector2i] = [
	Vector2i(0, 0),
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(-1, 1),
]
var summoned_by: Unit = null
var enemy_draw_pile: Array[Card] = []
var enemy_hand: Array[Card] = []
var enemy_discard_pile: Array[Card] = []
var _fixed_deck: Array[Card] = []
var _fixed_cursor: int = 0
var active_card_index: int = -1
var portrait_texture: Texture2D = null
var _tween: Tween
var _flash_timer: float = 0.0
var is_highlighted: bool = false
var is_active_turn: bool = false

func _ready():
	hp = min(hp, max_hp)
	_base_scale = scale
	_anim_phase = randf() * TAU
	_setup_unit_shader()
	_detect_motion_style()
	_ensure_burn_particles()
	if board != null:
		board.register_unit(self, board_pos)
		position = get_visual_position(board, board_pos)
	queue_redraw()

static func get_shared_radial_light_texture() -> GradientTexture2D:
	if _radial_light_tex == null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
		grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
		_radial_light_tex = GradientTexture2D.new()
		_radial_light_tex.gradient = grad
		_radial_light_tex.width = 128
		_radial_light_tex.height = 128
		_radial_light_tex.fill = GradientTexture2D.FILL_RADIAL
		_radial_light_tex.fill_from = Vector2(0.5, 0.5)
		_radial_light_tex.fill_to = Vector2(0.5, 0.0)
	return _radial_light_tex

func _detect_motion_style() -> void:
	var n := unit_name.to_lower()
	if _is_flying_unit or "wraith" in n or "wisp" in n or "siren" in n or "morphea" in n or "lucifer" in n or "lilith" in n or "baelzebub" in n or "censer" in n or "phantom" in n:
		_motion_style = "float"
	elif is_large_boss() or "golem" in n or "brute" in n or "glutus" in n or "torporus" in n or "cindermaw" in n or "bastion" in n or "gargoyle" in n:
		_motion_style = "heavy"
	elif "spider" in n or "centipede" in n or "imp" in n or "mimic" in n or "leech" in n or "hound" in n:
		_motion_style = "skitter"
	else:
		_motion_style = "standard"

func _ensure_burn_particles() -> void:
	if _burn_particles != null or DisplayServer.get_name() == "headless":
		return
	_burn_particles = CPUParticles2D.new()
	_burn_particles.emitting = false
	_burn_particles.amount = 14
	_burn_particles.lifetime = 0.65
	_burn_particles.preprocess = 0.1
	_burn_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_burn_particles.emission_rect_extents = Vector2(22.0, 12.0)
	_burn_particles.position = Vector2(0, -18.0)
	_burn_particles.direction = Vector2(0, -1)
	_burn_particles.spread = 28.0
	_burn_particles.gravity = Vector2(0, -35.0)
	_burn_particles.initial_velocity_min = 24.0
	_burn_particles.initial_velocity_max = 58.0
	_burn_particles.scale_amount_min = 2.5
	_burn_particles.scale_amount_max = 5.5
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.8, 1.0])
	grad.colors = PackedColorArray([Color(1.0, 0.95, 0.45, 0.95), Color(1.0, 0.48, 0.12, 0.9), Color(0.85, 0.16, 0.05, 0.45), Color(0.2, 0.08, 0.06, 0.0)])
	_burn_particles.color_ramp = grad
	_burn_particles.z_index = 6
	add_child(_burn_particles)

func _ensure_boss_aura_light() -> void:
	if _aura_light != null or DisplayServer.get_name() == "headless":
		return
	if enemy_tier != EnemyTier.BOSS:
		return
	_aura_light = PointLight2D.new()
	_aura_light.texture = get_shared_radial_light_texture()
	_aura_light.color = sin_color.lightened(0.28)
	_aura_light.energy = 0.65 if is_large_boss() else 0.48
	_aura_light.texture_scale = 2.4 if is_large_boss() else 1.7
	_aura_light.position = Vector2(0, -16)
	add_child(_aura_light)

func _setup_unit_shader() -> void:
	if _shader_mat != null:
		return
	if ResourceLoader.exists(UNIT_SHADER_PATH):
		var sh := load(UNIT_SHADER_PATH) as Shader
		if sh != null:
			_shader_mat = ShaderMaterial.new()
			_shader_mat.shader = sh
			_shader_mat.set_shader_parameter("rim_color", sin_color.lightened(0.18) if is_player else sin_color.lightened(0.15))
			_shader_mat.set_shader_parameter("rim_strength", 0.72 if is_player else (0.90 if enemy_tier == EnemyTier.BOSS else 0.78))
			_shader_mat.set_shader_parameter("flash_amount", 0.0)
			material = _shader_mat
			if _sprite_node != null:
				_sprite_node.material = _shader_mat

const SPRITE_FRAME_WIDTH_OVERRIDES: Dictionary = {
	"hero_turncoat": 184,
}

func _try_load_sprite_sheet(slug: String) -> bool:
	var strip_path := "res://assets/sprites/%s.png" % slug
	if not ResourceLoader.exists(strip_path):
		return false
	var tex := load(strip_path) as Texture2D
	if tex == null:
		return false
	var h := tex.get_height()
	var w := tex.get_width()
	if h <= 0 or w <= 0:
		return false
	var fw_override: int = int(SPRITE_FRAME_WIDTH_OVERRIDES.get(slug, 0))
	var sf := SpriteFrames.new()
	_add_strip_animation(sf, "idle", tex, 7.0, true, fw_override)

	for anim_key in ["attack", "signature", "hit", "death", "walk"]:
		var extra_path := "res://assets/sprites/%s_%s.png" % [slug, anim_key]
		if ResourceLoader.exists(extra_path):
			var etex := load(extra_path) as Texture2D
			if etex != null:
				_add_strip_animation(sf, anim_key, etex, 10.0, anim_key == "walk", fw_override)

	if _sprite_node == null:
		_sprite_node = AnimatedSprite2D.new()
		_sprite_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite_node.animation_finished.connect(func():
			if is_instance_valid(_sprite_node) and hp > 0 and _sprite_node.animation != "idle":
				_sprite_node.play("idle")
		)
		add_child(_sprite_node)
	_sprite_node.sprite_frames = sf
	_sprite_node.material = _shader_mat
	_sprite_node.z_index = 2
	# Measure the ACTUAL visible character bounds inside the first frame (cached via native C++ get_used_rect)
	var fw := fw_override if fw_override > 0 else int(float(w) / float(maxi(1, int(round(float(w) / float(h))))))
	var char_min_y := h
	var char_max_y := 0
	if _sprite_bounds_cache.has(slug):
		var cached_b: Vector2i = _sprite_bounds_cache[slug]
		char_min_y = cached_b.x
		char_max_y = cached_b.y
	else:
		var img := tex.get_image()
		if img != null:
			var frame_img := img.get_region(Rect2i(0, 0, mini(fw, img.get_width()), h))
			var used := frame_img.get_used_rect()
			if used.size.y > 0:
				char_min_y = used.position.y
				char_max_y = used.position.y + used.size.y - 1
		_sprite_bounds_cache[slug] = Vector2i(char_min_y, char_max_y)
	var char_h := maxi(16, (char_max_y - char_min_y + 1) if char_max_y >= char_min_y else int(h * 0.35))
	var char_center_y := float(char_min_y + char_max_y) * 0.5 if char_max_y >= char_min_y else float(h) * 0.5
	var desired_h := 128.0 if is_large_boss() else (88.0 if is_player else (94.0 if enemy_tier == EnemyTier.ELITE else 80.0))
	_sprite_base_scale = desired_h / float(char_h)
	# Shift sprite so the character's feet rest cleanly right above the hex ground shadow (y ~ 16)
	var half_frame := float(h) * 0.5
	var feet_from_center := (float(char_max_y) - half_frame) if char_max_y >= char_min_y else (half_frame * 0.35)
	var lower_u := unit_name.to_lower()
	_is_flying_unit = ("wisp" in lower_u or "eye" in lower_u or "siren" in lower_u or "phantom" in lower_u or "succubus" in lower_u)
	var float_lift := -12.0 if _is_flying_unit else 0.0
	_sprite_foot_offset_y = 16.0 - feet_from_center * _sprite_base_scale + float_lift
	_sprite_node.scale = Vector2(_sprite_base_scale, _sprite_base_scale)
	_sprite_node.position = Vector2(0, _sprite_foot_offset_y)
	_sprite_node.flip_h = not is_player
	_sprite_node.play("idle")
	return true

func _add_strip_animation(sf: SpriteFrames, anim_name: String, tex: Texture2D, fps: float, loop: bool, fw_override: int = 0) -> void:
	var h := tex.get_height()
	var w := tex.get_width()
	if h <= 0 or w <= 0:
		return
	var frame_count := maxi(1, int(round(float(w) / float(fw_override if fw_override > 0 else h))))
	var fw := fw_override if fw_override > 0 else int(float(w) / float(frame_count))
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	for i in range(frame_count):
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(i * fw, 0, fw, h)
		sf.add_frame(anim_name, at)

func has_anim(anim_name: String) -> bool:
	return _sprite_node != null and _sprite_node.sprite_frames != null and _sprite_node.sprite_frames.has_animation(anim_name)

func play_anim(anim_name: String) -> void:
	if _sprite_node != null and _sprite_node.sprite_frames != null and _sprite_node.sprite_frames.has_animation(anim_name):
		_sprite_node.play(anim_name)

func face_world_pos(target_world_pos: Vector2) -> void:
	if _sprite_node != null and absf(target_world_pos.x - position.x) > 1.0:
		_sprite_node.flip_h = target_world_pos.x < position.x

func get_footprint_cells(anchor: Vector2i = board_pos) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for off in footprint_offsets:
		cells.append(anchor + off)
	if cells.is_empty():
		cells.append(anchor)
	return cells

func get_visual_position(hex_board: HexField, anchor: Vector2i = board_pos) -> Vector2:
	if hex_board == null:
		return position
	var cells := get_footprint_cells(anchor)
	var sum := Vector2.ZERO
	for c in cells:
		sum += hex_board.map_to_global_center(c)
	return sum / float(maxi(1, cells.size()))

func is_large_boss() -> bool:
	return enemy_tier == EnemyTier.BOSS and footprint_offsets.size() >= 4

func get_tier_label() -> String:
	match enemy_tier:
		EnemyTier.CHAFF: return "CHAFF"
		EnemyTier.ELITE: return "ELITE"
		EnemyTier.BOSS: return "BOSS"
		_: return ""

func get_ai_tag() -> Dictionary:
	match ai_targeting:
		AITargeting.HUNTER:
			return {
				"label": "HUNTER",
				"color": Color(0.95, 0.34, 0.28),
				"tooltip": "Hunter: Always targets the lowest-HP player (respects Taunt).",
			}
		AITargeting.RIVAL:
			return {
				"label": "RIVAL",
				"color": Color(0.96, 0.68, 0.24),
				"tooltip": "Rival: Always targets the highest-HP player to break the front line (respects Taunt).",
			}
		AITargeting.STALKER:
			return {
				"label": "STALKER",
				"color": Color(0.76, 0.44, 0.96),
				"tooltip": "Stalker: Targets the farthest player from itself to harass the backline (respects Taunt).",
			}
		AITargeting.BREAKER:
			return {
				"label": "BREAKER",
				"color": Color(0.36, 0.84, 0.96),
				"tooltip": "Breaker: Prioritizes the player with the most Shield (falls back to nearest; respects Taunt).",
			}
		AITargeting.ZEALOT:
			return {
				"label": "ZEALOT",
				"color": Color(1.0, 0.54, 0.18),
				"tooltip": "Zealot: Prioritizes the player with the most Burn or Vulnerable (falls back to nearest; respects Taunt).",
			}
		_:
			return {}

func get_pathing_tag() -> Dictionary:
	match ai_pathing:
		AIPathing.MAD:
			return {
				"label": "MAD",
				"color": Color(0.95, 0.24, 0.24),
				"tooltip": "Mad: Charges along the shortest path, ignoring all hazards—even instant-death tiles.",
			}
		AIPathing.CAREFUL:
			return {
				"label": "CAREFUL",
				"color": Color(0.38, 0.86, 0.68),
				"tooltip": "Careful: Avoids all damaging, cursed, and instant-death tiles at all costs.",
			}
		_:
			return {
				"label": "NORMAL",
				"color": Color(0.76, 0.72, 0.62),
				"tooltip": "Normal: Always avoids instant-death tiles; only crosses damaging tiles if no safe path exists to attack.",
			}

func setup_from_config(cfg: Dictionary, hex_board: HexField) -> void:
	unit_name = cfg.get("name", "Demon")
	flavor_text = str(cfg.get("lore", ""))
	if flavor_text == "":
		flavor_text = EnemyEncounters.get_flavor_for_name(unit_name)
	max_hp = cfg.get("hp", 20)
	hp = max_hp
	attack_damage = cfg.get("atk", 6)
	attack_range = cfg.get("range", 1)
	base_turn_weight = cfg.get("base_weight", 4)
	enemy_tier = cfg.get("tier", EnemyTier.STANDARD)
	ai_targeting = int(cfg.get("ai_targeting", AITargeting.NEAREST))
	ai_pathing = int(cfg.get("ai_pathing", AIPathing.NORMAL))
	if enemy_tier == EnemyTier.BOSS and bool(cfg.get("large_boss", false)):
		footprint_offsets = BOSS_FOOTPRINT_2X2.duplicate()
	else:
		footprint_offsets = [Vector2i.ZERO]
	cleanse_every = int(cfg.get("cleanse_every", 0))
	add_burden_every = int(cfg.get("add_burden_every", 0))
	add_obsession_every = int(cfg.get("add_obsession_every", 0))
	ignite_hex_every = int(cfg.get("ignite_hex_every", 0))
	buff_on_exhaust = bool(cfg.get("buff_on_exhaust", false))
	scale_str_every = int(cfg.get("scale_str_every", 0))
	scale_str_amount = int(cfg.get("scale_str_amount", 2))
	scale_if_shield_kept = int(cfg.get("scale_if_shield_kept", 0))
	scale_if_not_damaged = bool(cfg.get("scale_if_not_damaged", false))
	scale_str_on_hit_taken = int(cfg.get("scale_str_on_hit_taken", 0))
	enrage_on_obsession = bool(cfg.get("enrage_on_obsession", false))
	took_hp_damage_since_turn = true
	stolen_souls = 0
	_boss_turn_counter = 0
	hand_size = cfg.get("hand_size", 1 if enemy_tier == EnemyTier.CHAFF else (3 if enemy_tier == EnemyTier.BOSS else ENEMY_HAND_SIZE))
	if enemy_tier == EnemyTier.BOSS and hand_size < 3:
		hand_size = 3
	fixed_deck_order = cfg.get("fixed_order", false)
	deck_archetype = cfg.get("deck", "balanced")
	sin_color = cfg.get("color", Color(0.85, 0.25, 0.25))
	board = hex_board
	board_pos = cfg.get("pos", Vector2i(2, 0))
	is_player = false
	_load_default_portrait()
	var deck_cards: Array = cfg.get("deck_cards", [])
	if deck_cards.size() > 0:
		var typed_cards: Array[Card] = []
		for dc in deck_cards:
			if dc is Card:
				typed_cards.append(dc)
		init_enemy_deck(typed_cards)
	else:
		init_enemy_deck(CardLibrary.create_enemy_deck(deck_archetype))
	if board != null:
		board.register_unit(self, board_pos)
		position = get_visual_position(board, board_pos)
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("rim_color", sin_color.lightened(0.15))
		_shader_mat.set_shader_parameter("rim_strength", 0.90 if enemy_tier == EnemyTier.BOSS else 0.78)
		_shader_mat.set_shader_parameter("dissolve_edge_color", sin_color.lightened(0.35))
	_detect_motion_style()
	_ensure_boss_aura_light()
	queue_redraw()

func _load_default_portrait() -> void:
	var slug := "hero_penitent"
	var lower_name := unit_name.to_lower()
	if is_player:
		var cls_lower := str(get("character_class")).to_lower() if ("character_class" in self) else lower_name
		if "velvet" in cls_lower:
			slug = "hero_velvet_dancer"
		elif "hollow" in cls_lower:
			slug = "hero_hollow_maw"
		elif "broker" in cls_lower:
			slug = "hero_gilded_broker"
		elif "sleeper" in cls_lower:
			slug = "hero_iron_sleeper"
		elif "apostate" in cls_lower:
			slug = "hero_apostate"
		elif "cinder" in cls_lower or "heretic" in cls_lower:
			slug = "hero_heretic"
		elif "mirror" in cls_lower or "turncoat" in cls_lower:
			slug = "hero_turncoat"
		else:
			slug = "hero_penitent"
	elif enemy_tier == EnemyTier.BOSS:
		if "lilith" in lower_name:
			slug = "boss_lilith"
		elif "asmodeus" in lower_name:
			slug = "boss_asmodeus"
		elif "glutus" in lower_name:
			slug = "boss_glutus"
		elif "baelzebub" in lower_name:
			slug = "boss_baelzebub"
		elif "incendio" in lower_name:
			slug = "boss_incendio"
		elif "cindermaw" in lower_name:
			slug = "boss_cindermaw"
		elif "malifis" in lower_name:
			slug = "boss_malifis"
		elif "siren of spite" in lower_name:
			slug = "boss_siren_spite"
		elif "midas" in lower_name:
			slug = "boss_midas"
		elif "mammon" in lower_name:
			slug = "boss_mammon"
		elif "torporus" in lower_name:
			slug = "boss_torporus"
		elif "morphea" in lower_name:
			slug = "boss_morphea"
		elif "lucifer" in lower_name:
			slug = "boss_lucifer"
		else:
			slug = "boss_hubris"
	elif "succubus" in lower_name:
		slug = "enemy_succubus"
	elif "siren" in lower_name or "phantom" in lower_name:
		slug = "enemy_siren"
	elif "golem" in lower_name or "bastion" in lower_name or "warden" in lower_name:
		slug = "enemy_golem"
	elif "duelist" in lower_name or "fencer" in lower_name or "noble" in lower_name:
		slug = "enemy_duelist"
	elif "cultist" in lower_name or "priest" in lower_name or "acolyte" in lower_name:
		slug = "enemy_cultist"
	elif "hound" in lower_name or "beast" in lower_name:
		slug = "enemy_hellhound"
	elif "reaper" in lower_name or "wraith" in lower_name or "shade" in lower_name:
		slug = "enemy_reaper"
	elif "inquisitor" in lower_name or "paladin" in lower_name or "templar" in lower_name:
		slug = "enemy_inquisitor"
	elif "leech" in lower_name or "maw" in lower_name or "worm" in lower_name:
		slug = "enemy_leech"
	elif "mimic" in lower_name or "chest" in lower_name or "collector" in lower_name:
		slug = "enemy_mimic"
	elif "centipede" in lower_name:
		slug = "enemy_centipede"
	elif "gargoyle" in lower_name:
		slug = "enemy_gargoyle"
	elif "plague" in lower_name or "alchemist" in lower_name or "doctor" in lower_name:
		slug = "enemy_plague_doctor"
	elif "executioner" in lower_name or "headless" in lower_name or "prisoner" in lower_name:
		slug = "enemy_executioner"
	elif "censer" in lower_name or "lantern" in lower_name:
		slug = "enemy_censer"
	elif "spider" in lower_name:
		slug = "enemy_spider"
	elif "wisp" in lower_name or "eye" in lower_name:
		slug = "enemy_wisp"
	elif "glutton" in lower_name or "blob" in lower_name or "husk" in lower_name:
		slug = "enemy_glutton"
	elif enemy_tier == EnemyTier.CHAFF or "imp" in lower_name or "goblin" in lower_name:
		slug = "enemy_imp"
	else:
		slug = "enemy_brute"

	# 1. Check optional animated horizontal sprite sheet under assets/sprites/<slug>.png
	if _try_load_sprite_sheet(slug):
		if _sprite_node != null:
			_sprite_node.modulate = Color.WHITE
		return
	# Fallback to existing boss portrait art until boss_<name>.png strips are generated
	if slug.begins_with("boss_"):
		for fb_path in ["res://assets/unit_art/enemy_hubris.jpg", "res://assets/unit_art/enemy_hubris.png"]:
			if ResourceLoader.exists(fb_path):
				var fb_res := load(fb_path)
				if fb_res is Texture2D:
					portrait_texture = fb_res as Texture2D
					return
	# If Apostate doesn't have its own strip yet, reuse hero_penitent with a distinct violet tint
	if slug == "hero_apostate" and _try_load_sprite_sheet("hero_penitent"):
		if _sprite_node != null:
			_sprite_node.modulate = Color(0.84, 0.66, 1.0)
		return

	# 2. Check static portrait art under assets/unit_art/<slug>.jpg or .png (fallback to archetype)
	var candidates: Array[String] = [
		"res://assets/unit_art/%s.jpg" % slug,
		"res://assets/unit_art/%s.png" % slug,
		"res://assets/unit_art/enemy_brute.jpg" if not is_player else "res://assets/unit_art/hero_penitent.jpg",
	]
	for path in candidates:
		if ResourceLoader.exists(path):
			var res := load(path)
			if res is Texture2D:
				portrait_texture = res as Texture2D
				return

func init_enemy_deck(cards: Array[Card]) -> void:
	enemy_draw_pile.clear()
	enemy_hand.clear()
	enemy_discard_pile.clear()
	_fixed_deck.clear()
	_fixed_cursor = 0
	for c in cards:
		if c != null:
			if fixed_deck_order:
				_fixed_deck.append(c)
			else:
				enemy_draw_pile.append(c)
	if not fixed_deck_order:
		enemy_draw_pile.shuffle()
	redraw_enemy_hand(hand_size)

func redraw_enemy_hand(count: int = -1) -> void:
	var draw_count := hand_size if count < 0 else count
	active_card_index = -1
	if fixed_deck_order and _fixed_deck.size() > 0:
		enemy_hand.clear()
		for _i in range(draw_count):
			enemy_hand.append(_fixed_deck[_fixed_cursor % _fixed_deck.size()].duplicate(true) as Card)
			_fixed_cursor += 1
		queue_redraw()
		return

	for c in enemy_hand:
		if c != null and not c.exhaust:
			enemy_discard_pile.append(c)
	enemy_hand.clear()
	for _i in range(draw_count):
		if enemy_draw_pile.is_empty():
			if enemy_discard_pile.is_empty():
				break
			enemy_draw_pile = enemy_discard_pile.duplicate()
			enemy_discard_pile.clear()
			enemy_draw_pile.shuffle()
		if enemy_draw_pile.size() > 0:
			enemy_hand.append(enemy_draw_pile.pop_back())
	queue_redraw()

func count_shackles() -> int:
	var n := 0
	for pile in [enemy_hand, enemy_draw_pile, enemy_discard_pile]:
		for c in pile:
			if c != null and (c.get_effective_id() == &"e_shackle_break" or "shackle" in c.tags):
				n += 1
	return n

func has_shackles() -> bool:
	return count_shackles() > 0

func get_enemy_hand_weight() -> int:
	var total := 0
	for c in enemy_hand:
		if c != null:
			total += c.weight
	return total

func move_to_cell(target_cell: Vector2i) -> void:
	board_pos = target_cell
	if board != null:
		board.register_unit(self, target_cell)
		if is_active_turn:
			board.set_active_turn_cells(get_footprint_cells())
		var start_pos := position
		var dest := get_visual_position(board, target_cell)
		if _sprite_node != null and absf(dest.x - start_pos.x) > 1.0:
			_sprite_node.flip_h = dest.x < start_pos.x
		play_anim("walk")
		var move_dist := start_pos.distance_to(dest)
		if move_dist > 50.0 and (_motion_style == "float" or move_dist > 82.0):
			_spawn_afterimage(start_pos, 0.34)
			_spawn_afterimage(start_pos.lerp(dest, 0.45), 0.24)
		if _tween and _tween.is_valid():
			_tween.kill()
		var dur := 0.28 if _motion_style == "heavy" else (0.18 if _motion_style == "skitter" else 0.24)
		var arc_h := 16.0 if _motion_style == "heavy" else (10.0 if _motion_style == "skitter" else (4.0 if _motion_style == "float" else 8.0))
		_tween = create_tween()
		_tween.tween_method(func(t: float):
			var p := start_pos.lerp(dest, t)
			p.y -= sin(t * PI) * arc_h
			position = p
		, 0.0, 1.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_callback(func():
			position = dest
			if _motion_style == "heavy":
				_spawn_dust_puff(dest + Vector2(0, 14))
			if is_instance_valid(_sprite_node) and hp > 0 and _sprite_node.animation == "walk":
				_sprite_node.play("idle")
		)

func _spawn_afterimage(world_pos: Vector2, alpha: float = 0.38) -> void:
	if _sprite_node == null or get_parent() == null or DisplayServer.get_name() == "headless":
		return
	var sf := _sprite_node.sprite_frames
	if sf == null or not sf.has_animation(_sprite_node.animation):
		return
	var tex := sf.get_frame_texture(_sprite_node.animation, _sprite_node.frame)
	if tex == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = tex
	ghost.flip_h = _sprite_node.flip_h
	ghost.scale = _sprite_node.scale * scale
	ghost.position = world_pos + _sprite_node.position * scale
	ghost.modulate = Color(sin_color.r, sin_color.g, sin_color.b, alpha)
	ghost.z_index = z_index - 1
	get_parent().add_child(ghost)
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(ghost.queue_free)

func _spawn_dust_puff(world_pos: Vector2) -> void:
	if get_parent() == null or DisplayServer.get_name() == "headless":
		return
	var puff := CPUParticles2D.new()
	puff.position = world_pos
	puff.one_shot = true
	puff.explosiveness = 0.9
	puff.amount = 10
	puff.lifetime = 0.38
	puff.spread = 180.0
	puff.gravity = Vector2(0, -18.0)
	puff.initial_velocity_min = 18.0
	puff.initial_velocity_max = 52.0
	puff.scale_amount_min = 3.0
	puff.scale_amount_max = 6.5
	puff.color = Color(0.75, 0.68, 0.62, 0.55)
	puff.emitting = true
	get_parent().add_child(puff)
	var tw := puff.create_tween()
	tw.tween_interval(0.55)
	tw.tween_callback(puff.queue_free)

func play_death_dissolve() -> void:
	if _is_dissolving:
		return
	_is_dissolving = true
	if _burn_particles != null:
		_burn_particles.emitting = false
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		queue_free()
		return
	if get_parent() != null:
		var ash := CPUParticles2D.new()
		ash.position = position + Vector2(0, -16)
		ash.one_shot = true
		ash.explosiveness = 0.65
		ash.amount = 28 if is_large_boss() else 18
		ash.lifetime = 0.65
		ash.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		ash.emission_sphere_radius = 28.0 if is_large_boss() else 18.0
		ash.direction = Vector2(0, -1)
		ash.spread = 65.0
		ash.gravity = Vector2(0, -45.0)
		ash.initial_velocity_min = 25.0
		ash.initial_velocity_max = 85.0
		ash.scale_amount_min = 2.5
		ash.scale_amount_max = 6.0
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		grad.colors = PackedColorArray([Color(1.0, 0.95, 0.72, 1.0), sin_color.lightened(0.25), Color(sin_color.r * 0.4, sin_color.g * 0.4, sin_color.b * 0.4, 0.0)])
		ash.color_ramp = grad
		ash.emitting = true
		ash.z_index = 12
		get_parent().add_child(ash)
		var atw := ash.create_tween()
		atw.tween_interval(0.85)
		atw.tween_callback(ash.queue_free)
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("dissolve_edge_color", sin_color.lightened(0.35))
		var tw := create_tween()
		tw.tween_method(func(v: float):
			if _shader_mat != null:
				_shader_mat.set_shader_parameter("dissolve_amount", v)
			modulate.a = 1.0 - v * 0.25
		, 0.0, 1.0, 0.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if _aura_light != null:
			tw.parallel().tween_property(_aura_light, "energy", 0.0, 0.42)
		tw.tween_callback(queue_free)
	else:
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.35)
		tw.tween_callback(queue_free)

func take_damage(amount: int) -> void:
	if amount <= 0:
		return
	var final_amount := amount
	if vulnerable > 0:
		final_amount = int(ceil(float(final_amount) * 1.5))
	var remaining := final_amount
	if shield > 0:
		var absorbed: int = min(shield, remaining)
		shield -= absorbed
		remaining -= absorbed
	if remaining > 0 and temp_hp > 0:
		var absorbed_tmp: int = min(temp_hp, remaining)
		temp_hp -= absorbed_tmp
		remaining -= absorbed_tmp
	if remaining > 0:
		var hp_before := hp
		hp = max(0, hp - remaining)
		took_hp_damage_since_turn = true
		var hp_lost := maxi(0, hp_before - hp)
		if is_player and thorns > 0 and hp_lost > 0:
			var thorns_lost := int(ceil(float(hp_lost) / 2.0))
			thorns = maxi(0, thorns - thorns_lost)
	if is_player:
		GameStateNode.record_stat("damage_taken", final_amount)
	else:
		GameStateNode.record_stat("damage_dealt", final_amount)
		if scale_str_on_hit_taken > 0 and hp > 0:
			strength += scale_str_on_hit_taken
			_spawn_floating_text("+%d STR!" % scale_str_on_hit_taken, Color(1.0, 0.56, 0.22))
		if hp > 0 and (final_amount >= 14 or final_amount >= int(ceil(float(max_hp) * 0.35))):
			var bark := EnemyBarkLibrary.pick_big_hit(self)
			if bark != "":
				show_bark(bark)
	_flash_timer = 0.18
	_hit_squash = 1.0
	_recoil_tilt = (0.20 if final_amount >= 10 else 0.10) * (-1.0 if is_player else 1.0)
	if hp > 0:
		play_anim("hit")
	else:
		play_anim("death")
	_spawn_floating_text("-%d" % final_amount, Color(1.0, 0.35, 0.3))
	queue_redraw()
	if hp <= 0:
		if board != null:
			board.unregister_unit(self)
		died.emit(self)
		EventBus.unit_died.emit(self)

func tick_turn_statuses() -> void:
	hexes_moved_this_turn = 0
	if taunt > 0:
		taunt -= 1
	if vulnerable > 0:
		vulnerable -= 1
	queue_redraw()

func heal(amount: int) -> void:
	if amount <= 0:
		return
	hp = min(max_hp, hp + amount)
	_spawn_floating_text("+%d" % amount, Color(0.4, 0.95, 0.5))
	queue_redraw()

func add_shield(amount: int, from_ally: bool = false) -> void:
	if amount <= 0:
		return
	shield += amount
	if from_ally:
		_ally_shield_preserve += amount
	_spawn_floating_text("+%d Shield" % amount, Color(0.45, 0.85, 1.0))
	queue_redraw()

func add_burn(stacks: int) -> void:
	if stacks <= 0:
		return
	burn += stacks
	_spawn_floating_text("+%d Burn" % stacks, Color(1.0, 0.55, 0.15))
	queue_redraw()

func tick_burn() -> void:
	if burn <= 0:
		return
	var dmg := burn
	var ashen_lung: bool = is_player and GameStateNode.has_relic(&"ashen_lung")
	var splash: int = dmg if ashen_lung else int(dmg / 2)
	burn = maxi(0, burn - 1)
	if splash > 0 and board != null:
		var origin := board_pos
		for d in HexField.DIRS:
			var adj := board.get_unit_at(origin + d)
			if adj is Unit and is_instance_valid(adj) and adj != self and adj.hp > 0:
				adj.take_damage(splash)
	if not ashen_lung:
		take_damage(dmg)

func reset_shield() -> void:
	shield = mini(shield, _ally_shield_preserve)
	_ally_shield_preserve = 0
	queue_redraw()

func _spawn_floating_text(txt: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.text = txt
	lbl.modulate = col
	lbl.position = Vector2(-28, -56)
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.z_index = 20
	add_child(lbl)
	var tw := create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 36, 0.65)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.65)
	tw.tween_callback(lbl.queue_free)

func show_bark(txt: String) -> void:
	if txt == "" or not is_inside_tree():
		return
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.05, 0.10, 0.92)
	st.border_color = sin_color.lightened(0.25)
	st.set_border_width_all(2)
	st.corner_radius_top_left = 10
	st.corner_radius_top_right = 10
	st.corner_radius_bottom_left = 10
	st.corner_radius_bottom_right = 10
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 5
	st.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel", st)
	panel.z_index = 35
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := Label.new()
	lbl.text = "\"%s\"" % txt
	lbl.modulate = Color(0.96, 0.91, 0.80)
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(lbl)
	panel.position = Vector2(-90, -118 if is_large_boss() else -96)
	panel.modulate.a = 0.0
	add_child(panel)
	var tw := create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.20)
	tw.parallel().tween_property(panel, "position:y", panel.position.y - 10, 0.20)
	tw.chain().tween_interval(2.4)
	tw.chain().tween_property(panel, "modulate:a", 0.0, 0.45)
	tw.tween_callback(panel.queue_free)

func _process(delta: float) -> void:
	_anim_time += delta
	var breathe_spd := 1.75 if _motion_style == "heavy" else (3.6 if _motion_style == "skitter" else (2.1 if is_large_boss() else 2.8))
	var breathe := sin(_anim_time * breathe_spd + _anim_phase)
	var squash_x := 1.0 + breathe * (0.036 if _motion_style == "heavy" else 0.025) + _hit_squash * 0.18
	var squash_y := 1.0 - breathe * (0.042 if _motion_style == "heavy" else 0.030) - _hit_squash * 0.16
	if _sprite_node != null:
		_sprite_node.scale = Vector2(_sprite_base_scale * squash_x, _sprite_base_scale * squash_y)
		if _motion_style == "float":
			var hover_y := sin(_anim_time * 2.4 + _anim_phase) * 6.5 - 5.0
			_sprite_node.position = Vector2(0, _sprite_foot_offset_y + hover_y)
			_sprite_node.rotation = sin(_anim_time * 1.6 + _anim_phase) * 0.045 + _recoil_tilt
		elif _motion_style == "skitter":
			var twitch := 0.0
			var cyc := fmod(_anim_time + _anim_phase, 3.2)
			if cyc < 0.16:
				twitch = sin(cyc * 45.0) * 2.2
			_sprite_node.position = Vector2(twitch, _sprite_foot_offset_y + breathe * 1.8)
			_sprite_node.rotation = _recoil_tilt
		else:
			_sprite_node.position = Vector2(0, _sprite_foot_offset_y + breathe * 2.2)
			_sprite_node.rotation = _recoil_tilt

	if absf(_recoil_tilt) > 0.001:
		_recoil_tilt = lerpf(_recoil_tilt, 0.0, minf(1.0, delta * 12.0))
	if _hit_squash > 0.0:
		_hit_squash = maxf(0.0, _hit_squash - delta * 5.2)

	# Sync status-driven shader uniforms & live burn particles
	if _burn_particles != null:
		_burn_particles.emitting = (burn > 0 and hp > 0 and not _is_dissolving)
	if _aura_light != null and not _is_dissolving:
		var base_e := 0.65 if is_large_boss() else 0.48
		_aura_light.energy = base_e + sin(_anim_time * 3.8 + _anim_phase) * 0.12
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("burn_amount", clampf(float(burn) / 5.0, 0.0, 1.0) if burn > 0 else 0.0)
		_shader_mat.set_shader_parameter("shield_amount", 1.0 if shield > 0 else 0.0)
		_shader_mat.set_shader_parameter("vuln_amount", 1.0 if vulnerable > 0 else 0.0)
		var enrage_val := clampf(float(maxi(0, strength - (2 if enemy_tier == EnemyTier.BOSS else 3))) / 5.0, 0.0, 1.0)
		_shader_mat.set_shader_parameter("enrage_amount", enrage_val)

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _shader_mat != null:
			_shader_mat.set_shader_parameter("flash_amount", clampf(_flash_timer / 0.18, 0.0, 1.0))
		queue_redraw()
	elif _shader_mat != null and float(_shader_mat.get_shader_parameter("flash_amount")) > 0.0:
		_shader_mat.set_shader_parameter("flash_amount", 0.0)
		queue_redraw()
	if is_active_turn and hp > 0 and not _is_dissolving:
		queue_redraw()

func _draw() -> void:
	var project_theme := ThemeDB.get_project_theme()
	var font: Font = project_theme.default_font if (project_theme != null and project_theme.default_font != null) else ThemeDB.fallback_font
	var body_col := Color(1, 1, 1) if _flash_timer > 0.0 else sin_color

	var is_big_boss := is_large_boss()
	var has_sprite := _sprite_node != null
	# Shadow
	if has_sprite:
		# Crisp ground shadow ellipse + subtle Sin-tinted ground ring under animated sprite feet
		var sh_pts := PackedVector2Array()
		var rx := 34.0 if is_big_boss else 28.0
		var ry := 12.0 if is_big_boss else 9.0
		for i in range(24):
			var a := TAU * float(i) / 24.0
			sh_pts.append(Vector2(cos(a) * rx, 16.0 + sin(a) * ry))
		draw_colored_polygon(sh_pts, Color(0, 0, 0, 0.50))
		var base_ring := Color(1.0, 0.88, 0.42, 0.90) if is_player else Color(sin_color.r, sin_color.g, sin_color.b, 0.80)
		sh_pts.append(sh_pts[0])
		draw_polyline(sh_pts, Color(1.0, 0.92, 0.40, 1.0) if is_highlighted else base_ring, 3.6 if is_highlighted else 2.2, true)
		if is_active_turn and hp > 0:
			var tp := 0.5 + 0.5 * sin(_anim_time * 5.2)
			var act_pts := PackedVector2Array()
			var arx := (rx + 7.5) + tp * 2.5
			var ary := (ry + 3.5) + tp * 1.2
			for i in range(24):
				var a := TAU * float(i) / 24.0
				act_pts.append(Vector2(cos(a) * arx, 16.0 + sin(a) * ary))
			draw_colored_polygon(act_pts, Color(1.0, 0.88, 0.32, 0.14 + tp * 0.14))
			act_pts.append(act_pts[0])
			draw_polyline(act_pts, Color(1.0, 0.95, 0.55, 0.85 + tp * 0.15), 3.2 + tp * 1.0, true)
	else:
		draw_circle(Vector2(0, 22 if is_big_boss else 14), 50.0 if is_big_boss else 24.0, Color(0, 0, 0, 0.45))

	# Active turn aura ring (for non-sprite tokens)
	if is_active_turn and not has_sprite and hp > 0:
		var tp := 0.5 + 0.5 * sin(_anim_time * 5.2)
		var ar := (64.0 if is_big_boss else (36.0 if enemy_tier == EnemyTier.BOSS else (33.0 if enemy_tier == EnemyTier.ELITE else 31.0))) + tp * 2.5
		draw_circle(Vector2(0, -4), ar + 3.0, Color(1.0, 0.88, 0.32, 0.14 + tp * 0.14))
		draw_arc(Vector2(0, -4), ar, 0, TAU, 40, Color(1.0, 0.95, 0.55, 0.88 + tp * 0.12), 4.0 + tp * 1.0, true)

	# Bidirectional hover highlight ring (syncs with left Enemy Intents list)
	if is_highlighted and not has_sprite:
		var hl_r := 62.0 if is_big_boss else (34.0 if enemy_tier == EnemyTier.BOSS else (31.0 if enemy_tier == EnemyTier.ELITE else 29.0))
		draw_circle(Vector2(0, -4), hl_r + 4.0, Color(1.0, 0.88, 0.35, 0.24))
		draw_arc(Vector2(0, -4), hl_r, 0, TAU, 40, Color(1.0, 0.90, 0.35, 0.98), 5.0 if is_big_boss else 4.0, true)

	var token_r := 26.0 if is_player else (56.0 if is_big_boss else (30.0 if enemy_tier == EnemyTier.BOSS else (27.0 if enemy_tier == EnemyTier.ELITE else 24.0)))
	var token_center := Vector2(0, -4)
	var ring_col := Color(1.0, 0.88, 0.55) if is_player else sin_color.lerp(Color(0.95, 0.78, 0.35) if is_big_boss else Color(0.85, 0.72, 0.42), 0.45 if is_big_boss else 0.35)

	if has_sprite:
		pass # AnimatedSprite2D handles the full character visual!
	elif portrait_texture != null:
		# Circular UV-mapped portrait medallion
		var segs := 28
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in range(segs):
			var a := TAU * float(i) / float(segs)
			var dir := Vector2(cos(a), sin(a))
			pts.append(token_center + dir * token_r)
			uvs.append(Vector2(0.5, 0.5) + dir * 0.5)
		draw_colored_polygon(pts, body_col if _flash_timer > 0.0 else Color.WHITE)
		draw_polygon(pts, PackedColorArray([body_col if _flash_timer > 0.0 else Color.WHITE]), uvs, portrait_texture)
		draw_arc(token_center, token_r, 0, TAU, 32, Color(0.06, 0.04, 0.06), 4.5, true)
		draw_arc(token_center, token_r, 0, TAU, 32, ring_col, 3.2 if is_big_boss else 2.6, true)
		# Distinct tier crests around portrait so Boss / Elite / Standard / Chaff read instantly
		if is_big_boss:
			draw_arc(token_center, token_r + 5.0, 0, TAU, 40, Color(1.0, 0.80, 0.25, 0.88), 2.8, true)
			for i in range(6):
				var a := -PI * 0.5 + TAU * float(i) / 6.0
				var p1 := token_center + Vector2(cos(a), sin(a)) * (token_r + 3.0)
				var p2 := token_center + Vector2(cos(a), sin(a)) * (token_r + 12.0)
				draw_line(p1, p2, Color(1.0, 0.86, 0.35, 0.95), 3.0, true)
		elif enemy_tier == EnemyTier.ELITE:
			draw_arc(token_center, token_r + 4.0, 0, TAU, 32, Color(0.96, 0.72, 0.32, 0.85), 2.2, true)
			for i in range(4):
				var a := TAU * float(i) / 4.0
				draw_circle(token_center + Vector2(cos(a), sin(a)) * (token_r + 4.0), 3.2, Color(1.0, 0.88, 0.45))
		elif not is_player and enemy_tier == EnemyTier.STANDARD:
			draw_arc(token_center, token_r + 2.5, 0, TAU, 28, Color(sin_color.r, sin_color.g, sin_color.b, 0.60), 1.8, true)
	elif is_player:
		# Player diamond/shield emblem
		var pts := PackedVector2Array([
			Vector2(0, -30), Vector2(22, -6), Vector2(14, 20), Vector2(-14, 20), Vector2(-22, -6)
		])
		draw_colored_polygon(pts, body_col)
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, Color(1.0, 0.92, 0.7), 3.0, true)
		draw_circle(Vector2(0, -8), 7, Color(1.0, 0.95, 0.8))
	else:
		# Demon horned circle silhouette
		draw_circle(Vector2(0, -2), 22, body_col)
		draw_arc(Vector2(0, -2), 22, 0, TAU, 24, Color(0.12, 0.05, 0.08), 3.0)
		var left_horn := PackedVector2Array([Vector2(-12, -18), Vector2(-24, -34), Vector2(-4, -22)])
		var right_horn := PackedVector2Array([Vector2(12, -18), Vector2(24, -34), Vector2(4, -22)])
		draw_colored_polygon(left_horn, Color(0.22, 0.14, 0.18))
		draw_colored_polygon(right_horn, Color(0.22, 0.14, 0.18))
		draw_circle(Vector2(-7, -4), 3.5, Color(1.0, 0.9, 0.35))
		draw_circle(Vector2(7, -4), 3.5, Color(1.0, 0.9, 0.35))

	# HP Bar
	var bar_w := 108.0 if is_big_boss else 56.0
	var bar_h := 11.0 if is_big_boss else 8.0
	var bar_pos := Vector2(-bar_w * 0.5, 56.0 if is_big_boss else 24.0)
	draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.1, 0.06, 0.08, 0.95))
	var ratio := clampf(float(hp) / float(max(1, max_hp)), 0.0, 1.0)
	var hp_col := Color(0.25, 0.85, 0.45) if is_player else Color(0.92, 0.25, 0.22)
	draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), hp_col)

	if font != null:
		var stat_text := "%d/%d" % [hp, max_hp]
		var out_col := Color(0.05, 0.03, 0.06, 0.96)
		if is_big_boss:
			draw_string_outline(font, Vector2(-60, 82), stat_text, HORIZONTAL_ALIGNMENT_CENTER, 120, 14, 4, out_col)
			draw_string(font, Vector2(-60, 82), stat_text, HORIZONTAL_ALIGNMENT_CENTER, 120, 14, Color(0.98, 0.94, 0.88))
			draw_string_outline(font, Vector2(-95, -66), unit_name, HORIZONTAL_ALIGNMENT_CENTER, 190, 15, 4, out_col)
			draw_string(font, Vector2(-95, -66), unit_name, HORIZONTAL_ALIGNMENT_CENTER, 190, 15, Color(1.0, 0.90, 0.65))
			draw_string_outline(font, Vector2(-64, 98), "ATK %d  Wt %d" % [attack_damage, get_enemy_hand_weight()], HORIZONTAL_ALIGNMENT_CENTER, 128, 12, 4, out_col)
			draw_string(font, Vector2(-64, 98), "ATK %d  Wt %d" % [attack_damage, get_enemy_hand_weight()], HORIZONTAL_ALIGNMENT_CENTER, 128, 12, Color(1.0, 0.68, 0.5))
		else:
			var name_y := -82.0 if (has_sprite and _is_flying_unit) else (-74.0 if has_sprite else -40.0)
			draw_string_outline(font, Vector2(-42, 46), stat_text, HORIZONTAL_ALIGNMENT_CENTER, 84, 12, 4, out_col)
			draw_string(font, Vector2(-42, 46), stat_text, HORIZONTAL_ALIGNMENT_CENTER, 84, 12, Color(0.96, 0.94, 0.9))
			draw_string_outline(font, Vector2(-60, name_y), unit_name, HORIZONTAL_ALIGNMENT_CENTER, 120, 12, 4, out_col)
			draw_string(font, Vector2(-60, name_y), unit_name, HORIZONTAL_ALIGNMENT_CENTER, 120, 12, Color(0.98, 0.92, 0.82))
			if not is_player:
				draw_string_outline(font, Vector2(-46, 60), "ATK %d  Wt %d" % [attack_damage, get_enemy_hand_weight()], HORIZONTAL_ALIGNMENT_CENTER, 92, 11, 4, out_col)
				draw_string(font, Vector2(-46, 60), "ATK %d  Wt %d" % [attack_damage, get_enemy_hand_weight()], HORIZONTAL_ALIGNMENT_CENTER, 92, 11, Color(1.0, 0.65, 0.5))

		# Compact status pill badges on the unit
		var pills: Array[Dictionary] = []
		if shield > 0:
			pills.append({"text": "SHD %d" % shield, "col": Color(0.35, 0.82, 0.98)})
		if burn > 0:
			pills.append({"text": "BRN %d" % burn, "col": Color(1.0, 0.56, 0.16)})
		if strength != 0:
			var st_txt := "STR +%d" % strength if strength > 0 else "STR %d" % strength
			pills.append({"text": st_txt, "col": Color(1.0, 0.84, 0.30) if strength > 0 else Color(0.92, 0.35, 0.45)})

		if pills.size() > 0:
			var pill_w := 46.0
			var gap := 4.0
			var total_w := float(pills.size()) * pill_w + float(pills.size() - 1) * gap
			var px := -total_w * 0.5
			var py := 65.0 if not is_player else 50.0
			for p in pills:
				var col: Color = p["col"]
				var rect := Rect2(Vector2(px, py), Vector2(pill_w, 16.0))
				draw_rect(rect, Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, 0.95))
				draw_rect(rect, col, false, 1.4)
				draw_string(font, Vector2(px, py + 12.0), p["text"], HORIZONTAL_ALIGNMENT_CENTER, pill_w, 10, col.lightened(0.3))
				px += pill_w + gap
