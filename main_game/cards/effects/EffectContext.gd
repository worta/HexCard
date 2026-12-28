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
var log_entries: Array[String] = []

func _init(
	p_caster: Unit,
	p_board: HexField,
	p_target_cell: Vector2i,
	p_game_scene: Node,
	p_sins_played_this_turn: int = 0,
	p_card: Card = null,
	p_unique_sins_played_this_turn: int = 0
) -> void:
	caster = p_caster
	board = p_board
	target_cell = p_target_cell
	game_scene = p_game_scene
	sins_played_this_turn = p_sins_played_this_turn
	unique_sins_played_this_turn = p_unique_sins_played_this_turn
	card = p_card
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

func with_target(cell: Vector2i, unit: Unit) -> EffectContext:
	var copy := EffectContext.new(caster, board, cell, game_scene, sins_played_this_turn, card, unique_sins_played_this_turn)
	copy.target_unit = unit
	copy.log_entries = log_entries
	return copy

func add_log(msg: String) -> void:
	if msg != "":
		log_entries.append(msg)
