@tool
extends RefCounted

class_name RelicLibrary

const _Relic = preload("res://main_game/data/relic.gd")

static func _r(
	id: StringName,
	r_name: String,
	desc: String,
	rarity: String = "Common",
	category: String = "General",
	glyph: String = "◆",
	col: Color = Color(0.92, 0.78, 0.36),
	is_virtue: bool = false
) -> Resource:
	var rel := _Relic.new()
	rel.id = id
	rel.name = r_name
	rel.description = desc
	rel.rarity = rarity
	rel.category = category
	rel.glyph = glyph
	rel.color = col
	rel.is_virtue = is_virtue
	return rel

static func get_all_relics() -> Array:
	return [
		# --- PRIDE / VOW OF PRIDE ---
		_r(&"mammon_statue", "Mammon Statue", "Greed cards count as Pride and never break Vow of Pride.", "Rare", "Pride", "♛", Color(0.98, 0.80, 0.25)),
		_r(&"gilded_mirror", "Gilded Mirror", "Start combat with +1 Strength if you hold no Corruption.", "Common", "Pride", "◈", Color(0.95, 0.82, 0.42)),
		_r(&"crown_unbowed", "Crown of the Unbowed", "Start combat with +1 Strength and +1 Taunt.", "Forbidden", "Pride", "♔", Color(1.0, 0.88, 0.32)),

		# --- BURN ---
		_r(&"ashen_lung", "Ashen Lung", "Burn deals 0 damage to you and full damage to adjacent units.", "Rare", "Burn", "♨", Color(1.0, 0.50, 0.16)),
		_r(&"tinderbox_ring", "Tinderbox Ring", "Start every combat by applying 1 Burn to all enemies.", "Common", "Burn", "✦", Color(1.0, 0.58, 0.20)),
		_r(&"brimstone_censer", "Brimstone Censer", "Enemies start combat with 2 Burn.", "Rare", "Burn", "☤", Color(0.95, 0.36, 0.16)),
		_r(&"phoenix_wick", "Phoenix Wick", "Start combat with +5 Shield and apply 1 Burn to the closest enemy.", "Common", "Burn", "❂", Color(1.0, 0.62, 0.24)),

		# --- THORNS ---
		_r(&"barbed_rosary", "Barbed Rosary", "Start every combat with +3 Thorns.", "Common", "Thorns", "⚶", Color(0.90, 0.56, 0.28)),
		_r(&"iron_rose", "Iron Rose", "Start every combat with +5 Thorns.", "Rare", "Thorns", "✿", Color(0.92, 0.44, 0.32)),
		_r(&"bramble_crown", "Bramble Crown", "Thorns damage dealt to attackers is doubled.", "Forbidden", "Thorns", "✹", Color(0.96, 0.34, 0.22)),

		# --- TEMP HP ---
		_r(&"bloated_chalice", "Bloated Chalice", "Start every combat with +8 Temp HP.", "Common", "Temp HP", "⛨", Color(0.42, 0.90, 0.55)),
		_r(&"fat_of_lamb", "Fat of the Lamb", "Start every combat with +14 Temp HP.", "Rare", "Temp HP", "◍", Color(0.36, 0.88, 0.52)),
		_r(&"sanguine_vat", "Sanguine Vat", "At the start of each turn, gain +4 Temp HP.", "Forbidden", "Temp HP", "◉", Color(0.50, 0.96, 0.62)),

		# --- TAUNT ---
		_r(&"brass_horn", "Brass Horn", "Start every combat with +2 Taunt and +6 Shield.", "Common", "Taunt", "⚑", Color(1.0, 0.45, 0.42)),
		_r(&"martyrs_bell", "Martyr's Bell", "While you have Taunt, gain +3 Shield at turn start.", "Rare", "Taunt", "⍾", Color(0.95, 0.52, 0.46)),

		# --- VULNERABLE ---
		_r(&"cracked_spyglass", "Cracked Spyglass", "Start combat with 1 Vulnerable on the nearest enemy.", "Common", "Vulnerable", "◎", Color(0.95, 0.34, 0.66)),
		_r(&"jagged_fang", "Jagged Fang", "Start combat with 2 Vulnerable on the highest-HP enemy.", "Rare", "Vulnerable", "⚔", Color(0.98, 0.28, 0.58)),
		_r(&"whetstone_envy", "Whetstone of Envy", "Start combat with 1 Vulnerable on all enemies.", "Forbidden", "Vulnerable", "⌖", Color(0.92, 0.30, 0.72)),

		# --- ELUSIVE & FLOW ---
		_r(&"silk_ribbon", "Silk Ribbon", "Start every combat with +1 Elusive.", "Common", "Elusive", "〰", Color(0.95, 0.46, 0.82)),
		_r(&"dancers_anklet", "Dancer's Anklet", "Start every turn with 1 Flow (as if you moved 1 hex).", "Rare", "Flow", "≫", Color(0.58, 0.82, 1.0)),
		_r(&"slippery_heel", "Slippery Heel", "Gain +1 Elusive at the start of every turn.", "Forbidden", "Elusive", "↺", Color(0.98, 0.52, 0.88)),

		# --- HAND WEIGHT & OVERWEIGHT ---
		_r(&"lead_pendulum", "Lead Pendulum", "Overweight threshold lowered by 3 (easier ×2 procs).", "Rare", "Weight", "⚖", Color(0.68, 0.62, 0.88)),
		_r(&"feather_charm", "Feather Charm", "Your Base Turn Weight is reduced by 1 (min 1).", "Rare", "Weight", "⚐", Color(0.72, 0.86, 0.96)),
		_r(&"millstone_relic", "Millstone Relic", "Start every combat with +10 Shield if hand Wt ≥ 10.", "Common", "Weight", "⬣", Color(0.62, 0.56, 0.76)),

		# --- DEVOUR / EXHAUST ---
		_r(&"silver_fork", "Silver Fork", "Whenever you devour a card from hand, heal 2 HP.", "Common", "Devour", "Ψ", Color(0.82, 0.84, 0.90)),
		_r(&"alchemists_maw", "Alchemist's Maw", "Whenever you devour a card from hand, gain +5 Shield.", "Rare", "Devour", "⏣", Color(0.45, 0.86, 0.68)),
		_r(&"ash_urn", "Ash Urn", "Whenever you devour a card from hand, deal 5 dmg to a random enemy.", "Forbidden", "Devour", "⚱", Color(0.95, 0.46, 0.24)),

		# --- SOULS & GREED ---
		_r(&"usurers_ledger", "Usurer's Ledger", "+25% Souls from combat rewards.", "Common", "Greed", "¤", Color(0.96, 0.82, 0.22)),
		_r(&"midas_coin", "Midas' Coin", "Start combat with +1 Energy on Turn 1 if you hold ≥ 40 Souls.", "Rare", "Greed", "●", Color(1.0, 0.88, 0.28)),
		_r(&"gilded_scales", "Gilded Scales", "Shop prices are reduced by 25%.", "Forbidden", "Greed", "⚖", Color(0.98, 0.84, 0.20)),

		# --- SIN-FUL & POSITIONING ---
		_r(&"prism_of_envy", "Prism of Envy", "Start combat with +1 extra draw if you have 3+ Sin types in deck.", "Rare", "Sin-ful", "△", Color(0.36, 0.88, 0.72)),
		_r(&"iron_cleats", "Iron Cleats", "You take no damage from Ember Pit hazards.", "Common", "Position", "⊥", Color(0.76, 0.72, 0.68)),

		# --- 20 GENERAL USEFUL RELICS ---
		_r(&"hourglass_ash", "Hourglass of Ash", "Conserve up to 1 unspent Energy into your next turn.", "Rare", "General", "⧖", Color(0.92, 0.78, 0.46)),
		_r(&"spark_of_dawn", "Spark of Dawn", "Gain +2 Energy on Turn 1 of every combat.", "Common", "General", "⚡", Color(1.0, 0.88, 0.34)),
		_r(&"tattered_tome", "Tattered Tome", "Draw 1 extra card on Turn 1 of every combat.", "Common", "General", "▤", Color(0.84, 0.76, 0.62)),
		_r(&"loom_of_fate", "Loom of Fate", "Each turn, draw 1 extra card and discard 1 chosen card from hand.", "Rare", "General", "⌘", Color(0.76, 0.62, 0.96)),
		_r(&"heart_of_cinder", "Heart of Cinder", "Gain +10 Max HP immediately.", "Common", "General", "♥", Color(0.92, 0.32, 0.32)),
		_r(&"crimson_vessel", "Crimson Vessel", "Heal to full HP and gain +15 Max HP immediately.", "Rare", "General", "❤", Color(0.96, 0.24, 0.28)),
		_r(&"obsidian_buckler", "Obsidian Buckler", "Start every combat with +6 Shield.", "Common", "General", "⛊", Color(0.45, 0.78, 0.96)),
		_r(&"bloody_whetstone", "Bloody Whetstone", "Start every combat with +1 Strength.", "Common", "General", "†", Color(0.92, 0.32, 0.26)),
		_r(&"merchants_ring", "Merchant's Ring", "Gain +35 Souls immediately.", "Common", "General", "○", Color(0.98, 0.82, 0.24)),
		_r(&"soul_lantern", "Soul Lantern", "Heal 5 HP after every combat victory.", "Common", "General", "◈", Color(0.42, 0.92, 0.62)),
		_r(&"iron_knuckles", "Iron Knuckles", "Start every combat with +2 Strength on Turn 1.", "Common", "General", "▪", Color(0.86, 0.62, 0.38)),
		_r(&"worn_sandals", "Worn Sandals", "Start every turn with +1 Flow.", "Common", "General", "›", Color(0.62, 0.82, 0.96)),
		_r(&"black_candle", "Black Candle", "Draw +1 extra card at the start of every turn.", "Rare", "General", "i", Color(0.74, 0.66, 0.88)),
		_r(&"stone_idol", "Stone Idol", "Start every combat with +12 Shield.", "Rare", "General", "▣", Color(0.52, 0.76, 0.92)),
		_r(&"amber_pendant", "Amber Pendant", "Start every combat with +1 Strength and +4 Shield.", "Common", "General", "◆", Color(0.98, 0.68, 0.24)),
		_r(&"bone_dice", "Bone Dice", "Slightly improves luck: +15 Souls after every combat.", "Rare", "General", "⚄", Color(0.90, 0.88, 0.80)),
		_r(&"velvet_pouch", "Velvet Pouch", "Gain +5 Max HP and +20 Souls immediately.", "Common", "General", "⬟", Color(0.88, 0.42, 0.72)),
		_r(&"gilded_armor", "Gilded Armor", "Start every combat with +18 Shield and +2 Thorns.", "Forbidden", "General", "⛨", Color(1.0, 0.86, 0.34)),
		_r(&"sunless_elixir", "Sunless Elixir", "+1 Max Energy every turn permanently.", "Forbidden", "General", "★", Color(1.0, 0.78, 0.22)),
		_r(&"executioners_coin", "Executioner's Coin", "First enemy slain each turn grants +1 Energy.", "Rare", "General", "✕", Color(0.95, 0.34, 0.28)),

		# --- UNIQUE EVENT RELICS (REWARDS & PUNISHMENTS) ---
		_r(&"brand_of_lilith", "Brand of Lilith", "Start combat with +1 Elusive and +1 Flow.", "Event", "Event", "☾", Color(0.96, 0.42, 0.78)),
		_r(&"glutton_tooth", "Glutton's Tooth", "Start every combat with +10 Temp HP.", "Event", "Event", "◈", Color(0.54, 0.88, 0.48)),
		_r(&"ember_heart", "Ember Heart", "Start combat with +1 Strength and burn the closest enemy (1).", "Event", "Event", "♥", Color(1.0, 0.44, 0.18)),
		_r(&"envy_mirror", "Cracked Mirror of Envy", "Start every combat with 1 Vulnerable on all enemies.", "Event", "Event", "◫", Color(0.36, 0.90, 0.76)),
		_r(&"midas_finger", "Midas' Finger", "Gain +45 Souls immediately; +10 Souls after every combat.", "Event", "Event", "✦", Color(1.0, 0.86, 0.22)),
		_r(&"sloth_pillow", "Pillow of Torpor", "Start every combat with +10 Shield and +2 Thorns.", "Event", "Event", "⬣", Color(0.64, 0.58, 0.88)),
		_r(&"hubris_signet", "Signet of Hubris", "Start every combat with +2 Taunt and +1 Strength.", "Event", "Event", "♛", Color(0.98, 0.80, 0.30)),
		_r(&"charred_rosary", "Charred Rosary", "Whenever you devour a card from hand, gain +4 Temp HP.", "Event", "Event", "☤", Color(0.92, 0.58, 0.32)),
		_r(&"cursed_coin", "Weeping Coin", "Start combat with +1 Energy on Turn 1, but -15% combat Souls.", "Event", "Event", "¤", Color(0.76, 0.68, 0.48)),
		_r(&"iron_shackle", "Iron Shackle", "Punishment: Shuffle 1 Burden into your draw pile each combat.", "Event", "Event", "⛨", Color(0.58, 0.54, 0.62)),
		_r(&"wretched_brand", "Wretched Brand", "Punishment: Start every combat with 1 Vulnerable.", "Event", "Event", "✕", Color(0.88, 0.30, 0.46)),
		_r(&"ash_crown", "Ashen Crown", "Gain +12 Max HP immediately and start combat with +3 Thorns.", "Event", "Event", "♔", Color(0.90, 0.74, 0.52)),
		# Playstyle-warping Forbidden relics
		_r(&"broken_pendulum", "Chronos' Broken Pendulum", "Weight 3+ cards count as Weight 0 for Turn Order; Weight 0-1 cards count as Weight 3. +1 Energy on Turn 1.", "Forbidden", "General", "⧗", Color(0.56, 0.88, 1.0)),
		_r(&"pact_third_sin", "Pact of the Third Sin", "Drafts may offer ANY Sin. Playing a card of a different Sin than your last this turn grants +2 Shield and +2 next Attack damage.", "Forbidden", "General", "❖", Color(0.88, 0.46, 0.98)),
		_r(&"gravity_anchor", "Gravity Anchor", "All cards gain +1 Range. Pushing/Pulling an enemy deals 4 dmg (8 on hazard or collision). Cannot play Movement cards.", "Forbidden", "General", "⚓", Color(0.68, 0.58, 0.96)),
	]

