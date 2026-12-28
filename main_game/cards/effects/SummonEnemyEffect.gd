@tool
extends Effect

class_name SummonEnemyEffect

@export var summon_kind: String = "husk"
@export var max_summons: int = 2

func get_description() -> String:
	var label := "Whisper Imp" if summon_kind == "imp" else "Ash Husk"
	return "Summon: Call a %s onto an adjacent hex (max %d). Slaying the summoner destroys all its summons." % [label, max_summons]

func apply(ctx: EffectContext) -> bool:
	if ctx.caster == null or not (ctx.caster is Unit) or ctx.game_scene == null or ctx.board == null:
		return false
	var summoner := ctx.caster as Unit
	if summoner.is_player or summoner.hp <= 0:
		return false
	var enemies_arr = ctx.game_scene.get("enemies")
	var units_node = ctx.game_scene.get("units_container")
	if not (enemies_arr is Array) or units_node == null:
		return false
	var active_count := 0
	for e in enemies_arr:
		if is_instance_valid(e) and e is Unit and e.hp > 0 and e.summoned_by == summoner:
			active_count += 1
	if active_count >= max_summons:
		summoner._spawn_floating_text("MAX SUMMONS", Color(0.85, 0.72, 0.48))
		return false
	var spawn_cell := Vector2i(999, 999)
	for n in ctx.board.get_neighbors(summoner.board_pos):
		if ctx.board.has_cell(n) and not ctx.board.is_blocking_object(n) and ctx.board.get_unit_at(n) == null:
			spawn_cell = n
			break
	if spawn_cell.x == 999:
		for n2 in ctx.board.get_cells_in_range(summoner.board_pos, 2):
			if not ctx.board.is_blocking_object(n2) and ctx.board.get_unit_at(n2) == null:
				spawn_cell = n2
				break
	if spawn_cell.x == 999:
		return false
	var unit_scene: PackedScene = load("res://main_game/game_elements/Unit.tscn")
	if unit_scene == null:
		return false
	var cfg: Dictionary = EnemyEncounters.create_chaff_imp(spawn_cell, 0.85) if summon_kind == "imp" else EnemyEncounters.create_chaff_husk(spawn_cell, 0.85)
	var minion := unit_scene.instantiate() as Unit
	units_node.add_child(minion)
	minion.setup_from_config(cfg, ctx.board)
	minion.summoned_by = summoner
	minion.turn_order_value = summoner.turn_order_value + minion.base_turn_weight + 4
	minion.last_turn_seq = summoner.last_turn_seq
	minion.died.connect(ctx.game_scene._on_unit_died)
	enemies_arr.append(minion)
	minion._spawn_floating_text("SUMMONED!", Color(0.92, 0.70, 0.34))
	var hl = ctx.game_scene.get("hint_label")
	if hl != null:
		hl.text = "%s summoned a %s! (Slay %s to collapse its summons!)" % [summoner.unit_name, minion.unit_name, summoner.unit_name]
	if ctx.game_scene.has_method("_refresh_hud"):
		ctx.game_scene._refresh_hud()
	ctx.add_log("%s summoned %s" % [summoner.unit_name, minion.unit_name])
	return true
