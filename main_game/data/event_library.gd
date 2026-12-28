@tool
extends RefCounted

class_name EventLibrary

static func _c(label: String, reward: Dictionary, secret: bool = false, outcome_text: String = "") -> Dictionary:
	return {"label": label, "is_check": false, "reward": reward, "secret": secret, "outcome_text": outcome_text}

static func _chk(
	label: String,
	check_type: String, # "require" or "forbid"
	check_sin: int,
	success_text: String,
	success_reward: Dictionary,
	fail_text: String,
	fail_reward: Dictionary,
	auto_sin: int = -1,
	auto_text: String = ""
) -> Dictionary:
	return {
		"label": label,
		"is_check": true,
		"check_type": check_type,
		"check_sin": check_sin,
		"success_text": success_text,
		"success_reward": success_reward,
		"fail_text": fail_text,
		"fail_reward": fail_reward,
		"auto_sin": auto_sin,
		"auto_text": auto_text,
	}

static func _ev(id: StringName, title: String, act: int, text: String, choices: Array) -> Dictionary:
	return {
		"id": id,
		"title": title,
		"act": act, # 0 = any act, 1..7 = act-specific
		"text": text,
		"choices": choices,
	}

static func get_all_events() -> Array:
	return [
		# ================================================================
		# 7 SIN PACT EVENTS (Unlock a new Sin for drafts, or minor boon)
		# ================================================================
		_ev(&"pact_lust", "The Velvet Thread", 0,
			"A crimson ribbon drifts down from a ceiling you cannot see, humming with half-remembered vows. It offers to tie your fate to the Choir of Lust—if you still have room for another hunger.",
			[
				_c("Bind the Velvet Thread (Unlock Lust drafts, or +15 Souls & +6 HP)", {"unlock_sin": Card.Sin.LUST, "set_flag": "velvet_bound"}),
				_c("Leave it hanging (+8 HP)", {"hp": 8}),
			]),
		_ev(&"pact_gluttony", "The Open Chalice", 0,
			"A heavy pewter cup waits on a stone plinth, still warm though no fire burns nearby. Some earlier pilgrim scratched 'MORE' inside the rim until the metal thinned.",
			[
				_c("Drink from the chalice (Unlock Gluttony drafts, or +15 Souls & +6 HP)", {"unlock_sin": Card.Sin.GLUTTONY, "set_flag": "chalice_drunk"}),
				_c("Turn it upside down (+10 Souls)", {"souls": 10}),
			]),
		_ev(&"pact_wrath", "The Uncooled Brand", 0,
			"Seven iron pokers stand upright in ash; six have gone dark, but the one etched with flames still breathes heat. It waits for someone willing to keep the climb burning.",
			[
				_c("Grip the brand (Unlock Wrath drafts, or +15 Souls & +6 HP)", {"unlock_sin": Card.Sin.WRATH, "set_flag": "brand_held"}),
				_c("Step around the ash (+8 HP)", {"hp": 8}),
			]),
		_ev(&"pact_envy", "The Borrowed Glass", 0,
			"A hand mirror rests face-up in the dust. It refuses to show your face—instead it shows the version of you that already reached the Seventh Gate and broke it open.",
			[
				_c("Keep the mirror (Unlock Envy drafts, or +15 Souls & +6 HP)", {"unlock_sin": Card.Sin.ENVY, "set_flag": "mirror_kept"}),
				_c("Leave it face-down (+10 Souls)", {"souls": 10}),
			]),
		_ev(&"pact_greed", "The Seventh Coin", 0,
			"A single coin spins endlessly on a cracked tile, refusing to fall. One side bears a crown; the other bears a key with no teeth.",
			[
				_c("Pocket the coin (Unlock Greed drafts, or +15 Souls & +6 HP)", {"unlock_sin": Card.Sin.GREED, "set_flag": "coin_taken"}),
				_c("Watch it spin and pass (+10 Souls)", {"souls": 10}),
			]),
		_ev(&"pact_sloth", "The Stopped Bell", 0,
			"A bronze bell hangs motionless in the archway, muffled in grey moss. Yet if you press an ear to it, you can hear the echo of a strike that hasn't happened yet.",
			[
				_c("Take a moss-wrapped clapper (Unlock Sloth drafts, or +15 Souls & +6 HP)", {"unlock_sin": Card.Sin.SLOTH, "set_flag": "bell_taken"}),
				_c("Rest briefly beneath it (+10 HP)", {"hp": 10}),
			]),
		_ev(&"pact_pride", "The Empty Pedestal", 0,
			"A marble plinth rises at the center of the chamber, its plaque scratched clean. Whoever stood here was cast down—not for weakness, the dust whispers, but for getting too close to the truth.",
			[
				_c("Sign your name on the plinth (Unlock Pride drafts, or +15 Souls & +6 HP)", {"unlock_sin": Card.Sin.PRIDE, "set_flag": "plinth_signed"}),
				_c("Bow and walk past (+8 HP)", {"hp": 8}),
			]),
		# ================================================================
		# ACT 1: LUST (3 act-specific)
		# ================================================================
		_ev(&"lust_silk_gallery", "The Silk Gallery", 1,
			"Velvet curtains ripple without wind. Behind every veil stands a figure wearing the face of someone you left behind—and stitched along the hem is a broken verse from the Choir that fell before Hell had a name.",
			[
				_chk("Yield to the embrace", "require", Card.Sin.LUST,
					"You dance straight through the illusion and steal its silk.", {"relic_id": &"brand_of_lilith", "corruption": 1},
					"The figure dissolves into embers that sting your skin.", {"hp": -8, "corruption": 1},
					Card.Sin.LUST, "The curtain parts like an old lover recognizing your step. No veil dares hold you."),
				_chk("Turn your gaze away", "forbid", Card.Sin.LUST,
					"Your resolve stays cool; a hidden purse drops at your feet.", {"souls": 35, "hp": 6},
					"Your eyes linger a breath too long and the curtains lash out.", {"hp": -6}),
				_c("Slip past without a word (+10 Souls)", {"souls": 10}),
			]),
		_ev(&"lust_perfumed_well", "The Perfumed Well", 1,
			"Black mirror-water shimmers beneath pink steam. A whisper insists the well remembers every touch you ever craved—and will sell you one back for blood.",
			[
				_c("Drink deeply from the black mirror-water", {"hp": 18, "corruption": 1}, true, "Warmth floods your ribs like stolen wine—and leaves a faint violet stain behind your eyes."),
				_chk("Bottle the scent", "require", Card.Sin.GREED,
					"You seal the vapor inside a vial worth a small fortune.", {"souls": 45, "add_sin_card": Card.Sin.LUST},
					"The glass cracks and stains your palm with bitter soot.", {"hp": -7, "add_card_id": &"burden"}),
				_c("Leave an offering of 15 Souls", {"souls": -15, "random_relic": true, "set_flag": "well_offered"}, true, "The well ripples once, then pushes a forgotten relic up onto the wet stone."),
			]),
		_ev(&"lust_weeping_masque", "The Weeping Masque", 1,
			"A porcelain mask sits on an altar, wet with warm tears. Putting it on promises grace in every step—if you can bear to wear another's longing.",
			[
				_c("Don the Weeping Masque", {"add_card_id": &"ev_weeping_masque", "corruption": 1, "set_flag": "masque_worn"}, true, "Porcelain cools against your skin. For a heartbeat, you remember dancing in a hall that burned centuries ago."),
				_chk("Shatter the porcelain", "require", Card.Sin.WRATH,
					"Inside the shards gleams a clean handful of Souls.", {"souls": 30, "remove_basic": true},
					"The mask laughs and burns its outline into your cheek.", {"hp": -9, "relic_id": &"wretched_brand"}),
				_c("Pass by quietly (+8 HP)", {"hp": 8}),
			]),

		# ================================================================
		# ACT 2: GLUTTONY (3 act-specific)
		# ================================================================
		_ev(&"gluttony_endless_table", "The Endless Banquet", 2,
			"A mile-long oak table groans under steaming roasts, golden pies, and dark wine. Every guest has already collapsed—yet at the head sits an empty throne set for someone who never stopped climbing.",
			[
				_c("Feast at the empty throne", {"heal_full": true, "corruption": 1, "add_card_id": &"burden"}, true, "Every bite mends your wounds—yet your pack grows strangely heavier as you rise from the table."),
				_chk("Pry a tooth from the roast", "require", Card.Sin.GLUTTONY,
					"A relic of endless appetite answers your hunger.", {"relic_id": &"glutton_tooth", "corruption": 1},
					"The gravy boils over your knuckles.", {"hp": -10},
					Card.Sin.GLUTTONY, "Your appetite outmatches the banquet itself. The relic slips calmly into your palm."),
				_c("Fast and meditate (Remove a basic card)", {"remove_basic": true}),
			]),
		_ev(&"gluttony_maw_bridge", "Bridge of the Maw", 2,
			"The path crosses a giant ribcage suspended over simmering broth. Something thick and warm sloshes below, demanding a toll of flesh or trash.",
			[
				_chk("Cross lightly", "forbid", Card.Sin.GLUTTONY,
					"You skim the ribs without sinking an inch.", {"souls": 30, "hp": 6},
					"A rib snaps and scalding steam erupts.", {"hp": -10}),
				_c("Feed the pit a memory (-1 basic card, +15 Souls)", {"remove_basic": true, "souls": 15, "set_flag": "maw_fed"}),
				_c("Skim the simmering broth", {"max_hp": 12, "hp": -8}, true, "The broth scalds your throat raw, then hardens your bones like tempered clay."),
			]),
		_ev(&"gluttony_baker_imp", "The Baker of Ash", 2,
			"A soot-caked imp waves a wooden peel heavy with pulsing loaves. 'Fresh from the marrow!' he grins. 'One bite makes the stomach iron—or stops it.'",
			[
				_c("Buy a loaf (-20 Souls, +10 Max HP, +10 HP)", {"souls": -20, "max_hp": 10, "hp": 10, "set_flag": "baker_helped"}),
				_chk("Trade a Gluttony secret", "require", Card.Sin.GLUTTONY,
					"Delighted, the baker slips you his rarest loaf.", {"add_card_id": &"ev_ash_loaf", "souls": 15},
					"He snorts and hurls a cinder loaf at your chest.", {"hp": -8}),
				_c("Decline politely (+10 Souls)", {"souls": 10}),
			]),

		# ================================================================
		# ACT 3: WRATH (3 act-specific)
		# ================================================================
		_ev(&"wrath_dueling_pit", "The Dueling Pit", 3,
			"A ring of roaring specters parts before a horned champion pounding a notched blade. 'One taunt, one blow!' he bellows. 'Or walk away a coward!'",
			[
				_chk("Do not let him provoke you", "forbid", Card.Sin.WRATH,
					"The crowd falls silent in awe of your cold nerve. They toss coins.", {"souls": 40, "remove_basic": true},
					"You snap back—and eat a brutal backhand before retreating.", {"hp": -12, "strength": 1}),
				_c("Answer with steel", {"hp": -10, "strength": 1, "set_flag": "pit_answered"}, true, "You trade a brutal blow with the champion. Your ribs ache, yet your swing will never feel light again."),
				_c("Claim the Ember Heart from the coals", {"hp": -12, "corruption": 2, "relic_id": &"ember_heart"}, true, "Searing iron sinks into your chest and beats in rhythm with the pit."),
			]),
		_ev(&"wrath_weeping_anvil", "The Weeping Anvil", 3,
			"An anvil glows cherry-red in the middle of a cracked hall. Carved into its side are seven tally marks—six crossed out in soot, one still bleeding white light.",
			[
				_chk("Temper your rage", "require", Card.Sin.WRATH,
					"The metal sings for you and yields a blade of Tempered Slag.", {"add_card_id": &"ev_tempered_slag", "strength": 1},
					"Your grip falters; sparks bite deep.", {"hp": -10},
					Card.Sin.WRATH, "The iron already knows the heat of your pulse. It folds itself eagerly into your hand."),
				_c("Quench the anvil (+10 HP, +10 Souls)", {"hp": 10, "souls": 10}),
				_c("Claim the slag (-15 Souls, +1 random Relic)", {"souls": -15, "random_relic": true}),
			]),
		_ev(&"wrath_ash_duel", "Echo of a Murder", 3,
			"Two burning silhouettes lock swords on a loop, screaming the same vow forever. Every swing shakes loose a flake of gold.",
			[
				_c("Reach between the locked blades", {"hp": -8, "souls": 40}, true, "White-hot steel grazes your forearm, but your fist comes back heavy with spilled gold."),
				_chk("Stay calm and time the gap", "forbid", Card.Sin.WRATH,
					"You pluck the gold cleanly without a scratch.", {"souls": 45},
					"You lunge too early and catch a scorching riposte.", {"hp": -11}),
				_c("Absorb their undying fury", {"add_card_id": &"ev_echo_murder", "corruption": 1}, true, "The duelists shatter into cinders that coil into your deck as a whispered blade."),
			]),

		# ================================================================
		# ACT 4: ENVY (3 act-specific)
		# ================================================================
		_ev(&"envy_hall_mirrors", "Hall of Crooked Mirrors", 4,
			"Every reflection looks taller, wealthier, and better-armed than you. One of them grins, taps the glass, and holds out its own mirror-shard.",
			[
				_chk("Steal its reflection", "require", Card.Sin.ENVY,
					"The shard peels off cleanly into your palm.", {"relic_id": &"envy_mirror", "corruption": 1},
					"The glass bites back and shatters in your eyes.", {"hp": -9, "relic_id": &"wretched_brand"}),
				_c("Trade a basic card (+1 Envy card)", {"remove_basic": true, "add_sin_card": Card.Sin.ENVY}),
				_c("Smash the frame (+25 Souls, +1 Corruption)", {"souls": 25, "corruption": 1}),
			]),
		_ev(&"envy_covetous_beggar", "The Covetous Beggar", 4,
			"A trembling shade stares hungrily at your pack. 'Give me just a sliver of what you carry,' he pleads, 'and I'll tell you what your rivals hide.'",
			[
				_c("Share 20 Souls with the trembling shade", {"souls": -20, "random_relic": true}, true, "He swallows the coins whole and coughs up a wrapped relic before dissolving into mist."),
				_chk("Spot the lie in his eyes", "require", Card.Sin.ENVY,
					"You catch his hidden pouch before he blinks.", {"souls": 40, "add_sin_card": Card.Sin.ENVY},
					"He curses your luck and vanishes with a sneer.", {"corruption": 1, "souls": -10}),
				_c("Ignore him (+10 HP)", {"hp": 10}),
			]),
		_ev(&"envy_twin_urns", "The Twin Urns", 4,
			"Two brass urns stand side by side—one overflowing with silver ash, the other locked behind emerald chains that hum with resentment.",
			[
				_chk("Resist coveting the locked urn", "forbid", Card.Sin.ENVY,
					"The silver urn blesses your restraint.", {"souls": 30, "hp": 12},
					"Your fingers drift to the chains and freeze to the bone.", {"hp": -9, "add_card_id": &"burden"}),
				_c("Force the emerald lock", {"hp": -10, "random_relic": true}, true, "The frost-cold chains slice your palms before snapping open to reveal a hidden relic."),
				_c("Take the silver ash (+20 Souls)", {"souls": 20}),
			]),

		# ================================================================
		# ACT 5: GREED (3 act-specific)
		# ================================================================
		_ev(&"greed_gilded_fountain", "The Gilded Fountain", 5,
			"Molten gold pours silently over black marble statues of kneeling kings. A single coin sits balanced on the rim, warm enough to blister.",
			[
				_chk("Pluck the rim coin", "require", Card.Sin.GREED,
					"Your fingers know the weight of gold; you take Midas' Finger.", {"relic_id": &"midas_finger", "corruption": 1},
					"The gold cools around your knuckles like a shackle.", {"hp": -8, "relic_id": &"iron_shackle"}),
				_c("Toss 15 Souls into the molten fountain", {"souls": -15, "max_hp": 12}, true, "The golden stream chimes once; molten warmth knits your frame stronger than before."),
				_c("Scoop cooled nuggets (+35 Souls, +1 Corruption)", {"souls": 35, "corruption": 1}),
			]),
		_ev(&"greed_auction_house", "The Midnight Auction", 5,
			"A blind auctioneer slams a bone gavel. 'Lot nine: a relic from the Seventh Gate! Bidding opens in Souls—or in your own weight!'",
			[
				_c("Bid 35 Souls (+1 random Relic)", {"souls": -35, "random_relic": true}),
				_c("Bid your own weight", {"relic_id": &"cursed_coin", "add_card_id": &"burden"}, true, "The gavel falls! A cold weeping coin drops into your palm—alongside a heavy leaden debt."),
				_chk("Bluff the crowd", "forbid", Card.Sin.SLOTH,
					"Your sharp bid scares the room silent; you win cheap.", {"souls": 25, "add_sin_card": Card.Sin.GREED},
					"Someone calls your bluff and the bailiff collects.", {"souls": -15, "hp": -6}),
			]),
		_ev(&"greed_locked_vault", "The Usurer's Vault", 5,
			"A wall of iron safe-boxes hums softly. Only one door hangs ajar, glowing faintly behind a curtain of dust.",
			[
				_c("Empty the ajar box (+40 Souls, +1 Corruption)", {"souls": 40, "corruption": 1}),
				_chk("Refuse the bait", "forbid", Card.Sin.GREED,
					"A cleaner reward waits tucked behind the hinge.", {"remove_basic": true, "hp": 12},
					"You grab anyway and trigger a spring-loaded spike.", {"hp": -11}),
				_c("Pawn a basic card (-1 basic card, +30 Souls)", {"remove_basic": true, "souls": 30}),
			]),

		# ================================================================
		# ACT 6: SLOTH (3 act-specific)
		# ================================================================
		_ev(&"sloth_stone_bed", "The Stone Featherbed", 6,
			"A slab of obsidian looks impossibly soft under thick grey fog. Every muscle begs you to lie down for just five minutes.",
			[
				_c("Rest deeply (Heal to full, +1 Burden)", {"heal_full": true, "add_card_id": &"burden"}),
				_chk("Steal the pillow instead", "require", Card.Sin.SLOTH,
					"The fog curls obediently into a protective charm.", {"relic_id": &"sloth_pillow"},
					"The bed pulls you under and leaves a chill in your chest.", {"hp": -9, "add_card_id": &"burden"}),
				_c("Keep walking (+15 Souls)", {"souls": 15}),
			]),
		_ev(&"sloth_ticking_clock", "The Halted Clocktower", 6,
			"A massive pendulum hangs frozen in mid-air. Dust motes float sideways. You feel your own eyelids drooping toward the stone.",
			[
				_chk("Stay awake and push onward", "forbid", Card.Sin.SLOTH,
					"The clock ticks once in your favor—time grants clarity.", {"remove_basic": true, "souls": 25},
					"You doze off and wake lighter in the purse.", {"souls": -15, "hp": 5}),
				_c("Unwind the spring (+1 Sloth card, +10 HP)", {"add_sin_card": Card.Sin.SLOTH, "hp": 10}),
				_c("Shatter the pendulum (-8 HP, +1 random Relic)", {"hp": -8, "random_relic": true}),
			]),
		_ev(&"sloth_mist_ferry", "The Mist Ferry", 6,
			"A hooded ferryman sleeps upright at his oar. The skiff rocks gently, offering free passage—if you don't mind carrying his anchor.",
			[
				_c("Carry the anchor (+1 Iron Shackle, +1 random Relic)", {"relic_id": &"iron_shackle", "random_relic": true}),
				_c("Row across yourself (-6 HP, +30 Souls)", {"hp": -6, "souls": 30}),
				_c("Wait on the shore (+12 HP)", {"hp": 12}),
			]),

		# ================================================================
		# ACT 7: PRIDE (3 act-specific)
		# ================================================================
		_ev(&"pride_broken_throne", "The Broken Throne", 7,
			"A half-crushed throne of white marble stands at the center of the staircase. Someone etched 'ONLY ONE' into the armrest.",
			[
				_chk("Claim the seat", "require", Card.Sin.PRIDE,
					"The marble warms beneath you and bestows Hubris' signet.", {"relic_id": &"hubris_signet", "corruption": 1},
					"The stone rejects you with a thunderous crack.", {"hp": -12}),
				_c("Bow slightly and pass (+15 HP, +20 Souls)", {"hp": 15, "souls": 20}),
				_c("Melt the crown inlay (+40 Souls, +1 Corruption)", {"souls": 40, "corruption": 1}),
			]),
		_ev(&"pride_statue_self", "Statue of Your Name", 7,
			"A colossal bronze statue depicts you—taller, unscarred, crowned in light. A plaque waits for you to sign or deface it.",
			[
				_chk("Stay humble", "forbid", Card.Sin.PRIDE,
					"The statue lowers its head and blesses your ascent.", {"heal_full": true, "remove_basic": true},
					"Your hand signs itself in gold; pride takes its toll.", {"corruption": 2, "strength": 1}),
				_c("Sign your name (+1 Strength, +1 Corruption)", {"strength": 1, "corruption": 1}),
				_c("Claim the Ashen Crown (-10 HP, +Ashen Crown)", {"hp": -10, "relic_id": &"ash_crown"}),
			]),
		_ev(&"pride_angel_gate", "The Fallen Banner", 7,
			"A tattered ivory banner still flutters above the obsidian arch. Faint hymns drift from behind it, sharp as needles.",
			[
				_c("Salute the banner (+10 Max HP, +10 HP)", {"max_hp": 10, "hp": 10}),
				_c("Tear it down (+1 Pride card, +1 Corruption)", {"add_sin_card": Card.Sin.PRIDE, "corruption": 1}),
				_c("Leave a coin on the altar (-20 Souls, +1 random Relic)", {"souls": -20, "random_relic": true}),
			]),

		# ================================================================
		# 29 GENERAL HELL EVENTS (ANY ACT)
		# ================================================================
		_ev(&"gen_whispering_well", "The Whispering Well", 0,
			"Voices rise from a crack in the flagstones, reciting secrets about your next enemy. Each truth tastes faintly of copper.",
			[
				_c("Listen closely (+25 Souls, +1 Corruption)", {"souls": 25, "corruption": 1}),
				_chk("Filter out the wrathful voices", "forbid", Card.Sin.WRATH,
					"A cool calm settles over your mind and mends your wounds.", {"hp": 14, "souls": 15},
					"One voice shrieks directly into your ear.", {"hp": -8}),
				_c("Plug the crack with wax (+8 HP)", {"hp": 8}),
			]),
		_ev(&"gen_bone_peddler", "The Bone Peddler", 0,
			"A stooped skeleton rattles a tray of charms, teeth, and blackened rings. 'No bargaining! Just flesh, Souls, or courage!'",
			[
				_c("Trade 30 Souls for a Relic", {"souls": -30, "random_relic": true}),
				_c("Trade 10 HP for 35 Souls", {"hp": -10, "souls": 35}),
				_c("Walk away (+5 Souls)", {"souls": 5}),
			]),
		_ev(&"gen_charred_chapel", "The Charred Chapel", 0,
			"Only the pews and a smoking rosary survived the fire. Warm embers still pulse inside the wooden beads.",
			[
				_chk("Pray through the smoke", "forbid", Card.Sin.WRATH,
					"The beads cool into a protective Charred Rosary.", {"relic_id": &"charred_rosary"},
					"The wood flares red-hot against your palms.", {"hp": -9}),
				_c("Rest on a pew (+14 HP)", {"hp": 14}),
				_c("Collect the donation box (+25 Souls, +1 Corruption)", {"souls": 25, "corruption": 1}),
			]),
		_ev(&"gen_lost_ledger", "The Lost Ledger", 0,
			"A leather-bound book lies open, listing every soul who passed this hall. Your own name is written in wet ink.",
			[
				_c("Erase your name (Remove a basic card, +1 Corruption)", {"remove_basic": true, "corruption": 1}),
				_chk("Audit the margins", "require", Card.Sin.GREED,
					"You uncover hidden coin folded between the pages.", {"souls": 45},
					"The ink bites your fingertips like frost.", {"hp": -7}),
				_c("Close the ledger (+10 Souls)", {"souls": 10}),
			]),
		_ev(&"gen_obsidian_obelisk", "The Obsidian Obelisk", 0,
			"A razor-thin pillar hums at the center of a circle of ash. Touching it makes your teeth vibrate.",
			[
				_c("Press your palm to it (-8 HP, +1 Strength)", {"hp": -8, "strength": 1}),
				_chk("Study the runes calmly", "forbid", Card.Sin.LUST,
					"A quiet pattern reveals itself—you strip a weak habit from your deck.", {"remove_basic": true},
					"A jolt knocks you backward onto the stones.", {"hp": -9}),
				_c("Step around the circle (+8 HP)", {"hp": 8}),
			]),
		_ev(&"gen_hanging_cage", "The Hanging Cage", 0,
			"A ragged prisoner sways overhead, clutching a shiny coin pouch. 'Cut the rope and we split it—swear!'",
			[
				_c("Cut the rope (+25 Souls, +10 HP)", {"souls": 25, "hp": 10}),
				_chk("Take the whole pouch", "require", Card.Sin.GREED,
					"You snatch it cleanly before he drops.", {"souls": 50, "corruption": 1},
					"He kicks you on the way down and flees.", {"hp": -9}),
				_c("Leave him hanging (+1 Corruption, +15 Souls)", {"corruption": 1, "souls": 15}),
			]),
		_ev(&"gen_cracked_hourglass", "The Cracked Hourglass", 0,
			"Sand runs upward inside a tall brass glass. Watching it makes yesterday's bruises feel strangely distant.",
			[
				_c("Breathe the pale sand (+16 HP)", {"hp": 16}),
				_c("Pocket the brass frame (+1 random Relic, +1 Burden)", {"random_relic": true, "add_card_id": &"burden"}),
				_c("Flip it over (Remove a basic card)", {"remove_basic": true}),
			]),
		_ev(&"gen_blind_scribe", "The Blind Scribe", 0,
			"A monk without eyes copies burning scrolls by smell. 'Let me rewrite one line of your story,' he murmurs.",
			[
				_c("Let him trim your past (Remove a basic card)", {"remove_basic": true}),
				_c("Ask for a forbidden page (+1 Envy card, +1 Corruption)", {"add_sin_card": Card.Sin.ENVY, "corruption": 1}),
				_c("Offer him 15 Souls (+12 Max HP)", {"souls": -15, "max_hp": 12}),
			]),
		_ev(&"gen_blood_altar", "The Salt & Blood Altar", 0,
			"A stone basin holds a shallow film of red water. Inscribed along the lip: 'WHAT YOU SPILL, YOU KEEP.'",
			[
				_c("Spill blood (-12 HP, +1 random Relic)", {"hp": -12, "random_relic": true}),
				_c("Wash your hands (+12 HP)", {"hp": 12}),
				_chk("Resist the urge to drink", "forbid", Card.Sin.GLUTTONY,
					"The basin clears to pure water and restores your strength.", {"hp": 18, "souls": 15},
					"You sip anyway and choke on bitter salt.", {"hp": -8, "corruption": 1}),
			]),
		_ev(&"gen_caged_lantern", "The Caged Lantern", 0,
			"A moth the size of a fist beats frantically against amber glass. Every wingbeat throws golden sparks.",
			[
				_c("Free the moth (+15 HP, +10 Souls)", {"hp": 15, "souls": 10}),
				_c("Crush the lantern (+35 Souls, +1 Corruption)", {"souls": 35, "corruption": 1}),
				_chk("Catch its dust", "require", Card.Sin.LUST,
					"The dust clings to your coat like silk.", {"relic_id": &"brand_of_lilith"},
					"The sparks singe your eyebrows.", {"hp": -6}),
			]),
		_ev(&"gen_weeping_coin_pile", "Fountain of Weeping Coins", 0,
			"A pile of dull coins sobs softly in the dark. Each coin begs not to be spent.",
			[
				_c("Pocket the Weeping Coin (+Weeping Coin, +25 Souls)", {"relic_id": &"cursed_coin", "souls": 25}),
				_c("Walk away quietly (+10 HP)", {"hp": 10}),
				_chk("Count every coin without greed", "forbid", Card.Sin.GREED,
					"One silent silver coin slides into your palm gratefully.", {"souls": 30},
					"They scream and blister your fingers.", {"hp": -8}),
			]),
		_ev(&"gen_dice_demon", "The Dice Demon", 0,
			"A grinning imp rolls bone dice on a gravestone. 'Beat your own deck! One draw, high stakes!'",
			[
				_chk("Bet on Wrath", "require", Card.Sin.WRATH,
					"Red fire flares! The imp pays out handsomely.", {"souls": 45, "strength": 1},
					"Wrong omen! The imp laughs and clips your wallet.", {"souls": -20, "hp": -6}),
				_chk("Bet on Sloth", "require", Card.Sin.SLOTH,
					"Heavy luck smiles on you—take a free relic!", {"random_relic": true},
					"The dice roll away and leave you bruised.", {"hp": -8}),
				_c("Decline the wager (+8 Souls)", {"souls": 8}),
			]),
		_ev(&"gen_rust_fountain", "The Rust Fountain", 0,
			"Orange water trickles from the jaws of an iron hound. It smells sharp and metallic, like forged knives.",
			[
				_c("Drink the iron water (-6 HP, +1 Strength)", {"hp": -6, "strength": 1}),
				_c("Rinse your boots (+10 HP, +10 Souls)", {"hp": 10, "souls": 10}),
				_c("Leave a coin (-10 Souls, +8 Max HP)", {"souls": -10, "max_hp": 8}),
			]),
		_ev(&"gen_abandoned_camp", "An Abandoned Camp", 0,
			"A campfire still glows weakly beside a torn cloak and a half-eaten heel of bread. Whoever sat here left in a hurry.",
			[
				_c("Warm yourself (+18 HP)", {"hp": 18}),
				_c("Search the pack (+25 Souls, +1 Burden)", {"souls": 25, "add_card_id": &"burden"}),
				_chk("Read their discarded notes", "forbid", Card.Sin.PRIDE,
					"Their warnings save you a step and sharpen your deck.", {"remove_basic": true, "souls": 15},
					"You dismiss their scribbles—and step in a cold snare.", {"hp": -8}),
			]),
		_ev(&"gen_black_mirror", "The Black Mirror", 0,
			"No frame, no reflection—only an oily darkness that seems to lean outward whenever you blink.",
			[
				_c("Reach inside (-10 HP, +1 random Relic)", {"hp": -10, "random_relic": true}),
				_chk("Glare back with Envy", "require", Card.Sin.ENVY,
					"It flinches and spits out a stolen Envy card.", {"add_sin_card": Card.Sin.ENVY, "souls": 20},
					"It marks your skin with a cruel sigil.", {"relic_id": &"wretched_brand"}),
				_c("Turn it face-down (+10 HP)", {"hp": 10}),
			]),
		_ev(&"gen_tattered_banner", "The Forgotten Banner", 0,
			"Faded heraldry hangs across a collapsed archway. A rusted sword leans against the pole.",
			[
				_c("Take the sword hilt (+1 Wrath card)", {"add_sin_card": Card.Sin.WRATH}),
				_c("Bandage your wounds with cloth (+15 HP)", {"hp": 15}),
				_c("Loot the bronze finials (+25 Souls)", {"souls": 25}),
			]),
		_ev(&"gen_silent_bell", "The Silent Bell", 0,
			"A cracked chapel bell hangs inches above the ground, humming softly without moving.",
			[
				_c("Ring it softly (+12 HP, +10 Souls)", {"hp": 12, "souls": 10}),
				_c("Strike it hard (-8 HP, +1 Pride card)", {"hp": -8, "add_sin_card": Card.Sin.PRIDE}),
				_chk("Listen without touching", "forbid", Card.Sin.WRATH,
					"The hum steadies your pulse and strengthens your core.", {"max_hp": 10, "hp": 10},
					"Your impatience draws a shrill crack.", {"hp": -7}),
			]),
		_ev(&"gen_stone_hand", "The Outstretched Hand", 0,
			"A gigantic stone hand bursts through the floor, palm open and lined with thin gold veins.",
			[
				_c("Place a coin on it (-20 Souls, +1 random Relic)", {"souls": -20, "random_relic": true}),
				_c("Chisel off the gold (+30 Souls, +1 Corruption)", {"souls": 30, "corruption": 1}),
				_c("Rest in its shadow (+12 HP)", {"hp": 12}),
			]),
		_ev(&"gen_ash_garden", "The Garden of Ash", 0,
			"Grey roses bloom in perfect silence, shedding pale flakes whenever the air stirs.",
			[
				_c("Pick a rose (+1 Lust card)", {"add_sin_card": Card.Sin.LUST}),
				_c("Breathe the quiet air (+14 HP, Remove a basic card)", {"hp": 14, "remove_basic": true}),
				_c("Burn the garden (+20 Souls, +1 Corruption)", {"souls": 20, "corruption": 1}),
			]),
		_ev(&"gen_broken_scales", "The Broken Scales", 0,
			"Brass balance pans hang askew from the ceiling. One pan holds a feather; the other, a dull lead weight.",
			[
				_chk("Keep your mind light", "forbid", Card.Sin.SLOTH,
					"The feather lifts you—your step feels cleaner.", {"remove_basic": true, "souls": 20},
					"The lead pan crashes down across your boot.", {"hp": -9}),
				_c("Take the lead weight (+1 Sloth card, +10 Max HP)", {"add_sin_card": Card.Sin.SLOTH, "max_hp": 10}),
				_c("Melt the brass (+25 Souls)", {"souls": 25}),
			]),
		_ev(&"gen_debt_collector", "The Ferryman's Clerk", 0,
			"A tall figure in wet black robes taps an iron quill against a clipboard. 'Your toll is slightly overdue.'",
			[
				_c("Pay in Souls (-25 Souls)", {"souls": -25}),
				_c("Take on a Burden (+20 Souls, +1 Burden)", {"souls": 20, "add_card_id": &"burden"}),
				_chk("Bribe him with Greed", "require", Card.Sin.GREED,
					"He grins, stamps PAID, and slips you a Greed card.", {"add_sin_card": Card.Sin.GREED, "souls": 15},
					"He scowls and brands you for late fees.", {"hp": -8, "relic_id": &"wretched_brand"}),
			]),
		_ev(&"gen_crimson_pool", "The Crimson Pool", 0,
			"Warm dark water steams lazily in a stone basin. Floating petals trace slow spirals around the center.",
			[
				_c("Bathe briefly (+20 HP)", {"hp": 20}),
				_c("Bottle the essence (+1 Gluttony card)", {"add_sin_card": Card.Sin.GLUTTONY}),
				_c("Search the drain (-8 HP, +35 Souls)", {"hp": -8, "souls": 35}),
			]),
		_ev(&"gen_sunken_shrine", "The Sunken Shrine", 0,
			"A miniature altar leans half-buried in black gravel. Three small candles still burn upright.",
			[
				_c("Blow out a candle (+15 Souls)", {"souls": 15}),
				_c("Relight the cold wick (+10 Max HP, -6 HP)", {"max_hp": 10, "hp": -6}),
				_c("Offer a prayer (Remove a basic card)", {"remove_basic": true}),
			]),
		_ev(&"gen_spiteful_crow", "The Spiteful Crow", 0,
			"A glossy black bird drops a silver ring beside your foot, then caws impatiently.",
			[
				_c("Trade 15 Souls for its shiny trinket", {"souls": -15, "random_relic": true}),
				_c("Shoo it away (+10 HP)", {"hp": 10}),
				_chk("Steal the ring without paying", "require", Card.Sin.ENVY,
					"Quick hands beat sharp wings—you keep the prize!", {"souls": 35, "add_sin_card": Card.Sin.ENVY},
					"It dives straight for your eyes.", {"hp": -9}),
			]),
		_ev(&"gen_frozen_flame", "The Frozen Flame", 0,
			"A tongue of pale blue fire sits encased in crystal, radiating crisp silence instead of heat.",
			[
				_c("Crack the crystal (-8 HP, +1 Strength)", {"hp": -8, "strength": 1}),
				_c("Meditate beside it (+14 HP)", {"hp": 14}),
				_c("Carry off a shard (+1 Wrath card, +1 Corruption)", {"add_sin_card": Card.Sin.WRATH, "corruption": 1}),
			]),
		_ev(&"gen_whispering_statue", "The Whispering Bust", 0,
			"A headless marble bust murmurs soft riddles from the crack in its neck.",
			[
				_c("Answer humbly (+12 HP, +10 Souls)", {"hp": 12, "souls": 10}),
				_chk("Mock the statue", "require", Card.Sin.PRIDE,
					"It laughs in delight and hands over a Pride card.", {"add_sin_card": Card.Sin.PRIDE, "souls": 20},
					"Its marble tone drops cold and cuts your cheek.", {"hp": -8}),
				_c("Pass without answering (+8 Souls)", {"souls": 8}),
			]),
		_ev(&"gen_iron_coffin", "The Iron Coffin", 0,
			"A heavy coffin leans upright with its lid slightly ajar. Faint scratching comes from behind the seam.",
			[
				_c("Pry it open (-10 HP, +1 random Relic)", {"hp": -10, "random_relic": true}),
				_c("Nail it shut (+20 Souls)", {"souls": 20}),
				_c("Leave it alone (+8 HP)", {"hp": 8}),
			]),
		_ev(&"gen_gilded_skull", "The Gilded Skull", 0,
			"Gold leaf peels lazily from a smiling skull resting on a velvet cushion. Its jaw clicks softly in greeting.",
			[
				_c("Take the gold leaf (+30 Souls, +1 Corruption)", {"souls": 30, "corruption": 1}),
				_c("Swap it for a basic card (Remove a basic card, +15 Souls)", {"remove_basic": true, "souls": 15}),
				_chk("Pass the test of patience", "forbid", Card.Sin.GREED,
					"The skull bows and gives you a quiet blessing.", {"max_hp": 10, "hp": 10},
					"Your fingers linger too long and snap shut in a trap.", {"hp": -9}),
			]),
		_ev(&"gen_forgotten_wellspring", "The Quiet Wellspring", 0,
			"Clear grey water bubbles gently between worn basalt stones—an impossible calm in the middle of Hell.",
			[
				_c("Drink deeply (Heal to full)", {"heal_full": true}),
				_c("Wash away a habit (Remove a basic card, +10 HP)", {"remove_basic": true, "hp": 10}),
				_c("Collect smooth stones (+20 Souls)", {"souls": 20}),
			]),

		# ================================================================
		# 20 ADDITIONAL EVENTS (7 ACT-SPECIFIC + 13 GENERAL = 70 TOTAL)
		# ================================================================
		_ev(&"lust_crimson_ballroom", "The Crimson Ballroom", 1,
			"Maskless dancers spin in slow waltzes across polished obsidian. A partner extends a gloved hand—leading, if you dare let them.",
			[
				_chk("Take the lead", "require", Card.Sin.LUST,
					"You spin through the hall effortlessly and emerge richer.", {"souls": 35, "add_sin_card": Card.Sin.LUST},
					"You stumble over their heel and tear your coat.", {"hp": -8}),
				_c("Borrow a dancing slipper (-15 Souls, +Brand of Lilith)", {"souls": -15, "relic_id": &"brand_of_lilith"}),
				_c("Slip along the wall (+10 HP)", {"hp": 10}),
			]),
		_ev(&"gluttony_honeyed_pit", "The Honeyed Pit", 2,
			"Amber nectar pools deep inside a sunken crater, humming with fat golden wasps. It smells impossibly sweet.",
			[
				_c("Scoop a handful (+14 Temp-like Max HP: +8 Max HP, +8 HP, +1 Corruption)", {"max_hp": 8, "hp": 8, "corruption": 1}),
				_chk("Walk past untouched", "forbid", Card.Sin.GLUTTONY,
					"Your restraint pleases the crater—a neat purse floats to the rim.", {"souls": 35, "hp": 6},
					"A wasp stings your wrist as you reach back.", {"hp": -9}),
				_c("Drop a basic card into the nectar (Remove a basic card)", {"remove_basic": true}),
			]),
		_ev(&"wrath_broken_gauntlet", "The Smoldering Gauntlet", 3,
			"An iron gauntlet juts from a lava crust, fingers clenched tight around a glowing ember that refuses to cool.",
			[
				_chk("Wrench it free", "require", Card.Sin.WRATH,
					"The metal molds to your rage—+1 Strength and a Wrath card!", {"strength": 1, "add_sin_card": Card.Sin.WRATH},
					"The crust bursts beneath your boots.", {"hp": -11}),
				_c("Douse it in ash (+15 Souls, +8 HP)", {"souls": 15, "hp": 8}),
				_c("Force it on anyway (-10 HP, +Ember Heart)", {"hp": -10, "relic_id": &"ember_heart"}),
			]),
		_ev(&"envy_echoing_choir", "The Echoing Choir", 4,
			"Six faceless singers harmonize in your exact voice—each sounding slightly clearer, slightly stronger than you feel.",
			[
				_chk("Harmonize instead of competing", "forbid", Card.Sin.ENVY,
					"Your voice steadies; a clean blessing lifts your burden.", {"remove_basic": true, "hp": 12},
					"Sour jealousy cracks your throat.", {"hp": -8, "corruption": 1}),
				_c("Steal their sheet music (+1 Envy card, +15 Souls)", {"add_sin_card": Card.Sin.ENVY, "souls": 15}),
				_c("Plug your ears (+10 HP)", {"hp": 10}),
			]),
		_ev(&"greed_gilded_coffer", "The Sinking Coffer", 5,
			"An open chest of gleaming silver sinks inch by inch into black tar. You have time for one careful grab—or one reckless lunge.",
			[
				_c("Lunge shoulder-deep (+45 Souls, +1 Burden)", {"souls": 45, "add_card_id": &"burden"}),
				_chk("Measure your reach", "forbid", Card.Sin.GREED,
					"You lift the lightest, finest relic cleanly out.", {"random_relic": true},
					"The tar swallows your sleeve and snaps shut.", {"hp": -10, "souls": -10}),
				_c("Let it sink (+10 HP)", {"hp": 10}),
			]),
		_ev(&"sloth_velvet_hammock", "The Velvet Hammock", 6,
			"Strung between two warm braziers hangs a wide purple hammock. A brass plaque reads: 'NO ONE WILL NOTICE.'",
			[
				_c("Nap for an hour (Heal to full, +1 Corruption)", {"heal_full": true, "corruption": 1}),
				_chk("Keep one eye open", "forbid", Card.Sin.SLOTH,
					"You spot a loose brick behind the brazier.", {"souls": 35, "remove_basic": true},
					"You snore straight through a pickpocket.", {"souls": -20}),
				_c("Cut the rope (+1 Sloth card)", {"add_sin_card": Card.Sin.SLOTH}),
			]),
		_ev(&"pride_silver_podium", "The Silver Podium", 7,
			"A polished lectern rises in an empty amphitheater. Thousands of invisible seats wait for your proclamation.",
			[
				_chk("Deliver a soaring decree", "require", Card.Sin.PRIDE,
					"Thunderous applause shakes loose a gleaming relic!", {"random_relic": true, "souls": 25},
					"Your voice echoes back hollow and cold.", {"hp": -9, "corruption": 1}),
				_c("Step down quietly (+14 HP, Remove a basic card)", {"hp": 14, "remove_basic": true}),
				_c("Claim the podium trim (+35 Souls, +1 Corruption)", {"souls": 35, "corruption": 1}),
			]),
		_ev(&"gen_shattered_compass", "The Shattered Compass", 0,
			"A bronze compass spins wildly on a cairn, its needle pointing firmly downward into the dark.",
			[
				_c("Pocket the needle (+15 Souls, +10 HP)", {"souls": 15, "hp": 10}),
				_c("Magnetize your blade (-8 HP, +1 Strength)", {"hp": -8, "strength": 1}),
				_c("Leave a coin on the cairn (-15 Souls, +1 random Relic)", {"souls": -15, "random_relic": true}),
			]),
		_ev(&"gen_whispering_key", "The Whispering Key", 0,
			"A tall iron key hangs from a single silk thread above the flagstones, murmuring about a door you haven't reached yet.",
			[
				_chk("Snatch it gracefully", "require", Card.Sin.LUST,
					"It slips straight into your glove with a chime.", {"random_relic": true},
					"The thread snaps and lashes your wrist.", {"hp": -7}),
				_c("Melt it down (+25 Souls)", {"souls": 25}),
				_c("Leave it swaying (+12 HP)", {"hp": 12}),
			]),
		_ev(&"gen_ash_merchant", "The Ash Cart", 0,
			"A tired mule pulls a wagon stacked with sealed clay jars. 'Mystery contents!' croaks the driver. 'Cheap as regret.'",
			[
				_c("Buy a jar (-20 Souls, +1 random Relic)", {"souls": -20, "random_relic": true}),
				_c("Buy bread instead (-10 Souls, Heal to full)", {"souls": -10, "heal_full": true}),
				_c("Move along (+8 Souls)", {"souls": 8}),
			]),
		_ev(&"gen_cracked_fresco", "The Cracked Fresco", 0,
			"Half-burned paint reveals seven winged figures tearing a crown apart. One figure stares directly at you.",
			[
				_c("Study its stance (+1 random Sin card: Pride)", {"add_sin_card": Card.Sin.PRIDE}),
				_c("Scrape off the gold halo (+30 Souls, +1 Corruption)", {"souls": 30, "corruption": 1}),
				_chk("Look away with humility", "forbid", Card.Sin.PRIDE,
					"Peace settles across your shoulders.", {"max_hp": 8, "hp": 8},
					"The paint flakes into your eyes.", {"hp": -8}),
			]),
		_ev(&"gen_iron_bridge_toll", "The Bridge of Teeth", 0,
			"Stone fangs interlock across a narrow chasm. Halfway over, a toll-gate drops shut with a loud rattle.",
			[
				_c("Pay the toll (-20 Souls)", {"souls": -20}),
				_c("Shoulder through (-10 HP, +15 Souls)", {"hp": -10, "souls": 15}),
				_chk("Jump the gap", "require", Card.Sin.LUST,
					"You clear it cleanly and find a dropped purse.", {"souls": 35},
					"You clip the ledge on landing.", {"hp": -12}),
			]),
		_ev(&"gen_weeping_candle", "The Three-Wicked Candle", 0,
			"A thick tallow pillar burns with three distinct colors: crimson, jade, and pale gold.",
			[
				_c("Warm by the crimson wick (-6 HP, +1 Strength)", {"hp": -6, "strength": 1}),
				_c("Warm by the jade wick (+16 HP)", {"hp": 16}),
				_c("Warm by the gold wick (+30 Souls, +1 Corruption)", {"souls": 30, "corruption": 1}),
			]),
		_ev(&"gen_broken_hourglass_2", "The Leaking Urn", 0,
			"A tall porcelain urn bleeds pale warmth through a hairline crack. Plugging it wastes cloth; breaking it wastes the gift.",
			[
				_c("Drink before it empties (+10 Max HP, +10 HP)", {"max_hp": 10, "hp": 10}),
				_c("Collect the spilled silver (+25 Souls)", {"souls": 25}),
				_c("Shove a Burden inside (Remove a basic card)", {"remove_basic": true}),
			]),
		_ev(&"gen_chained_hound", "The Chained Hound", 0,
			"A thin black hound gnaws on an iron shackle, tail thumping cautiously as you approach.",
			[
				_c("Feed it a ration (-10 Souls, +1 random Relic)", {"souls": -10, "random_relic": true}),
				_c("Unclasp the collar (-8 HP, +20 Souls, +10 Max HP)", {"hp": -8, "souls": 20, "max_hp": 10}),
				_c("Step carefully past (+10 HP)", {"hp": 10}),
			]),
		_ev(&"gen_mirror_puddle", "The Still Puddle", 0,
			"Black rainwater catches a patch of stars that shouldn't exist underground.",
			[
				_chk("Recognize your flaw", "forbid", Card.Sin.ENVY,
					"A single bad habit slips right out of your deck.", {"remove_basic": true, "hp": 10},
					"The ripples turn sharp and mock your face.", {"hp": -8}),
				_c("Scoop starlight (+1 Envy card)", {"add_sin_card": Card.Sin.ENVY}),
				_c("Wash your face (+14 HP)", {"hp": 14}),
			]),
		_ev(&"gen_gamblers_skull", "The Gambler's Cup", 0,
			"Three overturned pewter cups sit on a warm slab. A single golden coin clicks beneath the middle one.",
			[
				_chk("Follow the sleight", "require", Card.Sin.GREED,
					"Your eyes don't blink—double payout!", {"souls": 50},
					"Wrong cup! A needle pricks your thumb.", {"hp": -8, "souls": -10}),
				_c("Walk away (+10 Souls)", {"souls": 10}),
				_c("Flip the whole slab (+25 Souls, +1 Corruption)", {"souls": 25, "corruption": 1}),
			]),
		_ev(&"gen_rusted_scales", "The Tithe Pillar", 0,
			"A tall slot carved into basalt bears one word: 'LESSEN.'",
			[
				_c("Tithe a basic card (Remove a basic card)", {"remove_basic": true}),
				_c("Tithe 25 Souls (+12 Max HP, +12 HP)", {"souls": -25, "max_hp": 12, "hp": 12}),
				_c("Ignore the slot (+8 HP)", {"hp": 8}),
			]),
		_ev(&"gen_smoke_bridge", "The Smoke Brazier", 0,
			"Thick incense pours from a tripod censer, sharpening every memory at the cost of a dry cough.",
			[
				_c("Inhale deeply (+1 Strength, -6 HP)", {"strength": 1, "hp": -6}),
				_chk("Clear the ash", "require", Card.Sin.WRATH,
					"Beneath the coals rests a small cache of Souls.", {"souls": 35},
					"A pocket of soot explodes into your face.", {"hp": -9}),
				_c("Rest beside the warmth (+12 HP)", {"hp": 12}),
			]),
		_ev(&"gen_silent_monk", "The Sleeping Hermit", 0,
			"A monk leans against a cracked wall with a small leather satchel resting beside his sandals.",
			[
				_c("Leave him in peace (+12 HP, +10 Souls)", {"hp": 12, "souls": 10, "set_flag": "hermit_spared"}),
				_c("Borrow his satchel (+1 random Relic, +1 Corruption)", {"random_relic": true, "corruption": 1}),
				_chk("Check silently without waking him", "forbid", Card.Sin.SLOTH,
					"You slip away with an extra card and clean hands.", {"add_sin_card": Card.Sin.LUST, "souls": 15},
					"He wakes with a sharp tap of his staff.", {"hp": -8}),
			]),
		# ================================================================
		# EVENT CHAIN PART 2s (Unlocked by earlier choices!)
		# ================================================================
		_ev_chain(&"chain_baker_part2", "The Baker's Last Loaf", 0,
			"The soot-caked imp waves you over from a quiet oven carved into the wall. 'My best customer!' he beams. 'Take one from the top rack before the wardens smell it.'",
			[
				_c("Accept the Sovereign Loaf (Full Heal, +8 Max HP)", {"heal_full": true, "max_hp": 8}),
				_c("Ask for his secret recipe (+1 Forbidden-tier Pride card, +15 Souls)", {"add_card_id": &"mirror_of_excess", "souls": 15}),
			], "baker_helped"),
		_ev_chain(&"chain_mirror_part2", "The Cracked Frame", 0,
			"A blind glassmaker holds out a velvet cloth. 'You still carry my borrowed shard? Good—let me cut it cleanly for what waits upstairs.'",
			[
				_c("Let him grind the shard (Gain Event card 'Cracked Shard', remove a basic card)", {"add_card_id": &"ev_cracked_shard", "remove_basic": true}),
				_c("Sell the glass instead (+45 Souls)", {"souls": 45}),
			], "mirror_kept"),
		_ev_chain(&"chain_velvet_part2", "The Hidden Verse", 0,
			"A masked singer stops beneath the archway, humming a tune that matches the crimson ribbon tied around your wrist. 'You bound the thread. Here is the line they tore from the song.'",
			[
				_c("Memorize the verse (+1 random Relic)", {"random_relic": true}),
				_c("Let it warm your blood (+15 HP, +1 Strength permanently)", {"hp": 15, "strength": 1}),
			], "velvet_bound"),
		_ev_chain(&"chain_bell_part2", "The First Ring", 0,
			"The moss-wrapped clapper warms in your pocket as a twin bronze bell appears ahead. For the first time in an age, it is ready to sound.",
			[
				_c("Strike it gently (+12 Max HP, +12 HP)", {"max_hp": 12, "hp": 12}),
				_c("Ring it sharp (+1 'Overdue Tribute', +10 Souls)", {"add_card_id": &"overdue_tribute", "souls": 10}),
			], "bell_taken"),
		_ev_chain(&"chain_coin_part2", "The Ferryman's Refund", 0,
			"A hooded boatman pulls alongside a dry riverbed and stares at the spinning coin in your palm. 'Paid twice by mistake. Take your change.'",
			[
				_c("Collect the refund (+60 Souls)", {"souls": 60}),
				_c("Trade for an heirloom (+1 random Relic, +10 Souls)", {"random_relic": true, "souls": 10}),
			], "coin_taken"),
		_ev_chain(&"chain_brand_part2", "The Tempering Hearth", 0,
			"The scarred iron mark on your palm flares as a low forge-spirit nods in respect. 'Still burning? Let me burn off the dead weight.'",
			[
				_c("Purge your stance (Remove a basic card, +1 Strength permanently)", {"remove_basic": true, "strength": 1}),
				_c("Claim a fresh ember (+1 Wrath card, +15 Souls)", {"add_sin_card": Card.Sin.WRATH, "souls": 15}),
			], "brand_held"),
		_ev_chain(&"chain_chalice_part2", "The Last Vintage", 0,
			"A silent steward kneels with a dusty bottle bearing the same crest as the pewter cup you drank from. 'The cellar saved this for whoever finished the first pour.'",
			[
				_c("Drink it all (Full Heal, +1 Gluttony card)", {"heal_full": true, "add_sin_card": Card.Sin.GLUTTONY}),
				_c("Savor the strength (+15 Max HP)", {"max_hp": 15}),
			], "chalice_drunk"),
		_ev_chain(&"chain_plinth_part2", "The Witness Returns", 0,
			"The scratched-clean plaque from the Empty Pedestal reappears on a pillar—now bearing your own handwriting beneath seven smaller names.",
			[
				_c("Take the hidden scroll (+1 'Whispered Name', +20 Souls)", {"add_card_id": &"whispered_name", "souls": 20}),
				_c("Stand taller (+1 Strength permanently, +10 HP)", {"strength": 1, "hp": 10}),
			], "plinth_signed"),
		_ev_chain(&"chain_hermit_part2", "The Hermit's Blessing", 0,
			"The sleeping monk stands awake at the crossroads, leaning on his staff with a faint smile. 'Most pilgrims take the satchel. Thank you for leaving an old man his rest.'",
			[
				_c("Receive his discipline (Remove a basic card, +15 HP)", {"remove_basic": true, "hp": 15}),
				_c("Accept his keepsake (+1 random Relic)", {"random_relic": true}),
			], "hermit_spared"),
		_ev_chain(&"chain_well_part2", "The Well's Debt", 0,
			"A sliver of pink mist curls from a crack in the stone, carrying the exact scent of the Perfumed Well. 'You paid without asking. The water remembers.'",
			[
				_c("Draw the favor (Gain Event card 'Sovereign's Ribbon', +30 Souls)", {"add_card_id": &"ev_sovereign_ribbon", "souls": 30}),
				_c("Wash your wounds (Full Heal)", {"heal_full": true}),
			], "well_offered"),
		_ev_chain(&"chain_masque_part2", "The Second Face", 0,
			"A shattered mirror reflects the porcelain masque you wore earlier—only now its tears have turned to silver ink.",
			[
				_c("Dip a card in silver ink (+1 'Echo of Ash', +10 HP)", {"add_card_id": &"echo_of_ash", "hp": 10}),
				_c("Peel away old habits (Remove a basic card, +25 Souls)", {"remove_basic": true, "souls": 25}),
			], "masque_worn"),
		_ev_chain(&"chain_maw_part2", "The Grateful Rib", 0,
			"The stone beneath you rumbles softly, and a curved ivory rib rises out of the floor bearing a steaming bowl—not a toll this time, but a gift.",
			[
				_c("Partake in peace (+14 Max HP, +14 HP)", {"max_hp": 14, "hp": 14}),
				_c("Collect the scraps (Gain Event card 'Ferryman's Oar', +20 Souls)", {"add_card_id": &"ev_ferryman_oar", "souls": 20}),
			], "maw_fed"),
		_ev_chain(&"chain_pit_part2", "The Champion's Salute", 0,
			"The horned duelist waits without his notched blade, arms crossed. 'Still climbing? Good. Take what the crowd threw after you left.'",
			[
				_c("Claim the purse (+1 Strength permanently, +25 Souls)", {"strength": 1, "souls": 25}),
				_c("Spar one last round (Gain Event card 'Champion's Encore', remove a basic card)", {"add_card_id": &"ev_champions_encore", "remove_basic": true}),
			], "pit_answered"),
		# ================================================================
		# 3-STAGE KEEPSAKE CHAINS (Weak card -> Upgraded -> Monster payoff)
		# ================================================================
		_ev(&"keepsake_rusted_key", "The Rusted Key", 0,
			"Half-buried beneath a loose stone sits a bent iron key. It fits no lock in this chamber—yet it vibrates faintly whenever you look upward.",
			[
				_c("Pocket the Rusted Key (Add weak keepsake card — may upgrade later!)", {"add_card_id": &"ev_rusted_key", "set_flag": "key_stage_1"}),
				_c("Sell it as scrap (+12 Souls)", {"souls": 12}),
			]),
		_ev_chain(&"keepsake_key_stage2", "The Sealed Gate", 0,
			"A brass lock hums as you approach, matching the vibration of your Rusted Key. A voice behind the door offers to file it down—or buy it off you.",
			[
				_c("Reforge into 'Brass Skeleton Key' (Upgrades card — keep carrying for more!)", {"replace_card_id": [&"ev_rusted_key", &"ev_brass_key"], "set_flag": "key_stage_2"}),
				_c("Cash it in now (+45 Souls)", {"souls": 45}),
			], "key_stage_1"),
		_ev_chain(&"keepsake_key_stage3", "The Vault of the Seventh", 0,
			"A towering iron vault swings open the instant your Brass Skeleton Key nears the seam. Inside lies a single gleaming key carved from white bone.",
			[
				_c("Claim 'Vaultbreaker's Key' (0E: +2 Energy, Draw 2, Next card casts TWICE!)", {"replace_card_id": [&"ev_brass_key", &"ev_vaultbreaker_key"]}),
				_c("Take the coin chest instead (+75 Souls, +10 HP)", {"souls": 75, "hp": 10}),
			], "key_stage_2"),

		_ev(&"keepsake_stale_crumb", "A Plate Left Behind", 0,
			"On a dusty stool sits a tiny slice of grey cake beneath a cracked glass bell. A note reads: 'Deliver upward if you dare.'",
			[
				_c("Carry the 'Piece of Cake' (Add weak keepsake card — may upgrade later!)", {"add_card_id": &"ev_stale_crumb", "set_flag": "cake_stage_1"}),
				_c("Toss it aside (+6 HP)", {"hp": 6}),
			]),
		_ev_chain(&"keepsake_cake_stage2", "The Frosting Alcove", 0,
			"A pastry chef in soot-stained silk gasps at the Piece of Cake in your pack. 'Wait—don't eat it yet! Let me glaze it first!'",
			[
				_c("Glaze into 'Frosted Slice' (Upgrades card — keep carrying for more!)", {"replace_card_id": [&"ev_stale_crumb", &"ev_frosted_slice"], "set_flag": "cake_stage_2"}),
				_c("Eat it right now (Full Heal)", {"heal_full": true}),
			], "cake_stage_1"),
		_ev_chain(&"keepsake_cake_stage3", "The Empty Head Table", 0,
			"At the center of a quiet hall waits the single missing plate from a royal feast. Setting down the Frosted Slice makes the whole room burst with golden warmth.",
			[
				_c("Claim 'Banquet of the Seventh' (0E: Heal 18, +16 Temp HP, +2 STR, Draw 2!)", {"replace_card_id": [&"ev_frosted_slice", &"ev_banquet_seventh"]}),
				_c("Take the silver crown (+20 Max HP, +20 HP)", {"max_hp": 20, "hp": 20}),
			], "cake_stage_2"),

		_ev(&"keepsake_unlit_candle", "The Unlit Candle", 0,
			"A stubby wax candle lies cold on a dark altar. No flint can light it—yet it smells faintly of summer smoke.",
			[
				_c("Take the 'Unlit Candle' (Add weak keepsake card — may upgrade later!)", {"add_card_id": &"ev_unlit_candle", "set_flag": "candle_stage_1"}),
				_c("Leave it dark (+10 Souls)", {"souls": 10}),
			]),
		_ev_chain(&"keepsake_candle_stage2", "The Cinder Brazier", 0,
			"Your Unlit Candle catches a stubborn orange glow the moment you pass a cracked brazier. The soot whispers: 'Carry it higher.'",
			[
				_c("Kindle into 'Smoldering Wick' (Upgrades card — keep carrying for more!)", {"replace_card_id": [&"ev_unlit_candle", &"ev_smoldering_wick"], "set_flag": "candle_stage_2"}),
				_c("Quench it for treasure (+1 random Relic)", {"random_relic": true}),
			], "candle_stage_1"),
		_ev_chain(&"keepsake_candle_stage3", "The High Altar", 0,
			"Beneath an open crack showing pale stars, the Smoldering Wick erupts into steady white fire—bright enough to scare even the wardens below.",
			[
				_c("Claim 'Firstborn Flame' (1E: 14 DMG + Burn 5 AoE R2 + +2 STR!)", {"replace_card_id": [&"ev_smoldering_wick", &"ev_firstborn_flame"]}),
				_c("Absorb the flame (+2 Strength permanently, Full Heal)", {"strength": 2, "heal_full": true}),
			], "candle_stage_2"),
	]

