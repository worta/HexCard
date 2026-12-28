extends Control

const CardEditorPanelScript := preload("res://addons/card_editor/card_editor_panel.gd")

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.08, 0.05, 0.08, 1.0)
	add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 4)
	add_child(vbox)

	var top := PanelContainer.new()
	top.theme_type_variation = &"TopBarPanel"
	vbox.add_child(top)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	top.add_child(hb)

	var title := Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.text = "Hex Card  •  Standalone Card & Mod Pack Editor"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(title)

	var mods_btn := Button.new()
	mods_btn.theme_type_variation = &"SecondaryButton"
	mods_btn.text = "Open Mods Folder"
	mods_btn.pressed.connect(func(): ModManager.open_mods_folder())
	hb.add_child(mods_btn)

	var back_btn := Button.new()
	back_btn.theme_type_variation = &"AccentButton"
	back_btn.text = "Back to Title"
	back_btn.pressed.connect(func(): EventBus.scene_change_requested.emit(Main.SCENES.TITLE, {}))
	hb.add_child(back_btn)

	var editor := CardEditorPanelScript.new()
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(editor)
