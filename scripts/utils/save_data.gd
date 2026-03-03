# SaveData is a Resource class used by the Resource save method.
# Each @export variable maps directly to a field in our game state.
# When saved as .tres, Godot serializes all these fields automatically —
# including complex types like Dictionary — with no manual conversion needed.
class_name SaveData
extends Resource

# Version number for future save migration support.
# If we ever change the save format, we can check this to upgrade old saves.
@export var save_version: int = 2

# The player's chosen name, displayed as the protagonist's speaker name.
@export var player_name: String = "Protagonist"

# Which story chapter the player is currently in (e.g. "chapter_1").
# This tells us which JSON file to load when restoring the game.
@export var chapter_id: String = "chapter_1"

# The exact line index in the story JSON array.
# Combined with chapter_id, this pinpoints exactly where the player left off.
@export var dialogue_index: int = 0

# Every choice the player made, stored as anchor names.
# This lets us reconstruct the player's path through branching dialogue.
@export var choices_made: Array[String] = []

# Custom display names for characters.
# e.g. {"phoenix": "Nick", "trucy": "Truce"}
# Dictionaries serialize easily in all three methods, but JSON silently
# converts any int values to floats — a subtle gotcha to watch for.
@export var character_nicknames: Dictionary = {}

# When this save file was created.
# Displayed in the save slot UI so the player knows which save is which.
@export var timestamp: String = ""
