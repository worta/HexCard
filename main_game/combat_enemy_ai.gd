extends RefCounted

class_name CombatEnemyAI

static func choose_target_player(enemy: Unit, from: Vector2i, hex_field: HexField, local_player: Player, coop_players: Dictionary, max_reach: int = -1) -> Player:
	if coop_players.is_empty():
		return local_player if (is_instance_valid(local_player) and local_player.hp > 0) else null
	var mode: int = enemy.ai_targeting if is_instance_valid(enemy) else Unit.AITargeting.NEAREST
	var all_living: Array[Player] = []
	var in_reach: Array[Player] = []
	for p in coop_players.values():
		if not is_instance_valid(p) or p.hp <= 0:
			continue
		all_living.append(p)
		if max_reach >= 0 and hex_field.hex_distance(from, p.board_pos) <= max_reach:
			in_reach.append(p)
	var living: Array[Player] = in_reach if not in_reach.is_empty() else all_living
	if living.is_empty():
		return null
	var best_taunt: Player = null
	var best_taunt_dist := 99999
	for p in living:
		var d := hex_field.hex_distance(from, p.board_pos)
		if p.taunt > 0 and d < best_taunt_dist:
			best_taunt_dist = d
			best_taunt = p
	if best_taunt != null:
		return best_taunt
	var best: Player = living[0]
	for i in range(1, living.size()):
		var cand: Player = living[i]
		var cd := hex_field.hex_distance(from, cand.board_pos)
		var bd := hex_field.hex_distance(from, best.board_pos)
		match mode:
			Unit.AITargeting.HUNTER:
				if cand.hp < best.hp or (cand.hp == best.hp and cd < bd):
					best = cand
			Unit.AITargeting.RIVAL:
				if cand.hp > best.hp or (cand.hp == best.hp and cd < bd):
					best = cand
			Unit.AITargeting.STALKER:
				if cd > bd or (cd == bd and cand.hp < best.hp):
					best = cand
			Unit.AITargeting.BREAKER:
				if cand.shield > best.shield or (cand.shield == best.shield and cd < bd):
					best = cand
			Unit.AITargeting.ZEALOT:
				var c_debuff := cand.burn + cand.vulnerable * 2
				var b_debuff := best.burn + best.vulnerable * 2
				if c_debuff > b_debuff or (c_debuff == b_debuff and cd < bd):
					best = cand
			_:
				if cd < bd:
					best = cand
	return best

static func _has_lethal_hazard(hex_field: HexField, mover: Unit, anchor: Vector2i) -> bool:
	var fcells: Array[Vector2i] = mover.get_footprint_cells(anchor) if mover != null else [anchor]
	for fc in fcells:
		var obj := hex_field.get_tile_object(fc)
		if obj == HexField.TileObject.ABYSS_PIT or obj == HexField.TileObject.BOMB_KEG:
			return true
	return false

static func _has_negative_hazard(hex_field: HexField, mover: Unit, anchor: Vector2i) -> bool:
	var fcells: Array[Vector2i] = mover.get_footprint_cells(anchor) if mover != null else [anchor]
	for fc in fcells:
		var obj := hex_field.get_tile_object(fc)
		if obj == HexField.TileObject.EMBER_PIT or obj == HexField.TileObject.CURSED_MIRE:
			return true
		if hex_field.cracking_cells.has(fc) or hex_field.telegraphed_cells.has(fc):
			return true
	return false

static func _is_step_passable(hex_field: HexField, mover: Unit, anchor: Vector2i, allow_negative: bool, allow_lethal: bool) -> bool:
	if not hex_field.has_cell(anchor):
		return false
	if mover != null:
		if not hex_field.can_unit_occupy(mover, anchor):
			return false
	elif hex_field.is_cell_occupied(anchor) or hex_field.is_blocking_object(anchor):
		return false
	if not allow_lethal and _has_lethal_hazard(hex_field, mover, anchor):
		return false
	if not allow_negative and _has_negative_hazard(hex_field, mover, anchor):
		return false
	return true

static func _bfs_first_step(from: Vector2i, goal: Vector2i, hex_field: HexField, mover: Unit, allow_negative: bool, allow_lethal: bool) -> Dictionary:
	var curr_dist := hex_field.hex_distance(from, goal)
	if curr_dist <= 1:
		return {"step": from, "reaches_adj": true, "best_dist": curr_dist}
	var queue: Array[Vector2i] = [from]
	var parent: Dictionary = {from: from}
	var best_node := from
	var best_dist := curr_dist
	var head := 0
	while head < queue.size():
		var curr: Vector2i = queue[head]
		head += 1
		for d in HexField.DIRS:
			var n := curr + d
			if parent.has(n):
				continue
			if not _is_step_passable(hex_field, mover, n, allow_negative, allow_lethal):
				continue
			parent[n] = curr
			queue.append(n)
			var nd := hex_field.hex_distance(n, goal)
			if nd < best_dist:
				best_dist = nd
				best_node = n
			if nd <= 1:
				head = queue.size()
				break
	if best_node == from:
		return {"step": from, "reaches_adj": false, "best_dist": curr_dist}
	var step := best_node
	while parent.get(step, from) != from:
		step = parent[step]
	return {"step": step, "reaches_adj": (best_dist <= 1), "best_dist": best_dist}

