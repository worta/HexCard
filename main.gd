extends Node

class_name Main

# Keep track of the currently active scene instance
var current_scene: Node = null

# Enum for scenes remains a good idea
enum SCENES { TITLE, GAME, LEVEL_SELECT, DECK, CHARACTER_SELECT, LOBBY, RUN_OVERVIEW, CARD_EDITOR }

# Preload scene paths (use PackedScene type hint for clarity)
const TITLE_SCENE: PackedScene = preload("res://start_menu/splash_screen.tscn") # Assuming you have one
const GAME_SCENE: PackedScene = preload("res://main_game/game_scene.tscn")
const LEVEL_SELECT_SCENE: PackedScene = preload("res://meta_game/level_select/LevelSelect.tscn")
const DECK_SCENE: PackedScene = preload("res://deck_builder/deck_builder.tscn") 
const CHARACTER_SELECT_SCENE: PackedScene = preload("res://meta_game/character_select/character_select.tscn")
const LOBBY_SCENE: PackedScene = preload("res://multiplayer/lobby_screen.tscn")
const RUN_OVERVIEW_SCENE: PackedScene = preload("res://meta_game/run_overview/run_overview.tscn")
const CARD_EDITOR_SCENE: PackedScene = preload("res://tools/card_editor_app.tscn")

# We still need the player scene path if the game scene expects it
const PLAYER_SCENE: PackedScene = preload("res://main_game/game_elements/Player.tscn")

# Reference to the container node where scenes will be added
@onready var screens_container: Node = $Screens # Use @onready for guaranteed node access in _ready

func _ready():
	# Connect to the event bus signal. Expect scene enum and optional data.
	EventBus.scene_change_requested.connect(_on_scene_change_requested)
	NetworkManager.coop_full_state_synced.connect(_on_coop_full_state_synced)
	NetworkManager.coop_node_entered.connect(_on_coop_node_entered)

	# Start with an initial scene (e.g., Title Screen or Character Select)
	_change_scene(SCENES.TITLE)#CHARACTER_SELECT) # Or TITLE, etc.

func _is_current_scene_path(path: String) -> bool:
	return current_scene != null and is_instance_valid(current_scene) and current_scene.scene_file_path == path

func _build_coop_combat_level(act_num: int, is_elite: bool, is_finale: bool, node_seed: int) -> Level:
	if GameStateNode.levels.is_empty():
		return null
	var idx := clampi(act_num - 1, 0, GameStateNode.levels.size() - 1)
	var base_lvl: Level = GameStateNode.levels[idx]
	if base_lvl == null:
		return null
	if is_finale:
		return base_lvl
	if node_seed != 0:
		seed(node_seed)
	var lvl_act := base_lvl.act_number
	var scale := 0.80 + float(lvl_act - 1) * 0.08
	var skirmish := Level.new()
	skirmish.act_number = lvl_act
	skirmish.level_name = ("%s (Elite)" % base_lvl.level_name) if is_elite else base_lvl.level_name
	skirmish.sin_type = base_lvl.sin_type
	skirmish.demon_name = base_lvl.demon_name
	skirmish.demon_offer = ""
	skirmish.description = base_lvl.description
	skirmish.is_boss = false
	skirmish.board_radius = base_lvl.board_radius
	skirmish.reward_souls = (45 if is_elite else 22) + lvl_act * 5
	if is_elite:
		var elite_pick := EnemyEncounters.create_elite_golem(Vector2i(2, 0), scale) if (randi() % 2 == 0) else EnemyEncounters.create_elite_duelist(Vector2i(2, -1), scale)
		skirmish.enemy_configs = [elite_pick, EnemyEncounters.create_chaff_imp(Vector2i(2, 1), scale)]
	else:
		var pick := EnemyEncounters.pick_encounter_for_act(lvl_act, [])
		skirmish.enemy_configs = pick["enemies"]
		skirmish.map_layout = pick.get("map_layout", {})
	return skirmish

func _on_coop_node_entered(node_id: String, node_type: String, is_elite: bool, is_finale: bool, node_seed: int = 0) -> void:
	if not NetworkManager.is_multiplayer or node_type != "combat":
		return
	# LevelSelect handles node entry normally; Main acts as a fallback if this peer was on Deck/Rewards/Title.
	if _is_current_scene_path("res://meta_game/level_select/LevelSelect.tscn"):
		return
	if node_seed != 0:
		seed(node_seed)
	GameStateNode.active_node_name = node_id
	var lvl_to_run := _build_coop_combat_level(GameStateNode.current_act, is_elite, is_finale, node_seed)
	if lvl_to_run != null:
		GameStateNode.load_level(lvl_to_run, null)
		_change_scene(SCENES.GAME, {"level": lvl_to_run})

func _on_coop_full_state_synced(snapshot: Dictionary) -> void:
	if not NetworkManager.is_multiplayer or NetworkManager.is_host:
		return
	var target_scene: String = str(snapshot.get("scene", ""))
	if target_scene == "game":
		if not _is_current_scene_path("res://main_game/game_scene.tscn"):
			var act_num := int(snapshot.get("act", GameStateNode.current_act))
			var is_elite := bool(snapshot.get("is_elite", NetworkManager.active_node_is_elite))
			var is_finale := bool(snapshot.get("is_finale", NetworkManager.active_node_is_finale))
			var node_seed := int(snapshot.get("node_seed", NetworkManager.active_coop_seed))
			var node_id := str(snapshot.get("node_id", NetworkManager.active_node_id))
			GameStateNode.current_act = act_num
			GameStateNode.active_node_name = node_id
			NetworkManager.active_coop_seed = node_seed
			NetworkManager.active_node_id = node_id
			NetworkManager.active_node_is_elite = is_elite
			NetworkManager.active_node_is_finale = is_finale
			NetworkManager.pending_full_state = snapshot
			var lvl_to_run := _build_coop_combat_level(act_num, is_elite, is_finale, node_seed)
			if lvl_to_run != null:
				GameStateNode.load_level(lvl_to_run, null)
				call_deferred("_change_scene", SCENES.GAME, {"level": lvl_to_run})
	elif target_scene == "level_select":
		if not _is_current_scene_path("res://meta_game/level_select/LevelSelect.tscn"):
			call_deferred("_change_scene", SCENES.LEVEL_SELECT, {})

