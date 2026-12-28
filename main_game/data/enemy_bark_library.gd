extends RefCounted

class_name EnemyBarkLibrary

const BIG_HIT_LINES: Array[String] = [
	"That one bit.",
	"Hmph. Finally, teeth.",
	"Bold.",
	"So you do know how to strike.",
	"Wait—that actually hurt.",
	"Careful with that.",
	"Good angle. Don't repeat it.",
]

const BOSS_BIG_HIT_LINES: Array[String] = [
	"Insolent little spark.",
	"Now you have my attention.",
	"Is that all the climb taught you?",
	"Crack the stone, see what wakes.",
	"Oh, lovely.",
]

const FORBIDDEN_CARD_LINES: Array[String] = [
	"Where did you steal that?",
	"Playing with old ink, are we?",
	"Even the Choir buried that one.",
	"That word wasn't meant for you.",
]

const APOSTATE_CARD_LINES: Array[String] = [
	"Writing your own gospel?",
	"Unbound ink... I hate that.",
	"That wasn't in the ledger.",
]

const COOP_CARD_LINES: Array[String] = [
	"Relying on friends? How quaint.",
	"Two shadows, one grave.",
	"Stop coordinating.",
	"Separate them!",
]

const STEAL_CARD_LINES: Array[String] = [
	"Hey! Put that back!",
	"Thieving hands...",
	"My trick—not yours!",
]

const SIN_LINES: Dictionary = {
	Card.Sin.LUST: ["Pretty steps won't save you.", "Always dancing.", "Oh, so graceful."],
	Card.Sin.GLUTTONY: ["Hungry already?", "Save room for ash.", "Never enough, is it?"],
	Card.Sin.WRATH: ["More fire? Down here?", "Burn yourself out.", "Louder!"],
	Card.Sin.ENVY: ["Quit staring.", "You're just a cheap mirror.", "Take it, then."],
	Card.Sin.GREED: ["Counting coins in a pit?", "Everything has a toll.", "Keep your shiny trinkets."],
	Card.Sin.SLOTH: ["Why rush?", "Even the bell stopped caring.", "Heavy feet?"],
	Card.Sin.PRIDE: ["Kneel? To you?", "Another crown-chaser.", "How tall you stand."],
}

static var _last_bark_ms: int = -99999
const GLOBAL_COOLDOWN_MS: int = 5500

static func can_bark() -> bool:
	return (Time.get_ticks_msec() - _last_bark_ms) >= GLOBAL_COOLDOWN_MS

static func mark_barked() -> void:
	_last_bark_ms = Time.get_ticks_msec()

static func pick_big_hit(enemy: Unit) -> String:
	if not can_bark():
		return ""
	# ~32% chance on a big hit so it stays occasional and surprising
	if randf() > (0.45 if enemy.enemy_tier >= Unit.EnemyTier.BOSS else 0.30):
		return ""
	mark_barked()
	var pool := BOSS_BIG_HIT_LINES if enemy.enemy_tier >= Unit.EnemyTier.BOSS else BIG_HIT_LINES
	return pool[randi() % pool.size()]

static func pick_card_reaction(enemy: Unit, card: Card) -> String:
	if enemy == null or card == null or not can_bark():
		return ""
	var cid := card.get_effective_id()
	var pool: Array = []
	var chance := 0.16

	# Boss-specific occasional nods
	var lname := enemy.unit_name.to_lower()
	if "incendio" in lname and Card.Sin.WRATH in card.sins:
		pool = ["Yes... feed the furnace.", "You bring embers to a pyre?"]
		chance = 0.28
	elif "mammon" in lname and (card.exhaust or Card.Sin.GREED in card.sins):
		pool = ["Interest accrues.", "Everything you burn pays me."]
		chance = 0.30
	elif "torporus" in lname and card.weight >= 3:
		pool = ["Heavier. Good.", "Rest. Sink."]
		chance = 0.28
	elif cid == ApostateForge.CARD_ID:
		pool = APOSTATE_CARD_LINES
		chance = 0.34
	elif "Multiplayer" in card.tags:
		pool = COOP_CARD_LINES
		chance = 0.24
	elif cid == &"borrowed_allure":
		pool = STEAL_CARD_LINES
		chance = 0.45
	elif card.rarity == "Forbidden":
		pool = FORBIDDEN_CARD_LINES
		chance = 0.32
	elif card.sins.size() > 0:
		var s: int = int(card.sins[0])
		if SIN_LINES.has(s):
			pool = SIN_LINES[s]
			chance = 0.10

	if pool.is_empty() or randf() > chance:
		return ""
	mark_barked()
	return str(pool[randi() % pool.size()])

const BROKE_STEAL_LINES: Array[String] = [
	"Empty pockets? Seriously?",
	"Nothing to rob. How tragic.",
	"I risked my hinge for dust?!",
	"Go beg at the shop first.",
]

const RICH_STEAL_LINES: Array[String] = [
	"Now THAT is a heavy purse!",
	"Two hundred?! Don't mind if I do!",
	"Gold! Sweet, rattling gold!",
	"Oh, you're practically dripping Souls!",
]

static func pick_soul_steal_quip(souls_before: int) -> String:
	if souls_before < 10:
		mark_barked()
		return BROKE_STEAL_LINES[randi() % BROKE_STEAL_LINES.size()]
	elif souls_before > 200:
		mark_barked()
		return RICH_STEAL_LINES[randi() % RICH_STEAL_LINES.size()]
	return ""
