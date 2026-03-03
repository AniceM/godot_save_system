extends Node

# ============================================================================
# SettingsManager — Autoload singleton for user preferences via ConfigFile.
#
# Unlike save data (which tracks game progress per slot), settings are global
# preferences that apply regardless of which save the player loads.
# ConfigFile stores them in a human-readable INI-style format:
#
#   [display]
#   speaker_box_position="left"
#   speaker_box_color=Color(0.14, 0.37, 1, 0.59)
#
# ConfigFile is ideal for settings because:
#   - Human-readable and hand-editable (unlike binary FileAccess)
#   - Organized into [sections] with key=value pairs
#   - No security risk (unlike Resources, it can't execute code)
#   - Built-in support for common types (int, float, String, Color…)
# ============================================================================

# Path to the settings file. Stored in user:// alongside save data.
const SETTINGS_PATH: String = "user://settings.cfg"

# --- Display settings ---
# These two were previously in GameState/save data. They're really preferences
# (how the player wants the UI to look), not game progress, so they belong here.
var speaker_box_position: String = "left"
var speaker_box_color: Color = Color(0.137893, 0.371879, 0.999969, 0.588235)

func _ready() -> void:
	load_settings()

# ============================================================================
# PUBLIC API
# ============================================================================

# Save all settings to the config file.
func save_settings() -> void:
	# Create a new ConfigFile instance.
	# ConfigFile works with [sections] and keys, similar to .ini files.
	var config := ConfigFile.new()

	# set_value(section, key, value) stores a value under a section.
	# ConfigFile handles type serialization automatically — Color, int,
	# float, String, and more are all supported natively.
	config.set_value("display", "speaker_box_position", speaker_box_position)
	config.set_value("display", "speaker_box_color", speaker_box_color)

	# Save the config file to disk.
	var error := config.save(SETTINGS_PATH)
	if error != OK:
		push_error("SettingsManager: Failed to save settings: " + error_string(error))

# Load settings from the config file. Falls back to defaults if the file
# doesn't exist yet (first launch).
func load_settings() -> void:
	var config := ConfigFile.new()

	# config.load() returns an error code. If the file doesn't exist,
	# we simply keep the default values — no error needed.
	var error := config.load(SETTINGS_PATH)
	if error != OK:
		# File doesn't exist yet — that's fine, we'll use defaults.
		# A settings file will be created the first time save_settings() is called.
		return

	# get_value(section, key, default) reads a value from the config.
	# The third argument is the fallback if the key doesn't exist,
	# which protects us if we add new settings in a future update.
	speaker_box_position = config.get_value("display", "speaker_box_position", "left")
	speaker_box_color = config.get_value("display", "speaker_box_color", Color(0.137893, 0.371879, 0.999969, 0.588235))
