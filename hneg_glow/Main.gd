extends Node
# h- Stuff: GLOW (Generic Loot Outlining Widget)
#
#   - Highlights loose loot near the player, coloured by rarity.
#   - Highlights containers that have something in them, and shows what is
#     inside (item count, weight, how full) in the container's tooltip.
#   - Removes containers the map has placed twice in the same spot.
#
# Hook names must be LITERAL lowercase strings in .hook("...") calls: the mod
# loader scans this file's text at startup to decide which vanilla methods to wrap.
#
# Files:
#   Settings.gd     settings and the Mod Configuration Menu page
#   Highlighter.gd  tracks loot and containers, switches highlights on and off
#   Contents.gd     what is in a container, and the tooltip text
#   Doubles.gd      removes containers placed twice

const Settings := preload("./Settings.gd")
const Highlighter := preload("./Highlighter.gd")
const Contents := preload("./Contents.gd")
const Doubles := preload("./Doubles.gd")

const UPDATE_INTERVAL := 0.1   # seconds

var gameData := preload("res://Resources/GameData.tres")

var _settings
var _contents
var _highlighter
var _doubles
var _since_update := 0.0


func _ready() -> void:
	if not Engine.has_meta("RTVModLib"):
		push_warning("[hneg_glow] Mod loader API not available, mod disabled")
		set_process(false)
		set_process_input(false)
		return
	var lib = Engine.get_meta("RTVModLib")

	_settings = Settings.new()
	_contents = Contents.new(lib, _settings)
	_highlighter = Highlighter.new(lib, _settings, _contents)
	_doubles = Doubles.new(_settings, _contents)
	_settings.changed.connect(_highlighter.refresh_materials)
	_settings.setup()

	lib.hook("pickup-_ready-post", _highlighter.on_pickup_ready_post)
	lib.hook("lootcontainer-_ready-post", _highlighter.on_container_ready_post)
	lib.hook("lootcontainer-_ready-post", _doubles.on_container_ready_post)
	lib.hook("lootcontainer-storage-post", _contents.on_storage_post)
	lib.hook("lootcontainer-updatetooltip-post", _contents.on_update_tooltip_post)


func _process(delta: float) -> void:
	_since_update += delta
	if _since_update < UPDATE_INTERVAL:
		return
	var elapsed := _since_update
	_since_update = 0.0
	var map := get_node_or_null("/root/Map")
	_doubles.update(map, _highlighter.containers)
	_highlighter.update(get_viewport().get_camera_3d(), map, elapsed)


func _input(event: InputEvent) -> void:
	if gameData.menu or gameData.settings or not InputMap.has_action(Settings.TOGGLE_ACTION):
		return
	if event.is_action_pressed(Settings.TOGGLE_ACTION):
		_settings.enabled = not _settings.enabled
		Loader.Message("Loot highlight " + ("on" if _settings.enabled else "off"), Color.GREEN)
