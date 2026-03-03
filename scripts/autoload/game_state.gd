extends Node

# Player name displayed for the protagonist speaker
var player_name: String = "Protagonist"
# Current story JSON filename (without path or extension)
var chapter_id: String = "chapter_1"
# Current line index in the story JSON array
var dialogue_index: int = 0
# History of player choices (anchor names)
var choices_made: Array[String] = []
# Custom display names for characters
var character_nicknames: Dictionary = {}

# Default values for reset
const DEFAULTS: Dictionary = {
	"player_name": "Protagonist",
	"chapter_id": "chapter_1",
	"dialogue_index": 0,
}

func reset() -> void:
	player_name = DEFAULTS["player_name"]
	chapter_id = DEFAULTS["chapter_id"]
	dialogue_index = 0
	choices_made = []
	character_nicknames = {}

func to_dict() -> Dictionary:
	return {
		"save_version": 2,
		"player_name": player_name,
		"chapter_id": chapter_id,
		"dialogue_index": dialogue_index,
		"choices_made": choices_made.duplicate(),
		"character_nicknames": character_nicknames.duplicate(),
		"timestamp": Time.get_datetime_string_from_system(),
	}

func from_dict(data: Dictionary) -> void:
	player_name = data.get("player_name", DEFAULTS["player_name"])
	chapter_id = data.get("chapter_id", DEFAULTS["chapter_id"])
	dialogue_index = data.get("dialogue_index", 0)
	choices_made.assign(data.get("choices_made", []))
	character_nicknames = data.get("character_nicknames", {})
