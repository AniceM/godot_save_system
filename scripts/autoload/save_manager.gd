extends Node

# ============================================================================
# SaveManager — Autoload singleton that handles all saving and loading.
#
# This manager supports three different save methods, toggled via an enum:
#   - JSONFILE: Human-readable .json files (requires manual type conversion)
#   - FILEACCESS: Binary .dat files using store_var/get_var (secure by default)
#   - RESOURCE: Godot .tres files using ResourceSaver/ResourceLoader (easiest)
#
# ============================================================================

# Emitted after a successful save, with the slot number.
signal game_saved(slot: int)
# Emitted after a successful load, with the slot number.
signal game_loaded(slot: int)

# The three save methods we're comparing in this tutorial.
enum SaveMethod {JSONFILE, FILEACCESS, RESOURCE}

# Change this variable to switch which save method is used.
# In the video, we'll change this and show how each method works.
@export var method: SaveMethod = SaveMethod.JSONFILE

# Base directory where all save files are stored.
# We use user:// because res:// is read-only in exported projects.
const SAVE_DIR: String = "user://saves/"

# Number of save slots available to the player.
const MAX_SLOTS: int = 3

# Current save format version. Increment this when the save structure changes,
# then add migration logic in _migrate_save_data() to upgrade old saves.
const CURRENT_SAVE_VERSION: int = 2

func _ready() -> void:
	# Ensure the saves directory exists when the game starts.
	# make_dir_recursive_absolute creates parent directories too if needed.
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)

# ============================================================================
# PUBLIC API
# ============================================================================

# Save the current game state to the given slot (0-indexed).
# Reads all data from the GameState autoload and writes it to a file
# using whichever method is currently selected.
func save_game(slot: int) -> void:
	match method:
		SaveMethod.JSONFILE:
			_save_json(slot)
		SaveMethod.FILEACCESS:
			_save_fileaccess(slot)
		SaveMethod.RESOURCE:
			_save_resource(slot)
	game_saved.emit(slot)

# Load game state from the given slot (0-indexed).
# Reads the file and writes all data back into the GameState autoload.
# Returns true if the load succeeded, false otherwise.
func load_game(slot: int) -> bool:
	var success: bool = false
	match method:
		SaveMethod.JSONFILE:
			success = _load_json(slot)
		SaveMethod.FILEACCESS:
			success = _load_fileaccess(slot)
		SaveMethod.RESOURCE:
			success = _load_resource(slot)
	if success:
		game_loaded.emit(slot)
	return success

# Check whether a save file exists for the given slot.
# Only checks the extension used by the current save method.
func has_save(slot: int) -> bool:
	match method:
		SaveMethod.JSONFILE:
			return FileAccess.file_exists(_get_path(slot, "json"))
		SaveMethod.FILEACCESS:
			return FileAccess.file_exists(_get_path(slot, "dat"))
		SaveMethod.RESOURCE:
			return ResourceLoader.exists(_get_path(slot, "tres"))
	return false

# Get display info for a save slot (used by the UI to show slot details).
# Returns a dictionary with "chapter_id" and "timestamp", or empty if no save.
# Only reads the format used by the current save method, so the UI always
# reflects what would actually be loaded.
func get_save_info(slot: int) -> Dictionary:
	match method:
		SaveMethod.JSONFILE:
			var path := _get_path(slot, "json")
			if FileAccess.file_exists(path):
				var file := FileAccess.open(path, FileAccess.READ)
				if file:
					var data = JSON.parse_string(file.get_as_text())
					if data is Dictionary:
						return {"chapter_id": data.get("chapter_id", ""), "timestamp": data.get("timestamp", "")}
		SaveMethod.FILEACCESS:
			var path := _get_path(slot, "dat")
			if FileAccess.file_exists(path):
				var file := FileAccess.open(path, FileAccess.READ)
				if file:
					var data = file.get_var()
					if data is Dictionary:
						return {"chapter_id": data.get("chapter_id", ""), "timestamp": data.get("timestamp", "")}
		SaveMethod.RESOURCE:
			var path := _get_path(slot, "tres")
			if ResourceLoader.exists(path):
				var res = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
				if res is SaveData:
					return {"chapter_id": res.chapter_id, "timestamp": res.timestamp}
	return {}

