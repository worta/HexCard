extends Control

@onready var subtitle_label: Label = %SubtitleLabel
@onready var title_label: Label = %TitleLabel
@onready var summary_label: Label = %SummaryLabel
@onready var stats_grid: GridContainer = %StatsGrid
@onready var new_run_btn: Button = %NewRunButton
@onready var title_btn: Button = %TitleButton

func _ready() -> void:
	var won: bool = GameStateNode.run_won
	var ending: String = str(GameStateNode.run_stats.get("ending", ""))
	var stats: Dictionary = GameStateNode.run_stats

	if won:
		subtitle_label.text = "SECRET ENDING" if ending == "Apotheosis" else "ASCENT COMPLETE"
		title_label.text = "VICTORY  •  %s" % (ending.to_upper() if ending != "" else "ESCAPED HELL")
		title_label.modulate = Color(1.0, 0.96, 0.82) if ending == "Apotheosis" else Color(1.0, 0.88, 0.42)
		if ending == "Apotheosis":
			summary_label.text = "You bore every Virtue across all seven layers and transcended both Heaven and Hell."
		elif ending == "Redemption":
			summary_label.text = "You broke Hubris' seal and resisted the whispers of Hell.\nThe gates open to dawn."
		else:
			summary_label.text = "You shattered Hubris, only to claim his throne yourself.\nThe sins bind your soul forever."
	else:
		subtitle_label.text = "RUN ENDED"
		title_label.text = "DEFEATED"
		title_label.modulate = Color(0.95, 0.30, 0.26)
		summary_label.text = "Your soul sinks back into the abyss at Act %d." % int(stats.get("highest_act", GameStateNode.current_act))

	var hi_act := int(stats.get("highest_act", GameStateNode.current_act))
	var rows: Array = [
		["Character", GameStateNode.selected_character_name],
		["Highest Act", "4 / 3 (Secret Act)" if hi_act >= 4 else ("%d / 3" % hi_act)],
		["Combats Won", str(int(stats.get("combats_won", 0)))],
		["Enemies Slain", str(int(stats.get("enemies_slain", 0)))],
		["Turns Taken", str(int(stats.get("turns_taken", 0)))],
		["Cards Played", str(int(stats.get("cards_played", 0)))],
		["Damage Dealt", str(int(stats.get("damage_dealt", 0)))],
		["Damage Taken", str(int(stats.get("damage_taken", 0)))],
		["Souls Gathered", str(GameStateNode.souls)],
		["Corruption", str(GameStateNode.corruption)],
		["Final Deck Size", str(GameStateNode.deck.size())],
		["Relics / Virtues", "%d / %d" % [GameStateNode.relics.size(), GameStateNode.virtues.size()]],
		["Dominant Sin", GameStateNode.get_dominant_sin_name()],
	]

	for c in stats_grid.get_children():
		c.queue_free()

	for pair in rows:
		var k_lbl := Label.new()
		k_lbl.theme_type_variation = &"MutedLabel"
		k_lbl.text = pair[0]
		k_lbl.add_theme_font_size_override("font_size", 20)
		k_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats_grid.add_child(k_lbl)

		var v_lbl := Label.new()
		v_lbl.text = pair[1]
		v_lbl.add_theme_font_size_override("font_size", 22)
		v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v_lbl.modulate = Color(1.0, 0.92, 0.72)
		stats_grid.add_child(v_lbl)

	new_run_btn.pressed.connect(func():
		GameStateNode.reset_run(GameStateNode.selected_character_name)
		EventBus.scene_change_requested.emit(Main.SCENES.CHARACTER_SELECT, {})
	)
	title_btn.pressed.connect(func():
		EventBus.scene_change_requested.emit(Main.SCENES.TITLE, {})
	)
