extends Control

@onready var grid: GridContainer = %CardGrid
@onready var summary_label: Label = %SummaryLabel
@onready var back_btn: Button = %BackButton
@onready var map_btn: Button = %MapButton
@onready var filter_bar: HBoxContainer = %FilterBar

var active_sin_filter: int = -1 # -1 = All

func _ready():
	back_btn.pressed.connect(func(): EventBus.scene_change_requested.emit(Main.SCENES.TITLE, {}))
	map_btn.pressed.connect(func(): EventBus.scene_change_requested.emit(Main.SCENES.LEVEL_SELECT, {}))
	_build_filters()
	_refresh()

func _build_filters() -> void:
	for c in filter_bar.get_children():
		c.queue_free()
	var all_btn := Button.new()
	all_btn.text = "All (%d)" % GameStateNode.deck.size()
	all_btn.custom_minimum_size = Vector2(100, 38)
	all_btn.pressed.connect(func():
		active_sin_filter = -1
		_refresh()
	)
	filter_bar.add_child(all_btn)
	for s in Card.Sin.values():
		var b := Button.new()
		b.text = Card.SIN_NAMES[s]
		b.custom_minimum_size = Vector2(100, 38)
		b.modulate = Card.SIN_COLORS[s].lightened(0.2)
		b.pressed.connect(func():
			active_sin_filter = s
			_refresh()
		)
		filter_bar.add_child(b)

func _refresh() -> void:
	for c in grid.get_children():
		c.queue_free()
	var shown := 0
	for card in GameStateNode.deck:
		if active_sin_filter >= 0 and not (active_sin_filter in card.sins):
			continue
		var ui := CardUI.new()
		ui.setup(card, true)
		grid.add_child(ui)
		shown += 1
	summary_label.text = "Showing %d / %d cards  •  Dominant Sin: %s  •  HP %d/%d  •  Corruption %d  •  Souls %d" % [
		shown, GameStateNode.deck.size(), GameStateNode.get_dominant_sin_name(), GameStateNode.current_hp, GameStateNode.max_hp, GameStateNode.corruption, GameStateNode.souls
	]