static func _ev_chain(id: StringName, title: String, act: int, text: String, choices: Array, requires_flag: String) -> Dictionary:
	var d := _ev(id, title, act, text, choices)
	d["requires_flag"] = requires_flag
	return d

static func pick_event_for_act(act_num: int, used_ids: Array[StringName] = []) -> Dictionary:
	var chain_pool: Array = []
	var act_pool: Array = []
	var gen_pool: Array = []
	for ev in get_all_events():
		if ev["id"] in used_ids:
			continue
		var req_flag := str(ev.get("requires_flag", ""))
		if req_flag != "":
			if GameStateNode.story_flags.has(req_flag):
				chain_pool.append(ev)
			continue
		if int(ev["act"]) == act_num:
			act_pool.append(ev)
		elif int(ev["act"]) == 0:
			gen_pool.append(ev)
	# Strongly favor unlocked narrative chain continuations!
	if chain_pool.size() > 0 and randf() < 0.72:
		return chain_pool[randi() % chain_pool.size()]
	# 55% chance to draw an Act-specific event if any remain unseen
	var pool: Array = act_pool if (act_pool.size() > 0 and (gen_pool.is_empty() or randf() < 0.55)) else gen_pool
	if pool.is_empty():
		var fallback := get_all_events()
		return fallback[randi() % fallback.size()]
	return pool[randi() % pool.size()]
