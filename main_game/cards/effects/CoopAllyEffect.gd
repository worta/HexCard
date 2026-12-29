@tool
extends Effect

class_name CoopAllyEffect

enum Mode {
	BUFF_NEAR_ALLIES,     # Heal / Shield / TempHP / Strength / Elusive to self + allies within range_cells
	BUFF_OTHER_ALLIES,    # Same, excluding self
	SELF_PER_NEAR_ALLY,   # Buff self scaled by count of OTHER living allies within range_cells
	COPY_SHIELD_TO_ALLIES,# Copy a share (pct = amount) of caster's shield to allies within range_cells
	CLEANSE_ALLIES,       # Remove Burn & Vulnerable from allies within range_cells (+heal_amount per debuff)
	SWAP_LOWEST_ALLY,     # Swap with lowest-HP ally within range_cells (+shield_amount to them, +taunt_amount to self)
	RESCUE_FAR_ALLY,      # Pull farthest ally within range_cells closer (+shield_amount to them)
	DAMAGE_ADJ_TO_ALLIES, # Deal amount dmg (+burn_amount) to every enemy adjacent to ANY living ally
	VULN_NEAR_ALLIES,     # Apply amount Vulnerable to every enemy within range_cells of ANY living ally
	FLANK_BONUS_DAMAGE,   # Deal base amount dmg (+bonus_amount if any OTHER ally is adjacent to target)
	VERDICT_PER_ALLY,     # Deal amount + bonus_amount * (other living allies within range_cells) to target
	COND_NEAR_ALLY,       # If any other ally is within range_cells: grant elusive/move/draw
}

@export var mode: int = Mode.BUFF_NEAR_ALLIES
@export var range_cells: int = 3
@export var amount: int = 0
@export var bonus_amount: int = 0
@export var shield_amount: int = 0
@export var heal_amount: int = 0
@export var temp_hp_amount: int = 0
@export var strength_amount: int = 0
@export var elusive_amount: int = 0
@export var thorns_amount: int = 0
@export var taunt_amount: int = 0
@export var burn_amount: int = 0
@export var custom_desc: String = ""

func get_description() -> String:
	return custom_desc if custom_desc != "" else "Co-op effect targeting allies."

func _get_all_living_players(ctx: EffectContext) -> Array[Player]:
	var out: Array[Player] = []
	if ctx.game_scene != null:
		var cp = ctx.game_scene.get("coop_players")
		if cp is Dictionary and cp.size() > 0:
			for p in cp.values():
				if is_instance_valid(p) and p is Player and p.hp > 0:
					out.append(p)
			return out
	if ctx.caster is Player and ctx.caster.hp > 0:
		out.append(ctx.caster as Player)
	return out

