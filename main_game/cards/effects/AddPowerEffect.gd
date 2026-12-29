@tool
extends Effect

class_name AddPowerEffect

enum PowerType {
	SHIELD_EACH_TURN,
	THORNS_ON_BLOCK,
	FREE_STOLEN_CARDS,
	FREE_MOVE_EACH_TURN,
	EXTRA_TURN_ON_KILL,
	BURN_ON_HIT,
	DRAW_EACH_TURN,
	HEAL_EACH_TURN,
	ENERGY_EACH_TURN,
	STRENGTH_ON_SIN_VARIETY,
}

@export_enum(
	"Shield Each Turn",
	"Return Blocked Damage",
	"Free Stolen Cards",
	"Free Move Each Turn",
	"Extra Turn On Kill",
	"Burn On Hit",
	"Draw Each Turn",
	"Heal Each Turn",
	"Energy Each Turn",
	"Strength On 3 Sins"
) var power_type: int = PowerType.SHIELD_EACH_TURN
@export var amount: int = 1
@export_enum("This Turn", "This Combat", "This Run") var duration: int = Duration.THIS_COMBAT

static func get_power_short_name(pt: int) -> String:
	match pt:
		PowerType.SHIELD_EACH_TURN: return "Shell"
		PowerType.THORNS_ON_BLOCK: return "Thorns"
		PowerType.FREE_STOLEN_CARDS: return "Larceny"
		PowerType.FREE_MOVE_EACH_TURN: return "Fleet"
		PowerType.EXTRA_TURN_ON_KILL: return "Pursuit"
		PowerType.BURN_ON_HIT: return "Brands"
		PowerType.DRAW_EACH_TURN: return "Ledger"
		PowerType.HEAL_EACH_TURN: return "Appetite"
		PowerType.ENERGY_EACH_TURN: return "Hoard"
		PowerType.STRENGTH_ON_SIN_VARIETY: return "Many Sins"
		_: return "Power"

func get_description() -> String:
	match power_type:
		PowerType.SHIELD_EACH_TURN:
			return "Power: Gain %d Shield at the start of each turn." % amount
		PowerType.THORNS_ON_BLOCK:
			return "Power: Return %sblocked damage to the attacker." % ("" if amount == 1 else "%dx " % amount)
		PowerType.FREE_STOLEN_CARDS:
			return "Power: Stolen cards cost 0 Energy and have 0 Weight."
		PowerType.FREE_MOVE_EACH_TURN:
			return "Power: Start each turn with a free Step (%d) card." % amount
		PowerType.EXTRA_TURN_ON_KILL:
			return "Power: Take another turn after killing an enemy."
		PowerType.BURN_ON_HIT:
			return "Power: Your attacks also apply %d Burn." % amount
		PowerType.DRAW_EACH_TURN:
			return "Power: Draw +%d card%s at the start of each turn." % [amount, "s" if amount != 1 else ""]
		PowerType.HEAL_EACH_TURN:
			return "Power: Heal %d HP at the start of each turn." % amount
		PowerType.ENERGY_EACH_TURN:
			return "Power: Gain +%d Energy at the start of each turn." % amount
		PowerType.STRENGTH_ON_SIN_VARIETY:
			return "Power: Playing 3 different Sins in a turn grants +%d Strength." % amount
		_:
			return "Power effect."

func apply(ctx: EffectContext) -> bool:
	if not ctx.is_local_caster():
		return true
	if ctx.game_scene == null or not ctx.game_scene.has_method("add_power"):
		return false
	ctx.game_scene.add_power(power_type, amount, duration)
	ctx.add_log("Power activated: %s (%d)" % [get_power_short_name(power_type), amount])
	return true