static func find_best_step_away(from: Vector2i, threat: Vector2i, hex_field: HexField, mover: Unit = null) -> Vector2i:
	var pathing: int = mover.ai_pathing if mover != null else Unit.AIPathing.NORMAL
	var best := from
	var best_dist := hex_field.hex_distance(from, threat)
	if pathing == Unit.AIPathing.MAD:
		for d in HexField.DIRS:
			var n := from + d
			if _is_step_passable(hex_field, mover, n, true, true):
				var dist := hex_field.hex_distance(n, threat)
				if dist > best_dist:
					best_dist = dist
					best = n
		return best
	# Try strictly safe steps first (for both CAREFUL and NORMAL)
	for d in HexField.DIRS:
		var n := from + d
		if _is_step_passable(hex_field, mover, n, false, false):
			var dist := hex_field.hex_distance(n, threat)
			if dist > best_dist:
				best_dist = dist
				best = n
	if best == from and pathing == Unit.AIPathing.NORMAL:
		for d in HexField.DIRS:
			var n := from + d
			if _is_step_passable(hex_field, mover, n, true, false):
				var dist := hex_field.hex_distance(n, threat)
				if dist > best_dist:
					best_dist = dist
					best = n
	return best

static func find_best_step_toward(from: Vector2i, goal: Vector2i, hex_field: HexField, mover: Unit = null) -> Vector2i:
	var pathing: int = mover.ai_pathing if mover != null else Unit.AIPathing.NORMAL
	if pathing == Unit.AIPathing.MAD:
		return _bfs_first_step(from, goal, hex_field, mover, true, true)["step"]
	if pathing == Unit.AIPathing.CAREFUL:
		return _bfs_first_step(from, goal, hex_field, mover, false, false)["step"]
	var safe_res := _bfs_first_step(from, goal, hex_field, mover, false, false)
	if bool(safe_res["reaches_adj"]):
		return safe_res["step"]
	var hazard_res := _bfs_first_step(from, goal, hex_field, mover, true, false)
	if bool(hazard_res["reaches_adj"]) or int(hazard_res["best_dist"]) < int(safe_res["best_dist"]):
		return hazard_res["step"]
	return safe_res["step"]

static func inspect_enemy_card(enemy: Unit, card: Card) -> Dictionary:
	var info := {"move_steps": 0, "has_attack": false, "damage": 0, "range": enemy.attack_range, "retreat_steps": 0}
	if card == null:
		return info
	for eff in card.effects:
		if eff == null:
			continue
		if eff is MoveSteps:
			info["move_steps"] = int(info["move_steps"]) + (eff as MoveSteps).max_steps
		elif eff is UnshackledStrikeEffect:
			var us := eff as UnshackledStrikeEffect
			info["has_attack"] = true
			info["range"] = 1 + (enemy.bonus_range if is_instance_valid(enemy) else 0)
			if is_instance_valid(enemy) and not enemy.has_shackles():
				info["move_steps"] = maxi(int(info["move_steps"]), us.unleashed_move)
				info["damage"] = int(info["damage"]) + us.unleashed_damage
				info["retreat_steps"] = us.unleashed_retreat
			else:
				info["damage"] = int(info["damage"]) + us.shackled_damage
		elif eff is DamageEffect:
			var de := eff as DamageEffect
			info["has_attack"] = true
			info["damage"] = int(info["damage"]) + (de.amount * maxi(1, de.hits))
			info["range"] = de.get_range() + (enemy.bonus_range if is_instance_valid(enemy) else 0)
		elif not eff.is_self_effect() and eff.get_range() > 0:
			var er := eff.get_range() + (enemy.bonus_range if (is_instance_valid(enemy) and eff.target_type != null and eff.target_type.type == TargetType.TargetCategory.ENEMY) else 0)
			if er > int(info["range"]):
				info["range"] = er
	return info

static func apply_boss_turn_scaling(enemy: Unit, hint_label: Label) -> void:
	if not is_instance_valid(enemy) or enemy.hp <= 0:
		return
	var triggered: Array[String] = []
	if enemy.scale_if_shield_kept > 0 and enemy.shield > 0:
		enemy.strength += enemy.scale_if_shield_kept
		enemy._spawn_floating_text("+%d STR (SHD)" % enemy.scale_if_shield_kept, Color(1.0, 0.78, 0.28))
		triggered.append("+%d STR (Shield kept)" % enemy.scale_if_shield_kept)
	if enemy.scale_if_not_damaged and not enemy.took_hp_damage_since_turn:
		enemy.strength += 2
		enemy.add_shield(6)
		enemy._spawn_floating_text("+2 STR (UNSCATHED)", Color(1.0, 0.56, 0.28))
		triggered.append("+2 STR / +6 SHD (unwounded)")
	enemy.took_hp_damage_since_turn = false
	var next_turn := enemy._boss_turn_counter + 1
	if enemy.scale_str_every > 0 and (next_turn % enemy.scale_str_every) == 0:
		enemy.strength += enemy.scale_str_amount
		enemy._spawn_floating_text("+%d STR" % enemy.scale_str_amount, Color(1.0, 0.42, 0.24))
		triggered.append("+%d STR (escalation)" % enemy.scale_str_amount)
	if not triggered.is_empty():
		enemy.queue_redraw()
		if hint_label != null:
			hint_label.text = "%s scales: %s!" % [enemy.unit_name, ", ".join(triggered)]

