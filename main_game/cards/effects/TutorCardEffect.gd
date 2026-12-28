@tool
extends Effect

class_name TutorCardEffect

enum Source { DRAW_PILE, DISCARD_PILE }
enum Filter { HIGHEST_COST, RARE_OR_FORBIDDEN, LAST_SIN }

@export_enum("Draw Pile", "Discard Pile") var source: int = Source.DISCARD_PILE
@export_enum("Highest Cost", "Rare or Forbidden", "Last Played Sin") var filter: int = Filter.HIGHEST_COST

func get_description() -> String:
	var src := "Draw Pile" if source == Source.DRAW_PILE else "Discard Pile"
	match filter:
		Filter.RARE_OR_FORBIDDEN:
			return "Search your %s for a Rare or Forbidden card and put it in your Hand." % src
		Filter.LAST_SIN:
			return "Return a card matching your last played Sin (or top card) from your %s to your Hand." % src
		_:
			return "Return the highest-cost card from your %s to your Hand." % src

func apply(ctx: EffectContext) -> bool:
	if ctx.game_scene == null or not ctx.is_local_caster():
		return true
	var pile_key := "draw_pile" if source == Source.DRAW_PILE else "discard_pile"
	var pile = ctx.game_scene.get(pile_key)
	var hand_cards = ctx.game_scene.get("current_hand")
	if not (pile is Array) or not (hand_cards is Array) or pile.is_empty():
		return false
	var chosen_idx := -1
	var best_score := -999
	var last_sins = ctx.game_scene.get("_last_card_sins")
	for i in range(pile.size()):
		var c = pile[i]
		if not (c is Card):
			continue
		var score := 0
		match filter:
			Filter.RARE_OR_FORBIDDEN:
				if c.rarity == "Forbidden": score = 30
				elif c.rarity == "Rare": score = 20
				else: score = 1
			Filter.LAST_SIN:
				score = 1
				if last_sins is Array:
					for s in c.sins:
						if s in last_sins:
							score = 20
							break
			_:
				score = c.cost * 10 + (2 if c.rarity == "Forbidden" else (1 if c.rarity == "Rare" else 0))
		if score > best_score:
			best_score = score
			chosen_idx = i
	if chosen_idx < 0:
		return false
	var picked: Card = pile[chosen_idx]
	pile.remove_at(chosen_idx)
	hand_cards.append(picked)
	var hand_node = ctx.game_scene.get("hand")
	var cur_e = ctx.game_scene.get("energy")
	if hand_node != null and hand_node.has_method("display_hand") and cur_e != null:
		hand_node.display_hand(hand_cards, int(cur_e))
	var hl = ctx.game_scene.get("hint_label")
	if hl != null:
		hl.text = "Retrieved '%s' to your Hand!" % picked.name
	if ctx.game_scene.has_method("_refresh_hud"):
		ctx.game_scene._refresh_hud()
	ctx.add_log("Tutored '%s'" % picked.name)
	return true
