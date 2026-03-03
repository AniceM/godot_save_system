extends Node2D

@onready var background = %Background
@onready var character_sprite = %CharacterSprite
@onready var dialog_ui = %DialogUI
@onready var next_sentence_sound = %NextSentenceSound
@onready var main_menu = %MainMenu

var transition_effect: String = "fade"
var dialog_file: String = "res://story/chapter_1.json"
var dialog_index: int = 0
var dialog_lines: Array = []
var choices_made: Array[String] = []
var menu_open: bool = false

func _ready():
	# Apply GameState to the scene
	dialog_file = "res://story/" + GameState.chapter_id + ".json"
	dialog_index = GameState.dialogue_index
	choices_made = GameState.choices_made.duplicate()
	dialog_ui.player_name = GameState.player_name
	dialog_ui.character_nicknames = GameState.character_nicknames
	dialog_ui.set_speaker_color(SettingsManager.speaker_box_color)
	dialog_ui.set_speaker_position(SettingsManager.speaker_box_position)
	# Give the menu a reference to the dialog UI so it can apply live changes
	main_menu.dialog_ui = dialog_ui
	# Load dialog
	dialog_lines = load_dialog(dialog_file)
	# Connect signals
	dialog_ui.text_animation_done.connect(_on_text_animation_done)
	dialog_ui.choice_selected.connect(_on_choice_selected)
	SceneManager.transition_out_completed.connect(_on_transition_out_completed)
	SceneManager.transition_in_completed.connect(_on_transition_in_completed)
	main_menu.menu_closed.connect(_on_menu_closed)
	SaveManager.game_loaded.connect(_on_game_loaded)
	# Replay setup commands (location, etc.) from the start of the chapter
	# until we hit the first speaker line, then jump to the saved index
	var saved_index := dialog_index
	dialog_index = 0
	_fast_forward_setup(saved_index)
	# Start the scene
	SceneManager.transition_in()

func _input(event):
	# Toggle main menu with Escape
	if event.is_action_pressed("main_menu"):
		if menu_open:
			main_menu.close_menu()
		else:
			menu_open = true
			_sync_game_state()
			main_menu.open_menu()
		return

	# Don't process dialog input while menu is open
	if menu_open:
		return

	var line = dialog_lines[dialog_index]
	var has_choices = line.has("choices")
	if event.is_action_pressed("next_line") and not has_choices:
		if dialog_ui.animate_text:
			dialog_ui.skip_text_animation()
		else:
			if dialog_index < len(dialog_lines) - 1:
				dialog_index += 1
				next_sentence_sound.play()
				process_current_line()

func _sync_game_state() -> void:
	# Extract chapter_id from the file path (e.g. "res://story/chapter_1.json" -> "chapter_1")
	GameState.chapter_id = dialog_file.get_file().get_basename()
	GameState.dialogue_index = dialog_index
	GameState.choices_made = choices_made.duplicate()

func _on_menu_closed() -> void:
	menu_open = false
	# Refresh the displayed speaker name in case nicknames changed
	var line = dialog_lines[dialog_index]
	if line.has("speaker"):
		var character = Character.get_enum_from_string(line["speaker"])
		if character == Character.Name.PROTAGONIST:
			dialog_ui.speaker_name.text = GameState.player_name
		else:
			var default_name = Character.CHARACTER_DETAILS[character]["name"]
			dialog_ui.speaker_name.text = GameState.character_nicknames.get(default_name.to_lower(), default_name)

func _on_game_loaded(_slot: int) -> void:
	# Reload the scene to apply the loaded state
	# GameState has already been updated by SaveManager
	SceneManager.change_scene("res://scenes/main_scene.tscn")

