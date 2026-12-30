extends RefCounted
# Works out what the player will find in a container, and puts it in the tooltip.
#
# Vanilla rolls loot without checking that it fits. When a container is opened for
# the first time, items are placed one by one and whatever finds no room is deleted.
# A 7x3 mattress rolled into a 4x4 garbage pile, for example, is never seen. So an
# unopened container is measured by running that same placement here first.

var gameData := preload("res://Resources/GameData.tres")

var _lib
var _settings
var _cache := {}   # container instance id -> {key, items, cells, weight, capacity}


func _init(lib, settings) -> void:
	_lib = lib
	_settings = settings


func forget_all() -> void:
	_cache.clear()


func forget(container) -> void:
	_cache.erase(container.get_instance_id())


# The player closed the container.
func on_storage_post(_grid) -> void:
	_cache.erase(_lib._caller.get_instance_id())


# {items: number of items, cells: grid cells used, weight: kg, capacity: grid cells}
func of(container) -> Dictionary:
	# NPCs add and take single items, which always changes the size.
	var slots: Array = container.storage if container.storaged else container.loot
	var key := [container.storaged, slots.size()]
	var id: int = container.get_instance_id()
	var known = _cache.get(id)
	if known != null and known.key == key:
		return known

	var grid := _grid_size(container.containerSize)
	var visible_slots := slots if container.storaged else _that_fit(slots, grid)
	var result := {"key": key, "items": 0, "cells": 0, "weight": 0.0, "capacity": grid.x * grid.y}
	for slot in visible_slots:
		if slot == null or slot.itemData == null:
			continue
		var size := _item_size(slot.itemData)
		result.items += 1
		result.cells += size.x * size.y
		result.weight += _weight(slot)
	_cache[id] = result
	return result


# Not opened by the player yet. Furniture is the player's own.
func is_unchecked(container) -> bool:
	return not container.storaged and not container.furniture


# --- Vanilla's placement (Grid.CreateContainerGrid, Grid.Spawn, Interface.AutoPlace) ---

func _grid_size(size: Vector2) -> Vector2i:
	return Vector2i(int(clampf(size.x, 4, 8)), int(clampf(size.y, 1, 13)))


func _item_size(item) -> Vector2i:
	return Vector2i(maxi(int(item.size.x), 1), maxi(int(item.size.y), 1))


func _that_fit(slots: Array, grid: Vector2i) -> Array:
	var used := {}
	var placed := []
	for slot in slots:
		if slot == null or slot.itemData == null:
			continue
		var size := _item_size(slot.itemData)
		if _place(used, grid, size) or _place(used, grid, Vector2i(size.y, size.x)):
			placed.append(slot)
	return placed


# First free spot, row by row.
func _place(used: Dictionary, grid: Vector2i, size: Vector2i) -> bool:
	for y in range(grid.y - size.y + 1):
		for x in range(grid.x - size.x + 1):
			if _is_free(used, x, y, size):
				for cx in range(x, x + size.x):
					for cy in range(y, y + size.y):
						used[Vector2i(cx, cy)] = true
				return true
	return false


func _is_free(used: Dictionary, x: int, y: int, size: Vector2i) -> bool:
	for cx in range(x, x + size.x):
		for cy in range(y, y + size.y):
			if used.has(Vector2i(cx, cy)):
				return false
	return true


# Same formula as Item.Weight(), which needs an inventory item to run on.
func _weight(slot) -> float:
	var item = slot.itemData
	var weight: float = item.weight
	if item.type == "Ammo" and item.defaultAmount > 0:
		weight *= float(slot.amount) / item.defaultAmount
	elif item.subtype == "Magazine" and not item.compatible.is_empty():
		weight += _rounds_weight(item.compatible[0], slot.amount)
	elif item.type == "Weapon" and "ammo" in item:
		weight += _rounds_weight(item.ammo, slot.amount + (1 if slot.chamber else 0))
	for nested in slot.nested:
		if nested != null:
			weight += nested.weight
	return weight


func _rounds_weight(ammo, amount: int) -> float:
	if ammo == null or ammo.defaultAmount <= 0:
		return 0.0
	return float(ammo.weight) / ammo.defaultAmount * amount


# --- Tooltip -------------------------------------------------------------------------

# Vanilla has just written "Name [Open]" or "Name [Locked]".
func on_update_tooltip_post() -> void:
	var container = _lib._caller
	if container.locked or not _settings.shows_text():
		return
	if gameData.shelter and not _settings.text_in_shelters:
		return
	var text := describe(container)
	if text != "":
		gameData.tooltip = "%s [%s]" % [container.containerName, text]


func describe(container) -> String:
	if _settings.unchecked and is_unchecked(container):
		return "Unchecked"
	var contents := of(container)
	if contents.items == 0:
		return "Empty"
	var parts := PackedStringArray()
	if _settings.show_count:
		parts.append("%d item%s" % [contents.items, "" if contents.items == 1 else "s"])
	if _settings.show_weight:
		parts.append("%.1f kg" % contents.weight)
	if _settings.show_percent:
		parts.append("%d%% full" % clampi(roundi(100.0 * contents.cells / contents.capacity), 1, 100))
	return ", ".join(parts)
