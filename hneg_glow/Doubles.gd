extends RefCounted
# Removes containers the map has placed twice.
#
# Some vanilla garbage piles are two identical containers in exactly the same place
# (in Khrushchevka_Staircase_A.tscn, for example). They look like one pile, but each
# has its own loot and the player can only aim at one of them, so a pile can be
# highlighted for loot that opening it doesn't show. One of the two is removed here,
# and its loot is kept if the other one has none.

var gameData := preload("res://Resources/GameData.tres")

var _settings
var _contents
var _new_containers := false


func _init(settings, contents) -> void:
	_settings = settings
	_contents = contents


# Only takes note: spawned objects are moved into place after their _ready.
func on_container_ready_post() -> void:
	_new_containers = true


# Called ten times a second. Does its work once, after containers have been added.
func update(map: Node, list_containers: Callable) -> void:
	if not _new_containers or map == null or gameData.interface:
		return
	_new_containers = false
	# Shelters hold the player's own furniture. Never touch that.
	if not _settings.fix_doubles or gameData.shelter or map.get("mapType") == "Shelter":
		return

	var first_at := {}
	var removed := 0
	for container in list_containers.call():
		if not _is_candidate(container):
			continue
		var place := _place_of(container)
		if not first_at.has(place):
			first_at[place] = container
			continue
		var kept = first_at[place]
		if _contents.of(kept).items == 0 and _contents.of(container).items > 0:
			kept.loot = container.loot
			_contents.forget(kept)
		container.queue_free()
		removed += 1
	if removed > 0:
		print("[hneg_glow] Removed %d containers placed twice by the map" % removed)


func _is_candidate(container) -> bool:
	return container.is_inside_tree() and not container.is_queued_for_deletion() \
			and container.scene_file_path != "" and container.is_visible_in_tree() \
			and not container.storaged and not container.locked \
			and not container.furniture and not container.has_node("Furniture")


# The same for two containers only if they are the same scene, in the same place,
# turned the same way and equally large. Rounded to a centimetre.
func _place_of(container) -> Array:
	var t: Transform3D = container.global_transform
	var place := [container.scene_file_path]
	for v in [t.origin, t.basis.x, t.basis.y, t.basis.z]:
		place.append(Vector3i((v * 100.0).round()))
	return place
