@tool
extends RefCounted

class_name EffectContext

var caster: Unit
var board: HexField
var target_cell: Vector2i
var target_unit: Unit
var game_scene: Node
var card: Card = null
var sins_played_this_turn: int = 0
var unique_sins_played_this_turn: int = 0
var actor_ctx: Dictionary = {}
var log_entries: Array[String] = []

func _init(
	p_caster: Unit,
	p_board: HexField,
	p_target_cell: Vector2i,
	p_game_scene: Node,
	p_sins_played_this_turn: int = 0,
	p_card: Card = null,
	p_unique_sins_played_this_turn: int = 0,
	p_actor_ctx: Dictionary = {}
) -> void:
	caster = p_caster
	board = p_board
	target_cell = p_target_cell
	game_scene = p_game_scene
	sins_played_this_turn = p_sins_played_this_turn
	unique_sins_played_this_turn = p_unique_sins_played_this_turn
	card = p_card
	actor_ctx = p_actor_ctx
	target_unit = null
	if board != null:
		var u := board.get_unit_at(target_cell)
		if u is Unit and is_instance_valid(u):
			target_unit = u

func has_living_target() -> bool:
	return target_unit != null and is_instance_valid(target_unit) and target_unit.hp > 0

func is_local_caster() -> bool:
	if game_scene == null or caster == null:
		return true
	var local_p: Variant = game_scene.get("player")
	if local_p == null:
		return true
	return caster == local_p

func get_actor_souls() -> int:
	if actor_ctx.has("souls"):
		return int(actor_ctx["souls"])
	return GameStateNode.souls

func get_actor_dominant_sin() -> String:
	if actor_ctx.has("dominant_sin"):
		return str(actor_ctx["dominant_sin"])
	return GameStateNode.get_dominant_sin_name()

func get_actor_deck_sin_count(sin_type: int) -> int:
	if sin_type < 0:
		return 0
	if actor_ctx.has("deck_sin_counts"):
		var counts = actor_ctx["deck_sin_counts"]
		if counts is Dictionary:
			if counts.has(sin_type):
				return int(counts[sin_type])
			if counts.has(str(sin_type)):
				return int(counts[str(sin_type)])
			return 0
	return GameStateNode.count_sin_in_deck(sin_type)

func get_actor_hand_weight() -> int:
	if actor_ctx.has("hand_weight"):
		return int(actor_ctx["hand_weight"])
	if game_scene != null and game_scene.has_method("_get_hand_weight"):
		return int(game_scene.call("_get_hand_weight"))
	return 0

func actor_has_burden_in_hand() -> bool:
	if actor_ctx.has("burden_in_hand"):
		return bool(actor_ctx["burden_in_hand"])
	if game_scene != null:
		var hand_arr = game_scene.get("current_hand")
		if hand_arr is Array:
			for hc in hand_arr:
				if hc != null and hc.get_effective_id() == &"burden":
					return true
	return false

func get_actor_last_card_cost() -> int:
	if actor_ctx.has("last_card_cost"):
		return int(actor_ctx["last_card_cost"])
	if game_scene != null:
		return int(game_scene.get("_last_card_cost"))
	return -1

func get_actor_last_card_sins() -> Array:
	if actor_ctx.has("last_card_sins"):
		var ls = actor_ctx["last_card_sins"]
		if ls is Array:
			return ls
	if game_scene != null:
		var prev_sins = game_scene.get("_last_card_sins")
		if prev_sins is Array:
			return prev_sins
	return []

func actor_has_relic(rid: StringName) -> bool:
	if actor_ctx.has("relics"):
		var rels = actor_ctx["relics"]
		if rels is Array:
			return (String(rid) in rels) or (rid in rels)
	return GameStateNode.has_relic(rid)

func with_target(cell: Vector2i, unit: Unit) -> EffectContext:
	var copy := EffectContext.new(caster, board, cell, game_scene, sins_played_this_turn, card, unique_sins_played_this_turn, actor_ctx)
	copy.target_unit = unit
	copy.log_entries = log_entries
	return copy

func add_log(msg: String) -> void:
	if msg != "":
		log_entries.append(msg)
