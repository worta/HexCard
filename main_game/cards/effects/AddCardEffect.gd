@tool
extends Effect

class_name AddCardEffect

enum Destination { HAND, DECK, DISCARD }

@export var card_id: StringName = &""
@export_enum("Hand", "Deck", "Discard") var destination: int = Destination.HAND
@export var count: int = 1
@export_enum("This Turn", "This Combat", "This Run") var duration: int = Duration.THIS_COMBAT

func get_destination_label() -> String:
	match destination:
		Destination.DECK:
			return "Draw Pile"
		Destination.DISCARD:
			return "Discard Pile"
		_:
			return "Hand"

func get_description() -> String:
	var label := String(card_id)
	if card_id != &"":
		var found := CardLibrary.get_card_by_id(card_id)
		if found != null and found.name != "":
			label = found.name
	if label == "":
		label = "Card"
	var dur_suffix := ""
	if duration == Duration.THIS_TURN:
		dur_suffix = " (this turn)"
	elif duration == Duration.THIS_RUN:
		dur_suffix = " (this run)"
	return "Add %d '%s' to your %s%s." % [count, label, get_destination_label(), dur_suffix]

func apply(ctx: EffectContext) -> bool:
	if card_id == &"" or count <= 0:
		return false
	if ctx.game_scene == null or not ctx.game_scene.has_method("add_card_to_pile"):
		return false
	if not ctx.is_local_caster():
		return true
	var added: int = ctx.game_scene.add_card_to_pile(card_id, destination, count, duration)
	if added > 0:
		ctx.add_log("Added %d '%s' to %s (%s)" % [added, String(card_id), get_destination_label(), Effect.get_duration_label(duration)])
		return true
	return false