static func ignite_random_empty_hex(enemy: Unit, hex_field: HexField, hint_label: Label) -> void:
	if hex_field == null:
		return
	var candidates: Array[Vector2i] = []
	for cell_k in hex_field.cells.keys():
		if cell_k is Vector2i and hex_field.get_tile_object(cell_k) == HexField.TileObject.NONE and hex_field.get_unit_at(cell_k) == null:
			candidates.append(cell_k)
	if candidates.is_empty():
		return
	var chosen: Vector2i = candidates[randi() % candidates.size()]
	hex_field.tile_objects[chosen] = HexField.TileObject.EMBER_PIT
	hex_field.queue_redraw()
	if NetworkManager.is_multiplayer and NetworkManager.is_host:
		var hdata: Array = []
		for cell_k in hex_field.tile_objects.keys():
			hdata.append([cell_k, int(hex_field.tile_objects[cell_k])])
		NetworkManager.sync_hazards(hdata)
	if hint_label != null:
		hint_label.text = "%s ignites a hex into an Ember Pit!" % enemy.unit_name

static func get_card_intent_badges(card: Card, owner_unit: Unit = null) -> Array[Dictionary]:
	var badges: Array[Dictionary] = []
	if card == null:
		return badges
	for eff in card.effects:
		if eff == null:
			continue
		var is_aoe := eff.target_type != null and eff.target_type.area_type != TargetType.AreaType.SINGLE
		if eff is DamageEffect:
			var d := eff as DamageEffect
			badges.append({"text": "%s %d" % ["AoE" if is_aoe else "DMG", d.amount], "color": Color(0.95, 0.30, 0.26)})
		elif eff is MoveSteps:
			var m := eff as MoveSteps
			badges.append({"text": "MOV %d" % m.max_steps, "color": Color(0.42, 0.78, 1.0)})
		elif eff is ShieldEffect:
			var s := eff as ShieldEffect
			badges.append({"text": "SHD %d" % s.amount, "color": Color(0.38, 0.85, 0.90)})
		elif eff is HealEffect:
			var h := eff as HealEffect
			badges.append({"text": "HEAL %d" % h.amount, "color": Color(0.38, 0.90, 0.48)})
		elif eff is BurnEffect:
			var b := eff as BurnEffect
			badges.append({"text": "BRN %d" % b.stacks, "color": Color(1.0, 0.56, 0.18)})
		elif eff is PushEffect:
			var p := eff as PushEffect
			badges.append({"text": "PSH %d" % p.distance, "color": Color(0.96, 0.76, 0.28)})
		elif eff is StealSoulsEffect:
			var st := eff as StealSoulsEffect
			badges.append({"text": "STL %d" % st.amount, "color": Color(0.98, 0.80, 0.24)})
		elif eff is FleeEffect:
			badges.append({"text": "FLEE", "color": Color(0.98, 0.62, 0.24)})
		elif eff is BuffAlliesEffect:
			badges.append({"text": "BUF", "color": Color(0.80, 0.56, 0.98)})
		elif eff is SummonEnemyEffect:
			badges.append({"text": "SMN", "color": Color(0.94, 0.72, 0.30)})
		elif eff is ShackleBreakEffect:
			badges.append({"text": "BRK", "color": Color(0.95, 0.76, 0.34)})
		elif eff is UnshackledStrikeEffect:
			var us := eff as UnshackledStrikeEffect
			var is_free := is_instance_valid(owner_unit) and not owner_unit.has_shackles()
			badges.append({"text": ("FREE %d" if is_free else "DMG %d") % (us.unleashed_damage if is_free else us.shackled_damage), "color": Color(1.0, 0.34, 0.24) if is_free else Color(0.90, 0.56, 0.34)})
		else:
			badges.append({"text": "SPC", "color": Color(0.76, 0.48, 0.98)})
	var enemy_rng := card.get_enemy_target_range(false)
	if enemy_rng > 0:
		var bonus_r := owner_unit.bonus_range if is_instance_valid(owner_unit) else 0
		badges.append({"text": "RNG %d" % (enemy_rng + bonus_r), "color": Color(0.86, 0.78, 0.56)})
	if badges.is_empty():
		badges.append({"text": "SPC", "color": Color(0.65, 0.62, 0.60)})
	return badges