func apply(ctx: EffectContext) -> bool:
	if ctx.caster == null or not (ctx.caster is Unit) or ctx.board == null or ctx.game_scene == null:
		return false
	var caster := ctx.caster as Unit
	var players := _get_all_living_players(ctx)
	var others: Array[Player] = []
	for p in players:
		if p != caster:
			others.append(p)

	match mode:
		Mode.BUFF_NEAR_ALLIES, Mode.BUFF_OTHER_ALLIES:
			var list := players if mode == Mode.BUFF_NEAR_ALLIES else others
			var hit := 0
			for p in list:
				if ctx.board.hex_distance(caster.board_pos, p.board_pos) <= range_cells:
					if heal_amount > 0: p.heal(heal_amount)
					if shield_amount > 0: p.add_shield(shield_amount, p != caster)
					if temp_hp_amount > 0: p.temp_hp += temp_hp_amount
					if strength_amount > 0: p.strength += strength_amount
					if elusive_amount > 0: p.elusive += elusive_amount
					if thorns_amount > 0: p.thorns += thorns_amount
					p.queue_redraw()
					hit += 1
			return hit > 0

		Mode.SELF_PER_NEAR_ALLY:
			var count := 0
			for p in others:
				if ctx.board.hex_distance(caster.board_pos, p.board_pos) <= range_cells:
					count += 1
			if shield_amount > 0 and count > 0: caster.add_shield(shield_amount * count)
			if strength_amount > 0 and count > 0: caster.strength += strength_amount * count
			if heal_amount > 0 and count > 0: caster.heal(heal_amount * count)
			if taunt_amount > 0: caster.taunt += taunt_amount
			if thorns_amount > 0: caster.thorns += thorns_amount
			caster.queue_redraw()
			return true

		Mode.COPY_SHIELD_TO_ALLIES:
			var share := maxi(bonus_amount, int(ceil(float(caster.shield) * float(amount) / 100.0)))
			var hit := 0
			for p in others:
				if ctx.board.hex_distance(caster.board_pos, p.board_pos) <= range_cells:
					p.add_shield(share, p != caster)
					hit += 1
			return hit > 0

		Mode.CLEANSE_ALLIES:
			var hit := 0
			for p in players:
				if ctx.board.hex_distance(caster.board_pos, p.board_pos) <= range_cells:
					var cleared := (1 if p.burn > 0 else 0) + (1 if p.vulnerable > 0 else 0)
					p.burn = 0
					p.vulnerable = 0
					if cleared > 0 and heal_amount > 0:
						p.heal(heal_amount * cleared)
					p.queue_redraw()
					hit += 1
			return hit > 0

		Mode.SWAP_LOWEST_ALLY:
			var best: Player = null
			for p in others:
				if ctx.board.hex_distance(caster.board_pos, p.board_pos) <= range_cells:
					if best == null or p.hp < best.hp:
						best = p
			if best == null:
				return false
			var a_pos := caster.board_pos
			var b_pos := best.board_pos
			caster.move_to_cell(b_pos)
			best.move_to_cell(a_pos)
			if shield_amount > 0: best.add_shield(shield_amount, best != caster)
			if elusive_amount > 0:
				caster.elusive += elusive_amount
				best.elusive += elusive_amount
			if taunt_amount > 0: caster.taunt += taunt_amount
			return true

		Mode.RESCUE_FAR_ALLY:
			var far: Player = null
			var far_d := -1
			for p in others:
				var d := ctx.board.hex_distance(caster.board_pos, p.board_pos)
				if d > far_d:
					far_d = d
					far = p
			if far == null:
				return false
			for _s in range(maxi(1, amount)):
				var best_c := far.board_pos
				var best_d := ctx.board.hex_distance(far.board_pos, caster.board_pos)
				for n in ctx.board.get_neighbors(far.board_pos):
					if ctx.board.has_cell(n) and ctx.board.get_unit_at(n) == null and not ctx.board.is_blocking_object(n):
						var nd := ctx.board.hex_distance(n, caster.board_pos)
						if nd < best_d:
							best_d = nd
							best_c = n
				if best_c == far.board_pos:
					break
				far.move_to_cell(best_c)
			if shield_amount > 0: far.add_shield(shield_amount, far != caster)
			return true

		Mode.DAMAGE_ADJ_TO_ALLIES:
			var enemies_arr = ctx.game_scene.get("enemies")
			if not (enemies_arr is Array):
				return false
			var hit := 0
			for e in enemies_arr.duplicate():
				if not is_instance_valid(e) or not (e is Unit) or e.hp <= 0:
					continue
				var eu := e as Unit
				var near_ally := false
				for p in players:
					if ctx.board.hex_distance(p.board_pos, eu.board_pos) <= range_cells:
						near_ally = true
						break
				if near_ally:
					eu.take_damage(amount + caster.strength)
					if burn_amount > 0 and is_instance_valid(eu) and eu.hp > 0:
						eu.add_burn(burn_amount)
					hit += 1
			return hit > 0

		Mode.VULN_NEAR_ALLIES:
			var enemies_arr = ctx.game_scene.get("enemies")
			if not (enemies_arr is Array):
				return false
			var hit := 0
			for e in enemies_arr:
				if not is_instance_valid(e) or not (e is Unit) or e.hp <= 0:
					continue
				var eu := e as Unit
				var near_ally := false
				for p in players:
					if ctx.board.hex_distance(p.board_pos, eu.board_pos) <= range_cells:
						near_ally = true
						break
				if near_ally:
					eu.vulnerable += amount
					eu.queue_redraw()
					hit += 1
			return hit > 0

		Mode.FLANK_BONUS_DAMAGE:
			if not ctx.has_living_target():
				return false
			var flanked := false
			for p in others:
				if ctx.board.hex_distance(p.board_pos, ctx.target_unit.board_pos) <= 1:
					flanked = true
					break
			var total_dmg := amount + caster.strength + (bonus_amount if flanked else 0)
			ctx.target_unit.take_damage(maxi(0, total_dmg))
			if flanked:
				caster._spawn_floating_text("FLANK!", Color(1.0, 0.84, 0.30))
			return true

		Mode.VERDICT_PER_ALLY:
			if not ctx.has_living_target():
				return false
			var count := 0
			for p in others:
				if ctx.board.hex_distance(caster.board_pos, p.board_pos) <= range_cells:
					count += 1
			var total_dmg := amount + caster.strength + bonus_amount * count
			ctx.target_unit.take_damage(maxi(0, total_dmg))
			return true

		Mode.COND_NEAR_ALLY:
			var near := false
			for p in others:
				if ctx.board.hex_distance(caster.board_pos, p.board_pos) <= range_cells:
					near = true
					break
			if near:
				if elusive_amount > 0: caster.elusive += elusive_amount
				if shield_amount > 0: caster.add_shield(shield_amount)
				if ctx.is_local_caster() and amount > 0 and ctx.game_scene.has_method("draw_cards"):
					ctx.game_scene.draw_cards(amount)
				caster.queue_redraw()
			return true
	return false
