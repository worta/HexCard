extends Control

class_name Hand

signal card_clicked(card_ui: CardUI, card: Card)
signal card_right_clicked(card_ui: CardUI, card: Card)

@onready var container: HBoxContainer = $HBoxContainer

var card_uis: Array[CardUI] = []
var selected_ui: CardUI = null
var _prev_card_ids: Array[int] = []
var bonus_range: int = 0
var can_play_turn: bool = true
var cost_discount: int = 0

func display_hand(cards: Array[Card], current_energy: int, animate_new: bool = true) -> void:
	for c in container.get_children():
		c.queue_free()
	card_uis.clear()
	selected_ui = null
	var new_ids: Array[int] = []
	var anim_idx := 0
	for card in cards:
		var ui := CardUI.new()
		ui.setup(card, can_play_turn and maxi(0, card.cost - cost_discount) <= current_energy, bonus_range)
		ui.clicked.connect(_on_card_clicked)
		ui.right_clicked.connect(_on_card_right_clicked)
		container.add_child(ui)
		card_uis.append(ui)
		var cid := card.get_instance_id()
		new_ids.append(cid)
		if animate_new and not (cid in _prev_card_ids):
			_animate_card_draw(ui, anim_idx)
			anim_idx += 1
	_prev_card_ids = new_ids

func _animate_card_draw(ui: CardUI, idx: int) -> void:
	var target_a := ui.modulate.a
	ui.modulate.a = 0.0
	ui.scale = Vector2(0.84, 0.84)
	ui.pivot_offset = Vector2(96, 124)
	var delay := float(idx) * 0.045
	var tw := ui.create_tween()
	tw.set_parallel(false)
	if delay > 0.0:
		tw.tween_interval(delay)
	var pop := tw.set_parallel(true)
	pop.tween_property(ui, "modulate:a", target_a, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	pop.tween_property(ui, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func update_energy(current_energy: int) -> void:
	for ui in card_uis:
		if is_instance_valid(ui) and ui.card != null:
			ui.set_playable(can_play_turn and maxi(0, ui.card.cost - cost_discount) <= current_energy)

func select_card_ui(card_ui: CardUI) -> void:
	if selected_ui != null and is_instance_valid(selected_ui):
		selected_ui.set_selected(false)
	selected_ui = card_ui
	if selected_ui != null and is_instance_valid(selected_ui):
		selected_ui.set_selected(true)

func clear_selection() -> void:
	if selected_ui != null and is_instance_valid(selected_ui):
		selected_ui.set_selected(false)
	selected_ui = null

func _on_card_clicked(card_ui: CardUI) -> void:
	card_clicked.emit(card_ui, card_ui.card)

func _on_card_right_clicked(card_ui: CardUI) -> void:
	card_right_clicked.emit(card_ui, card_ui.card)
