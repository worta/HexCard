@tool
extends Effect

class_name ExhaustCardEffect

@export var count: int = 1
@export var shield_per_card: int = 0
@export var strength_per_card: int = 0
@export var energy_per_card: int = 0
@export var draw_per_card: int = 0

func get_description() -> String:
	var txt := "Devour %d card%s from hand" % [count, "" if count == 1 else "s"]
	var rewards: Array[String] = []
	if shield_per_card > 0:
		rewards.append("+%d Shield" % shield_per_card)
	if strength_per_card > 0:
		rewards.append("+%d Strength" % strength_per_card)
	if energy_per_card > 0:
		rewards.append("+%d Energy" % energy_per_card)
	if draw_per_card > 0:
		rewards.append("Draw %d" % draw_per_card)
	if rewards.size() > 0:
		txt += " (%s each)" % ", ".join(rewards)
	return txt + "."

func apply(ctx: EffectContext) -> bool:
	if ctx.game_scene == null or not ctx.game_scene.has_method("exhaust_cards_from_hand"):
		return false
	# Hand/Energy/Draw are private to each player in co-op; only the caster modifies their own hand.
	if not ctx.is_local_caster():
		return true
	var devoured: int = int(ctx.game_scene.call("exhaust_cards_from_hand", count, ctx.card))
	if devoured <= 0:
		ctx.add_log("No card in hand to devour")
		return true # Still allow card play even if hand has nothing left to devour
	if shield_per_card > 0 and ctx.caster != null and is_instance_valid(ctx.caster):
		ctx.caster.add_shield(devoured * shield_per_card)
	if strength_per_card > 0 and ctx.caster != null and is_instance_valid(ctx.caster):
		ctx.caster.strength += devoured * strength_per_card
		ctx.caster.queue_redraw()
	if energy_per_card > 0 and ctx.game_scene.has_method("add_energy"):
		ctx.game_scene.call("add_energy", devoured * energy_per_card)
	if draw_per_card > 0 and ctx.game_scene.has_method("draw_cards"):
		ctx.game_scene.call("draw_cards", devoured * draw_per_card)
	ctx.add_log("Devoured %d card(s)" % devoured)
	return true
