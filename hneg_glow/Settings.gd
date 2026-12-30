extends RefCounted
# Settings with their defaults, and the Mod Configuration Menu (MCM) page.
# MCM is optional: without it the defaults below are used.

signal changed

const MOD_ID := "hneg_glow"
const MCM_CONFIG := "res://ModConfigurationMenu/Scripts/MCM_Config.gd"
const TOGGLE_ACTION := "hneg_glow_toggle"   # MCM registers the key under this input action
const TOGGLE_KEY := KEY_F7

var enabled := true
var light_only := false
var in_shelters := false
var npc_delay := 10.0            # seconds

var style := "outline"
var brightness := 0.6
var thickness := 3.0             # millimetres
var item_distance := 15.0        # metres
var container_distance := 10.0

var by_rarity := true
var color_common := Color(1.0, 1.0, 1.0)
var color_rare := Color(1.0, 0.1, 0.1)
var color_legendary := Color(0.65, 0.1, 1.0)
var color_container := Color(1.0, 0.7, 0.2)

var container_mode := "both"
var unchecked := false
var corpses := true
var show_count := true
var show_weight := true
var show_percent := true
var text_in_shelters := true
var fix_doubles := true

var _menu_pos := 0


func highlights_containers() -> bool:
	return container_mode != "text"


func shows_text() -> bool:
	return container_mode != "highlight"


func setup() -> void:
	if not ResourceLoader.exists(MCM_CONFIG):
		print("[hneg_glow] MCM not found, using default settings")
		var key := InputEventKey.new()
		key.physical_keycode = TOGGLE_KEY
		InputMap.add_action(TOGGLE_ACTION)
		InputMap.action_add_event(TOGGLE_ACTION, key)
		changed.emit()
		return

	var mcm = load(MCM_CONFIG).new(MOD_ID, "h- Stuff: GLOW",
			"Highlights loose loot and containers, and shows what is in them.", _on_saved)
	_menu_pos = 0

	var category := "General"
	mcm.CreateBoolValue("enabled", "Highlighting", "Highlight loot and containers. The toggle key switches this too, until the next start or save here.", enabled) \
			.setCategory(category).setMenuPos(_next())
	mcm.CreateKeycodeValue(TOGGLE_ACTION, "Toggle key", "Turns highlighting on and off in game.", TOGGLE_KEY, 0) \
			.setCategory(category).setMenuPos(_next())
	mcm.CreateBoolValue("light_only", "Only with flashlight or NVG", "Highlight only what you point an active flashlight or night vision at.", light_only) \
			.setCategory(category).setMenuPos(_next())
	mcm.CreateBoolValue("in_shelters", "Highlight in shelters", "Also highlight items and furniture in your shelters.", in_shelters) \
			.setCategory(category).setMenuPos(_next())
	mcm.CreateFloatValue("npc_delay", "Delay after a kill (s)", "How long until a dead NPC's body, gun and backpack are highlighted. They can be looted right away.", npc_delay) \
			.setMinRange(0.0).setMaxRange(60.0).setStep(1.0) \
			.setCategory(category).setMenuPos(_next())

	category = "Look"
	mcm.CreateDropdownValue("style", "Style", "How things are highlighted.", style, {
				"outline": "Outline",
				"pulse": "Pulsing outline",
				"rainbow": "Rainbow outline (ignores colours)",
				"glow": "Glow",
				"glint": "Glint",
			}).setCategory(category).setMenuPos(_next())
	mcm.CreateFloatValue("brightness", "Brightness", "Strength of the highlight.", brightness) \
			.setMinRange(0.05).setMaxRange(3.0).setStep(0.05) \
			.setCategory(category).setMenuPos(_next())
	mcm.CreateFloatValue("thickness", "Outline thickness (mm)", "For the outline styles.", thickness) \
			.setMinRange(0.5).setMaxRange(15.0).setStep(0.5) \
			.setCategory(category).setMenuPos(_next())
	mcm.CreateFloatValue("item_distance", "Loose loot distance (m)", "The game itself stops drawing small items at 25 m.", item_distance) \
			.setMinRange(1.0).setMaxRange(25.0).setStep(0.5) \
			.setCategory(category).setMenuPos(_next())
	mcm.CreateFloatValue("container_distance", "Container distance (m)", "How close a container must be to be highlighted.", container_distance) \
			.setMinRange(1.0).setMaxRange(50.0).setStep(0.5) \
			.setCategory(category).setMenuPos(_next())

	category = "Colours"
	mcm.CreateBoolValue("by_rarity", "Colour by rarity", "When off, all loose loot uses the Common colour.", by_rarity) \
			.setCategory(category).setMenuPos(_next())
	mcm.CreateColorValue("color_common", "Common", "", color_common) \
			.setCategory(category).setMenuPos(_next())
	mcm.CreateColorValue("color_rare", "Rare", "", color_rare) \
			.setCategory(category).setMenuPos(_next())
	mcm.CreateColorValue("color_legendary", "Legendary", "", color_legendary) \
			.setCategory(category).setMenuPos(_next())
	mcm.CreateColorValue("color_container", "Containers", "", color_container) \
			.setCategory(category).setMenuPos(_next())

	category = "Containers"
	mcm.CreateDropdownValue("container_mode", "Containers with loot", "Highlight them, show their contents when you look at them, or both.", container_mode, {
				"both": "Highlight and text",
				"highlight": "Highlight only",
				"text": "Text only",
			}).setCategory(category).setMenuPos(_next())
	mcm.CreateBoolValue("unchecked", "Hide contents until opened", "Containers you have not opened yet show as Unchecked, and are highlighted whether or not they hold anything.", unchecked) \
			.setCategory(category).setMenuPos(_next())
	mcm.CreateBoolValue("corpses", "Include corpses", "Treat dead bodies as containers.", corpses) \
			.setCategory(category).setMenuPos(_next())
	mcm.CreateBoolValue("show_count", "Text: item count", "", show_count) \
			.setCategory(category).setMenuPos(_next())
	mcm.CreateBoolValue("show_weight", "Text: weight", "", show_weight) \
			.setCategory(category).setMenuPos(_next())
	mcm.CreateBoolValue("show_percent", "Text: how full", "", show_percent) \
			.setCategory(category).setMenuPos(_next())
	mcm.CreateBoolValue("text_in_shelters", "Text in shelters", "Show the contents text on your own furniture too.", text_in_shelters) \
			.setCategory(category).setMenuPos(_next())
	mcm.CreateBoolValue("fix_doubles", "Fix doubled containers", "Some garbage piles are two piles in the same spot, and only one can be opened. Removes the extra one and keeps its loot if the other is empty. Applies when a map loads.", fix_doubles) \
			.setCategory(category).setMenuPos(_next())
	mcm.RegisterMod()

	# MCM only calls back when the player saves, so read the stored values now.
	var config := ConfigFile.new()
	config.load("user://MCM/%s/%s.ini" % [MOD_ID, mcm.McmHelpers.CurrentModLoaderProfile])
	_on_saved(config)


func _next() -> int:
	_menu_pos += 1
	return _menu_pos


# Every setting is stored under its variable name, in a section named after its type.
func _on_saved(config: ConfigFile) -> void:
	for section in ["Bool", "Float", "Dropdown", "Color"]:
		if not config.has_section(section):
			continue
		for key in config.get_section_keys(section):
			var entry = config.get_value(section, key)
			if key in self and entry is Dictionary and entry.has("value"):
				set(key, entry["value"])
	changed.emit()
