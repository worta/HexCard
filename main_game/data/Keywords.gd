@tool
extends RefCounted

class_name Keywords

# Ordered longest-first so multi-word keywords match before single-word substrings
const DEFINITIONS: Array[Dictionary] = [
	{
		"term": "Vow of Pride",
		"color": "#c896ff",
		"desc": "Shatters into heavy dead weight if a non-Pride card is permanently added to your deck.",
	},
	{
		"term": "Shattered",
		"color": "#a898a8",
		"desc": "Broken Vow of Pride: does nothing and exhausts when played.",
	},
	{
		"term": "Sin-ful",
		"color": "#5ce0b8",
		"desc": "Scales with each distinct kind of Sin played this turn.",
	},
	{
		"term": "Transfuse",
		"color": "#6ce6c0",
		"desc": "Copies or transfers your debuffs (Burn, negative Strength) to an enemy, often multiplied.",
	},
	{
		"term": "Betrayal",
		"color": "#66e0a8",
		"desc": "Forces an enemy to immediately take a turn attacking its nearest ally.",
	},
	{
		"term": "Weighted",
		"color": "#8cb4f5",
		"desc": "Increases this card's weight, slowing your next turn order.",
	},
	{
		"term": "Exhaust",
		"color": "#d8c8b0",
		"desc": "Destroyed on play; does not return to your discard pile this combat.",
	},
	{
		"term": "Burden",
		"color": "#8fa4df",
		"desc": "Heavy dead-weight card (Wt 5) that does nothing and exhausts when played.",
	},
	{
		"term": "Strength",
		"color": "#ffd25a",
		"desc": "Adds bonus damage to every attack you deal.",
	},
	{
		"term": "Shield",
		"color": "#6dd6f5",
		"desc": "Blocks incoming damage until the start of the unit's next turn.",
	},
	{
		"term": "Power",
		"color": "#e8c860",
		"desc": "Grants a lasting combat effect, then exhausts.",
	},
	{
		"term": "Steal",
		"color": "#f085cc",
		"desc": "Takes a card from an enemy's hand into yours for this combat.",
	},
	{
		"term": "Burn",
		"color": "#ff9642",
		"desc": "At turn start, deals full stacks to self and half stacks to all adjacent units, then decreases by 1.",
	},
	{
		"term": "Push",
		"color": "#f5be58",
		"desc": "Knocks the target away from you. Colliding with a wall, unit, or Cracked Pillar deals bonus damage.",
	},
	{
		"term": "Pull",
		"color": "#6cd4e8",
		"desc": "Drags the target closer to you along the hex grid.",
	},
	{
		"term": "Swap",
		"color": "#d88cf0",
		"desc": "Exchanges positions with the target unit immediately.",
	},
	{
		"term": "Sniper",
		"color": "#8ce08c",
		"desc": "Deals bonus damage for each hex of distance to the target.",
	},
	{
		"term": "Cornered",
		"color": "#f58858",
		"desc": "Deals double damage if the target stands on a board edge hex.",
	},
	{
		"term": "Range",
		"color": "#f59d78",
		"desc": "Maximum hex distance from your hero to the target.",
	},
	{
		"term": "Step",
		"color": "#7bc8f6",
		"desc": "Alternate choice: play this card as movement instead of its primary effect.",
	},
]

static func format_bbcode(plain_text: String) -> String:
	var out := plain_text
	for entry in DEFINITIONS:
		var term: String = entry["term"]
		if out.contains(term):
			var col: String = entry["color"]
			out = out.replace(term, "[i][color=%s]%s[/color][/i]" % [col, term])
	return out

static func find_in_text(plain_text: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for entry in DEFINITIONS:
		var term: String = entry["term"]
		if plain_text.contains(term):
			found.append(entry)
	return found

static func build_tooltip(plain_text: String) -> String:
	var found := find_in_text(plain_text)
	if found.is_empty():
		return ""
	var lines: Array[String] = []
	for entry in found:
		lines.append("%s: %s" % [entry["term"], entry["desc"]])
	return "\n".join(lines)