func _on_scene_change_requested(target_scene_enum: SCENES, scene_data: Dictionary = {}):
	"""Receives the signal and calls the main scene change function."""
	print("Scene change requested to: ", SCENES.keys()[target_scene_enum], " with data: ", scene_data)
	_change_scene(target_scene_enum, scene_data)

func _change_scene(target_scene_enum: SCENES, scene_data: Dictionary = {}):
	"""Handles removing the old scene and adding the new one."""

	# 1. Remove and free the current scene (if one exists)
	if is_instance_valid(current_scene):
		# Important: Remove first, then queue free using call_deferred
		# to ensure it happens cleanly after the current frame/signal processing.
		screens_container.remove_child(current_scene)
		current_scene.queue_free()
		current_scene = null # Clear the reference

	# 2. Instantiate the new scene based on the enum
	var new_scene_instance: Node = null

	match target_scene_enum:
		SCENES.GAME:
			# Expect level and player info in scene_data
			var level_resource = scene_data.get("level", null) # Get level from data, provide default null
			var player_resource_path = scene_data.get("player_scene_path", "res://main_game/game_elements/Player.tscn") # Get player path or use default

			if not level_resource:
				printerr("Error: Cannot load game scene without level data!")
				# Maybe transition to an error screen or back to level select?
				_change_scene(SCENES.LEVEL_SELECT) # Go back
				return # Stop execution here

			var player_scene_to_load = load(player_resource_path) if player_resource_path else PLAYER_SCENE # Load specified or default
			if not player_scene_to_load is PackedScene:
				printerr("Error: Invalid player scene path provided: ", player_resource_path)
				_change_scene(SCENES.LEVEL_SELECT) # Go back
				return # Stop execution here

			new_scene_instance = GAME_SCENE.instantiate()
			var player_instance = player_scene_to_load.instantiate()

			# Assuming GameStateNode is an autoload/singleton
			# Pass level and player data to the singleton OR directly to the new scene instance
			# Option A: Via Singleton
			GameStateNode.load_level(level_resource, player_instance)
			# Option B: Directly configure the scene (if it has methods for it)
			# if new_scene_instance.has_method("setup_level"):
			#    new_scene_instance.setup_level(level_resource, player_instance)

			# Connect to the level end signal *on the new instance*
			if new_scene_instance.has_signal("level_ended"): # Check if signal exists
				# Use bind to pass context if needed, or just connect directly
				new_scene_instance.level_ended.connect(_on_level_ended)
			else:
				print("Warning: Game scene does not have 'level_ended' signal.")


		SCENES.LEVEL_SELECT:
			new_scene_instance = LEVEL_SELECT_SCENE.instantiate()
			# If Level Select needs data (e.g., unlocked levels), pass via scene_data
			# if new_scene_instance.has_method("setup"):
			#    new_scene_instance.setup(scene_data)

		SCENES.DECK:
			new_scene_instance = DECK_SCENE.instantiate()
			# Pass data if needed

		SCENES.CHARACTER_SELECT:
			new_scene_instance = CHARACTER_SELECT_SCENE.instantiate()
			# Character select might need to load player progress, pass via scene_data
			# if new_scene_instance.has_method("load_progress"):
			#    new_scene_instance.load_progress(scene_data.get("player_progress", {}))

		SCENES.LOBBY:
			new_scene_instance = LOBBY_SCENE.instantiate()

		SCENES.RUN_OVERVIEW:
			new_scene_instance = RUN_OVERVIEW_SCENE.instantiate()

		SCENES.CARD_EDITOR:
			new_scene_instance = CARD_EDITOR_SCENE.instantiate()

		SCENES.TITLE:
			new_scene_instance = TITLE_SCENE.instantiate()
			
		_: # Default case for invalid enum
			printerr("Error: Unknown scene enum value received: ", target_scene_enum)
			# Maybe default to title screen or do nothing
			if not is_instance_valid(current_scene): # If nothing is loaded, load title
				_change_scene(SCENES.TITLE) # Assuming TITLE exists
			return # Stop execution

	# 3. Add the new scene instance if it was created
	if is_instance_valid(new_scene_instance):
		current_scene = new_scene_instance # Update the reference
		# Use call_deferred to add the child safely
		screens_container.call_deferred("add_child", current_scene)
		print("Added scene: ", current_scene.name) # Or use the enum name
	else:
		printerr("Failed to instantiate scene for enum: ", target_scene_enum)


# --- Signal Handlers ---

func _on_level_ended(won: bool, score: int = 0):
	"""GameScene owns its own post-combat overlay (Draft / Relic / Virtue / Run Overview)."""
	print("Level ended. Player won: ", won, " Score: ", score)

# --- EventBus (Assumed Autoload Singleton) ---
# Make sure you have an autoload script named "EventBus.gd" like this:
#
# extends Node
#
# signal scene_change_requested(target_scene_enum: Main.SCENES, scene_data: Dictionary)
# # Add other global signals as needed
#
