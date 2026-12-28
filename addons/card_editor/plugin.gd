@tool
extends EditorPlugin

const CardEditorPanelScript := preload("res://addons/card_editor/card_editor_panel.gd")

var _panel: Control

func _enter_tree() -> void:
	_panel = CardEditorPanelScript.new()
	_panel.name = "CardEditor"
	_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	EditorInterface.get_editor_main_screen().add_child(_panel)
	_make_visible(false)

func _exit_tree() -> void:
	if is_instance_valid(_panel):
		_panel.queue_free()
		_panel = null

func _has_main_screen() -> bool:
	return true

func _make_visible(visible: bool) -> void:
	if is_instance_valid(_panel):
		_panel.visible = visible
		if visible and _panel.has_method("refresh_all"):
			_panel.refresh_all()

func _get_plugin_name() -> String:
	return "Cards"

func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon("ResourcePreloader", "EditorIcons")