func process_current_line():
	# Check if dialog_index is out of bounds
	if dialog_index >= dialog_lines.size() or dialog_index < 0:
		printerr("Error: dialog_index out of bounds: ", dialog_index)
		return

	# Extract current line
	var line = dialog_lines[dialog_index]

	# Check if this is the end of our scene
	if line.has("next_scene"):
		# Update data
		var next_scene = line["next_scene"]
		dialog_file = "res://story/" + next_scene + ".json" if !next_scene.is_empty() else ""
		transition_effect = line.get("transition", "fade")
		# Transition out
		SceneManager.transition_out(transition_effect)
		return

	# Check if we need to change the scene
	if line.has("location"):
		# Change the background
		var background_file = "res://assets/images/" + line["location"] + ".png"
		background.texture = load(background_file)
		# Proceed to the next line without waiting for user input
		dialog_index += 1
		process_current_line()
		return

	# Check if this is a goto command
	if line.has("goto"):
		# Update dialog_index and immediately process the new line
		dialog_index = get_anchor_position(line["goto"])
		process_current_line()
		return

	# Check if this is just an anchor declaration (not displayable content)
	if line.has("anchor"):
		# Proceed to the next line without waiting for user input
		dialog_index += 1
		process_current_line()
		return

	# Update character sprite accordingly, default to speaker if show_character is not present
	if line.has("show_character"):
		var character_name = Character.get_enum_from_string(line["show_character"])
		character_sprite.change_character(character_name, false, line.get("expression", ""))
	elif line.has("speaker"):
		var character_name = Character.get_enum_from_string(line["speaker"])
		character_sprite.change_character(character_name, true, line.get("expression", ""))

	if line.has("choices"):
		# Display choices
		dialog_ui.display_choices(line["choices"])
	elif line.has("text"):
		# Reading the line of dialog
		var speaker_name = Character.get_enum_from_string(line["speaker"])
		dialog_ui.change_line(speaker_name, line["text"])
	else:
		# No choice or line of dialog here
		# Which means we don't need to wait for user input
		dialog_index += 1
		process_current_line()
		return

func _fast_forward_setup(target_index: int) -> void:
	# Process setup commands (location, etc.) silently from the start
	# until we reach a line with a speaker, then jump to the target index
	while dialog_index < dialog_lines.size():
		var line = dialog_lines[dialog_index]
		if line.has("location"):
			background.texture = load("res://assets/images/" + line["location"] + ".png")
			dialog_index += 1
		elif line.has("speaker") or line.has("choices"):
			# We've set up the scene — now jump to saved position
			dialog_index = target_index
			return
		else:
			dialog_index += 1

func get_anchor_position(anchor: String):
	# Find the anchor entry with matching name
	for i in range(dialog_lines.size()):
		if dialog_lines[i].has("anchor") and dialog_lines[i]["anchor"] == anchor:
			return i

	# If we get here, the anchor wasn't found
	printerr("Error: Could not find anchor '" + anchor + "'")
	return null

func load_dialog(file_path):
	# Check if the file exists
	if not FileAccess.file_exists(file_path):
		printerr("Error: File does not exist: ", file_path)
		return null

	# Open the file
	var file = FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		printerr("Error: Failed to open file: ", file_path)
		return null

	# Read the content as text
	var content = file.get_as_text()

	# Parse the JSON
	var json_content = JSON.parse_string(content)

	# Check if parsing was successful
	if json_content == null:
		printerr("Error: Failed to parse JSON from file: ", file_path)
		return null

	# Return the dialog
	return json_content

func _on_text_animation_done():
	character_sprite.play_idle_animation()

func _on_choice_selected(anchor: String):
	choices_made.append(anchor)
	dialog_index = get_anchor_position(anchor)
	process_current_line()
	next_sentence_sound.play()

func _on_transition_out_completed():
	# Clear visuals so nothing carries over into the next scene
	character_sprite.hide_character()
	dialog_ui.reset()
	# Load new dialog (if it exists)
	if !dialog_file.is_empty():
		dialog_lines = load_dialog(dialog_file)
		dialog_index = 0
		_fast_forward_setup(dialog_index)
		# Now that we are done preparing the next scene, call SceneManager again
		SceneManager.transition_in(transition_effect)
	else:
		# End of the game
		print("End")

func _on_transition_in_completed():
	# Start processing dialog
	process_current_line()
