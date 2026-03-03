extends Control

signal menu_closed

# UI panels
@onready var main_menu_panel: PanelContainer = %MainMenuPanel
@onready var save_load_panel: PanelContainer = %SaveLoadPanel

# Nickname inputs
@onready var protagonist_name_input: LineEdit = %ProtagonistNameInput
@onready var phoenix_name_input: LineEdit = %PhoenixNameInput
@onready var trucy_name_input: LineEdit = %TrucyNameInput

# UI settings
@onready var color_picker_button: ColorPickerButton = %ColorPickerButton
@onready var position_option_button: OptionButton = %PositionOptionButton

# Action buttons
@onready var save_button: Button = %SaveButton
@onready var load_button: Button = %LoadButton
@onready var back_button: Button = %BackButton
@onready var quit_button: Button = %QuitButton

# Save/Load panel elements
@onready var save_load_title: Label = %SaveLoadTitle
@onready var slot_buttons: Array[Button] = [%Slot1Button, %Slot2Button, %Slot3Button]
@onready var save_back_button: Button = %SaveBackButton

# Whether the save/load panel is in "save" or "load" mode
var is_save_mode: bool = true

# Reference to the dialog UI (set by main_scene when menu opens)
var dialog_ui: Control

const FADE_TIME: float = 0.2

func _ready() -> void:
	hide()
	save_load_panel.hide()
	_connect_signals()

func _connect_signals() -> void:
	# Nickname inputs — apply changes immediately
	protagonist_name_input.text_changed.connect(_on_protagonist_name_changed)
	phoenix_name_input.text_changed.connect(_on_phoenix_name_changed)
	trucy_name_input.text_changed.connect(_on_trucy_name_changed)
	# UI settings
	color_picker_button.color_changed.connect(_on_color_changed)
	position_option_button.item_selected.connect(_on_position_selected)
	# Action buttons
	save_button.pressed.connect(_on_save_pressed)
	load_button.pressed.connect(_on_load_pressed)
	back_button.pressed.connect(_on_back_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	# Save/Load panel
	save_back_button.pressed.connect(_on_save_back_pressed)
	for i in slot_buttons.size():
		slot_buttons[i].pressed.connect(_on_slot_pressed.bind(i))

func open_menu() -> void:
	# Sync UI with current GameState values
	protagonist_name_input.text = GameState.player_name
	phoenix_name_input.text = GameState.character_nicknames.get("phoenix", "Phoenix")
	trucy_name_input.text = GameState.character_nicknames.get("trucy", "Trucy")
	color_picker_button.color = SettingsManager.speaker_box_color
	# Set position dropdown to match current state
	position_option_button.selected = 0 if SettingsManager.speaker_box_position == "left" else 1
	# Fade in
	modulate.a = 0.0
	show()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, FADE_TIME)

func close_menu() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, FADE_TIME)
	tween.tween_callback(func():
		hide()
		save_load_panel.hide()
		main_menu_panel.show()
		menu_closed.emit()
	)

# ---- Nickname handlers ----

func _on_protagonist_name_changed(new_text: String) -> void:
	GameState.player_name = new_text if not new_text.is_empty() else "Protagonist"
	if dialog_ui:
		dialog_ui.player_name = GameState.player_name

func _on_phoenix_name_changed(new_text: String) -> void:
	if not new_text.is_empty():
		GameState.character_nicknames["phoenix"] = new_text
	else:
		GameState.character_nicknames.erase("phoenix")
	if dialog_ui:
		dialog_ui.character_nicknames = GameState.character_nicknames

func _on_trucy_name_changed(new_text: String) -> void:
	if not new_text.is_empty():
		GameState.character_nicknames["trucy"] = new_text
	else:
		GameState.character_nicknames.erase("trucy")
	if dialog_ui:
		dialog_ui.character_nicknames = GameState.character_nicknames

# ---- UI settings handlers ----

func _on_color_changed(color: Color) -> void:
	SettingsManager.speaker_box_color = color
	SettingsManager.save_settings()
	if dialog_ui:
		dialog_ui.set_speaker_color(color)

func _on_position_selected(index: int) -> void:
	var key := "left" if index == 0 else "right"
	SettingsManager.speaker_box_position = key
	SettingsManager.save_settings()
	if dialog_ui:
		dialog_ui.set_speaker_position(key)

# ---- Save/Load panel ----

func _on_save_pressed() -> void:
	is_save_mode = true
	_show_save_load_panel("Save")

func _on_load_pressed() -> void:
	is_save_mode = false
	_show_save_load_panel("Load")

func _show_save_load_panel(title: String) -> void:
	save_load_title.text = title
	_update_slot_buttons()
	main_menu_panel.hide()
	save_load_panel.modulate.a = 0.0
	save_load_panel.show()
	var tween := create_tween()
	tween.tween_property(save_load_panel, "modulate:a", 1.0, FADE_TIME)

func _on_save_back_pressed() -> void:
	save_load_panel.hide()
	main_menu_panel.show()

func _on_slot_pressed(slot: int) -> void:
	if is_save_mode:
		SaveManager.save_game(slot)
		_update_slot_buttons()
	else:
		if SaveManager.load_game(slot):
			close_menu()
			# main_scene listens to SaveManager.game_loaded to reload state

func _update_slot_buttons() -> void:
	for i in slot_buttons.size():
		var info = SaveManager.get_save_info(i)
		if info.is_empty():
			slot_buttons[i].text = "Empty"
		else:
			var chapter: String = info.get("chapter_id", "Unknown")
			var timestamp: String = info.get("timestamp", "")
			slot_buttons[i].text = chapter.capitalize() + " — " + timestamp

# ---- Action buttons ----

func _on_back_pressed() -> void:
	close_menu()

func _on_quit_pressed() -> void:
	close_menu()
	SceneManager.transition_out()
	SceneManager.transition_out_completed.connect(
		func(): SceneManager.change_scene("res://scenes/title_screen.tscn"),
		CONNECT_ONE_SHOT
	)
