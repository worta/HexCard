extends RefCounted

class_name CombatEnemyAI

static func choose_target_player(enemy: Unit, from: Vector2i, hex_field: HexField, local_player: Player, coop_players: Dictionary) -> Player:
	if not NetworkManager.is_multiplayer or coop_players.is_empty():
		return local_player if (is_instance_valid(local_player) and local_player.hp > 0) else null
	var mode: int = enemy.ai_targeting if is_instance_valid(enemy) else Unit.AITargeting.NEAREST
	var best_taunt: Player = null
	var best_taunt_dist := 99999
	var living: Array[Player] = []
	for p in coop_players.values():
		if not is_instance_valid(p) or p.hp <= 0:
			continue
		living.append(p)
		var d := hex_field.hex_distance(from, p.board_pos)
		if p.taunt > 0 and d < best_taunt_dist:
			best_taunt_dist = d
			best_taunt = p
	if best_taunt != null:
		return best_taunt
	if living.is_empty():
		return null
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

static func find_best_step_away(from: Vector2i, threat: Vector2i, hex_field: HexField, mover: Unit = null) -> Vector2i:
	var best := from
	var best_dist := hex_field.hex_distance(from, threat)
	for d in HexField.DIRS:
		var n := from + d
		if not hex_field.has_cell(n):
			continue
		if mover != null:
			if not hex_field.can_unit_occupy(mover, n):
				continue
		elif hex_field.is_cell_occupied(n) or hex_field.is_blocking_object(n):
			continue
		var n_obj := hex_field.get_tile_object(n)
		if n_obj == HexField.TileObject.ABYSS_PIT or n_obj == HexField.TileObject.BOMB_KEG:
			continue
		var dist := hex_field.hex_distance(n, threat)
		if dist > best_dist:
			best_dist = dist
			best = n
	return best

static func find_best_step_toward(from: Vector2i, goal: Vector2i, hex_field: HexField, mover: Unit = null) -> Vector2i:
	var best := from
	var curr_dist := hex_field.hex_distance(from, goal)
	var best_dist := curr_dist
	for d in HexField.DIRS:
		var n := from + d
		if not hex_field.has_cell(n):
			continue
		if mover != null:
			if not hex_field.can_unit_occupy(mover, n):
				continue
		elif hex_field.is_cell_occupied(n) or hex_field.is_blocking_object(n):
			continue
		var n_obj := hex_field.get_tile_object(n)
		if n_obj == HexField.TileObject.ABYSS_PIT or n_obj == HexField.TileObject.BOMB_KEG:
			continue
		var dist := hex_field.hex_distance(n, goal)
		if dist < best_dist:
			best_dist = dist
			best = n
	# If strictly closer hexes are blocked (e.g. behind a pillar or ally), sidestep around!
	if best == from:
		for d in HexField.DIRS:
			var n := from + d
			if not hex_field.has_cell(n):
				continue
			if mover != null:
				if not hex_field.can_unit_occupy(mover, n):
					continue
			elif hex_field.is_cell_occupied(n) or hex_field.is_blocking_object(n):
				continue
			var n_obj := hex_field.get_tile_object(n)
			if n_obj == HexField.TileObject.ABYSS_PIT or n_obj == HexField.TileObject.BOMB_KEG:
				continue
			var dist := hex_field.hex_distance(n, goal)
			if dist <= curr_dist:
				return n
	return best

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
			info["range"] = 1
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
			info["range"] = de.get_range()
		elif not eff.is_self_effect() and eff.get_range() > int(info["range"]):
			info["range"] = eff.get_range()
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
	if badges.is_empty():
		badges.append({"text": "SPC", "color": Color(0.65, 0.62, 0.60)})
	return badges