# Delete the save file for a given slot (all formats).
func delete_save(slot: int) -> void:
	for ext in ["json", "dat", "tres"]:
		var path := _get_path(slot, ext)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

# ============================================================================
# PATH HELPER
# ============================================================================

# Build the full file path for a given slot and extension.
# Example: _get_path(0, "json") => "user://saves/slot_0.json"
func _get_path(slot: int, extension: String) -> String:
	return SAVE_DIR + "slot_%d.%s" % [slot, extension]

# ============================================================================
# JSON METHOD
# ============================================================================
# JSON produces human-readable save files that can be opened in any text editor.
# The downside is that JSON only supports basic types (strings, numbers, arrays,
# objects). JSON also doesn't distinguish between int and float — all numbers
# are floats.
# ============================================================================

func _save_json(slot: int) -> void:
	# Get all game state as a dictionary.
	var data: Dictionary = GameState.to_dict()

	# Convert the dictionary to a JSON string.
	# The second argument adds indentation for readability (2 spaces).
	var json_string: String = JSON.stringify(data, "  ")

	# Open the file for writing. FileAccess.open() returns null on failure.
	var file := FileAccess.open(_get_path(slot, "json"), FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: Failed to open JSON file for writing: " + error_string(FileAccess.get_open_error()))
		return

	# Write the JSON string to the file.
	# The file closes automatically when it goes out of scope in Godot 4.
	file.store_string(json_string)

func _load_json(slot: int) -> bool:
	var path := _get_path(slot, "json")

	# Always check if the file exists before trying to open it.
	if not FileAccess.file_exists(path):
		push_warning("SaveManager: No JSON save file found at " + path)
		return false

	# Open the file for reading.
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("SaveManager: Failed to open JSON file for reading: " + error_string(FileAccess.get_open_error()))
		return false

	# Read the entire file as a string and parse it as JSON.
	var json_string: String = file.get_as_text()
	var data = JSON.parse_string(json_string)

	# JSON.parse_string() returns null if parsing fails.
	if data == null or not data is Dictionary:
		push_error("SaveManager: Failed to parse JSON save file")
		return false

	# JSON doesn't distinguish int from float — dialogue_index comes back as float.
	# We need to explicitly cast it back to int.
	if data.has("dialogue_index"):
		data["dialogue_index"] = int(data["dialogue_index"])

	# If the save is from an older version, upgrade it before applying.
	if data.get("save_version", 1) < CURRENT_SAVE_VERSION:
		data = _migrate_save_data(data)

	# Apply the loaded data to GameState.
	GameState.from_dict(data)
	return true

# ============================================================================
# FILEACCESS (BINARY) METHOD
# ============================================================================
# FileAccess with store_var()/get_var() saves data in Godot's binary format.
# This is secure by default — it won't execute code when loading, unlike Resources.
# It handles all Godot types (Vector2, Color, etc.) natively with no conversion.
# The trade-off: the files are binary and can't be read or edited by hand.
# ============================================================================

func _save_fileaccess(slot: int) -> void:
	# Get all game state as a dictionary.
	var data: Dictionary = GameState.to_dict()

	# Open the file for writing in binary mode.
	var file := FileAccess.open(_get_path(slot, "dat"), FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: Failed to open binary file for writing: " + error_string(FileAccess.get_open_error()))
		return

	# store_var() serializes the entire dictionary into Godot's binary format
	# in a single call. No manual type conversion needed.
	file.store_var(data)
	# File closes automatically when it goes out of scope.

func _load_fileaccess(slot: int) -> bool:
	var path := _get_path(slot, "dat")

	if not FileAccess.file_exists(path):
		push_warning("SaveManager: No binary save file found at " + path)
		return false

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("SaveManager: Failed to open binary file for reading: " + error_string(FileAccess.get_open_error()))
		return false

	# get_var() deserializes the data back into its original types.
	# By default, get_var() does NOT allow objects (only data types),
	# which means it's safe from code execution attacks.
	var data = file.get_var()

	if not data is Dictionary:
		push_error("SaveManager: Binary save file did not contain a valid dictionary")
		return false

	# If the save is from an older version, upgrade it before applying.
	if data.get("save_version", 1) < CURRENT_SAVE_VERSION:
		data = _migrate_save_data(data)

	# Apply the loaded data directly — no type conversion needed.
	GameState.from_dict(data)
	return true

# ============================================================================
# RESOURCE METHOD
# ============================================================================
# Resources are the most "Godot-native" approach. We define a SaveData class
# extending Resource with @export variables, and Godot handles all serialization.
# It's the least code and supports all types, including nested Resources.
#
# SECURITY WARNING: .tres files can contain embedded scripts. If a player
# replaces their save file with a malicious one, it could execute arbitrary code
# when loaded. For single-player games where only the player edits their own saves,
# this is usually fine. For shared/downloaded saves, use the Safe Resource Loader addon.
# ============================================================================

func _save_resource(slot: int) -> void:
	# Create a new SaveData resource and populate it from GameState.
	var save := SaveData.new()
	save.save_version = CURRENT_SAVE_VERSION
	save.player_name = GameState.player_name
	save.chapter_id = GameState.chapter_id
	save.dialogue_index = GameState.dialogue_index
	save.choices_made = GameState.choices_made.duplicate()
	save.character_nicknames = GameState.character_nicknames.duplicate()
	save.timestamp = Time.get_datetime_string_from_system()

	# ResourceSaver.save() writes the resource to disk as a .tres file.
	# The .tres format is human-readable text — you can open it in any editor.
	# All @export variables are serialized automatically.
	var error := ResourceSaver.save(save, _get_path(slot, "tres"))
	if error != OK:
		push_error("SaveManager: Failed to save resource: " + error_string(error))

func _load_resource(slot: int) -> bool:
	var path := _get_path(slot, "tres")

	# ResourceLoader.exists() checks if a resource file exists at the path.
	if not ResourceLoader.exists(path):
		push_warning("SaveManager: No resource save file found at " + path)
		return false

	# ResourceLoader.load() reads the .tres file and reconstructs the Resource.
	# CACHE_MODE_IGNORE is critical here — without it, Godot might return a
	# cached (stale) version from memory instead of reading the actual file.
	var save = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)

	# Verify we got a valid SaveData resource back.
	if not save is SaveData:
		push_error("SaveManager: Resource at " + path + " is not a valid SaveData")
		return false

	# Copy all fields from the SaveData resource into GameState.
	# No type conversion needed — everything is already the correct type.
	GameState.player_name = save.player_name
	GameState.chapter_id = save.chapter_id
	GameState.dialogue_index = save.dialogue_index
	GameState.choices_made = save.choices_made.duplicate()
	GameState.character_nicknames = save.character_nicknames.duplicate()
	return true

# ============================================================================
# MIGRATION
# ============================================================================
# Upgrades a save dictionary from an older version to CURRENT_SAVE_VERSION.
# Only called when the loaded file's save_version is below the current one.
# Add a new `if version < X` block here each time the save format changes.
# ============================================================================

func _migrate_save_data(data: Dictionary) -> Dictionary:
	var version: int = data.get("save_version", 1)

	# v1 -> v2: speaker_box_position and speaker_box_color were removed.
	# We just discard them — from_dict() would have ignored them anyway,
	# but erasing them here keeps the data clean.
	if version < 2:
		data.erase("speaker_box_position")
		data.erase("speaker_box_color")
		data["save_version"] = 2

	return data