static func get_all_virtues() -> Array:
	return [
		_r(&"virtue_chastity", "Chastity", "All enemies start combat with +20% Max HP.", "Virtue", "Virtue", "✝", Color(0.88, 0.92, 1.0), true),
		_r(&"virtue_temperance", "Temperance", "Draw 1 fewer card on Turn 1 of each combat.", "Virtue", "Virtue", "⧗", Color(0.76, 0.88, 0.96), true),
		_r(&"virtue_charity", "Charity", "Combat Soul rewards are reduced by 30%.", "Virtue", "Virtue", "♡", Color(0.96, 0.84, 0.84), true),
		_r(&"virtue_diligence", "Diligence", "All enemies gain -1 Base Turn Weight (act faster).", "Virtue", "Virtue", "»", Color(0.92, 0.86, 0.72), true),
		_r(&"virtue_patience", "Patience", "All enemies start combat with +5 Shield.", "Virtue", "Virtue", "⛨", Color(0.74, 0.86, 0.92), true),
		_r(&"virtue_humility", "Humility", "All enemies deal +2 Attack Damage.", "Virtue", "Virtue", "▽", Color(0.94, 0.78, 0.78), true),
		# Rule-bending hex-board Virtues (ARAM-Mayhem enemy-augment inspired)
		_r(&"virtue_zeal", "Zeal", "You start combat with +3 Burn (penance of searing zeal).", "Virtue", "Virtue", "♨", Color(1.0, 0.62, 0.34), true),
		_r(&"virtue_martyrdom", "Martyrdom", "All enemies start combat with +2 Thorns.", "Virtue", "Virtue", "⚶", Color(0.92, 0.64, 0.44), true),
		_r(&"virtue_fortitude", "Fortitude", "Elites & Bosses start with +12 Temp HP and +2 Strength.", "Virtue", "Virtue", "◈", Color(0.98, 0.84, 0.56), true),
		_r(&"virtue_vigilance", "Vigilance", "All enemies gain +1 Attack Range.", "Virtue", "Virtue", "◎", Color(0.84, 0.76, 0.98), true),
		_r(&"virtue_scourge", "Scourge", "You start every combat with 1 Vulnerable.", "Virtue", "Virtue", "⚔", Color(0.96, 0.48, 0.68), true),
		_r(&"virtue_penance", "Penance", "Shuffle 2 Burdens into your draw pile every combat.", "Virtue", "Virtue", "⬣", Color(0.72, 0.68, 0.82), true),
		_r(&"virtue_austerity", "Austerity", "Your Base Turn Weight increases by +1.", "Virtue", "Virtue", "⚖", Color(0.82, 0.78, 0.66), true),
		_r(&"virtue_serenity", "Serenity", "Spawns +2 extra hazards/interactables on the hex board.", "Virtue", "Virtue", "✦", Color(0.68, 0.92, 0.84), true),
		_r(&"virtue_grace", "Grace", "The highest-HP enemy starts combat with +1 Elusive.", "Virtue", "Virtue", "〰", Color(0.96, 0.68, 0.90), true),
		_r(&"virtue_justice", "Justice", "The closest enemy starts with +1 Strength and +4 Shield.", "Virtue", "Virtue", "⌖", Color(0.92, 0.82, 0.64), true),
		_r(&"virtue_mercy", "Mercy", "All enemies start combat with +8 Shield.", "Virtue", "Virtue", "○", Color(0.82, 0.90, 0.96), true),
		_r(&"virtue_asceticism", "Asceticism", "Start every combat with -1 Energy on Turn 1.", "Virtue", "Virtue", "−", Color(0.86, 0.72, 0.76), true),
	]

static func get_relic_by_id(id: StringName) -> Resource:
	for r in get_all_relics():
		if r.id == id:
			return r
	for v in get_all_virtues():
		if v.id == id:
			return v
	return null

static func pick_random_relics(count: int, owned_ids: Array[StringName] = []) -> Array:
	var pool: Array = []
	for r in get_all_relics():
		if not (r.id in owned_ids):
			pool.append(r)
	pool.shuffle()
	var out: Array = []
	for i in range(mini(count, pool.size())):
		out.append(pool[i])
	return out

static func pick_random_virtues(count: int, owned_ids: Array[StringName] = []) -> Array:
	var pool: Array = []
	for v in get_all_virtues():
		if not (v.id in owned_ids):
			pool.append(v)
	pool.shuffle()
	var out: Array = []
	for i in range(mini(count, pool.size())):
		out.append(pool[i])
	return out

static func get_shop_price(rel: Resource, has_gilded_scales: bool = false) -> int:
	var base := 75
	if rel != null:
		match rel.rarity:
			"Rare": base = 115
			"Forbidden": base = 160
			_: base = 75
	if has_gilded_scales:
		base = int(round(float(base) * 0.75))
	return base
