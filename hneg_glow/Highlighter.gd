extends RefCounted
# Keeps a list of the loot and containers on the map, and switches a highlight on
# for those in range. The highlight is a material overlay on the object's own
# meshes: no extra nodes, and nothing to do for objects whose state doesn't change.
#
# Only things the player can actually take or open are highlighted. Vanilla
# disables the collision of everything else (weapons and gear of living NPCs, their
# loot, goods on display at traders), so that is what is checked. Vehicles and
# other physics objects are not Pickups and never get on the list.

const Outline := preload("./shaders/outline.gdshader")
const Surface := preload("./shaders/surface.gdshader")
const SilhouetteMask := preload("./shaders/silhouette_mask.gdshader")
const Silhouette := preload("./shaders/silhouette.gdshader")

# Containers take turns with this many stencil numbers. Two that share a number get
# one common outline where they overlap on screen, so neighbours should differ.
const STENCIL_NUMBERS := 6

const FLASHLIGHT_CONE := 0.9   # cosine of about 25 degrees off centre
const NVG_CONE := 0.64         # about 50 degrees

enum Slot {COMMON, RARE, LEGENDARY, CONTAINER}


class Entry:
	var node: Node3D
	var shape: CollisionShape3D       # disabled = out of the player's reach
	var out_of_reach := false         # shape was disabled at the last update
	var in_reach_since := -INF        # when that ended, by _clock
	var is_container := false
	var is_corpse := false
	var stencil := 0                  # containers: index into _outlines
	var meshes: Array[MeshInstance3D] = []
	var searched := false             # meshes are looked up on first use
	var material: Material = null     # current highlight


var gameData := preload("res://Resources/GameData.tres")

var _lib
var _settings
var _contents
var _entries: Array[Entry] = []
var _materials: Array[ShaderMaterial] = []   # by Slot
var _outlines: Array[ShaderMaterial] = []    # for containers, by Entry.stencil
var _next_stencil := 0
var _map_id := 0
var _clock := 0.0   # seconds of play, stands still while the game is paused


func _init(lib, settings, contents) -> void:
	_lib = lib
	_settings = settings
	_contents = contents
	for slot in Slot.size():
		_materials.append(ShaderMaterial.new())
	for i in STENCIL_NUMBERS:
		var mask := ShaderMaterial.new()
		mask.shader = _with_stencil(SilhouetteMask, i + 1)
		mask.render_priority = -1   # all masks before any outline
		var outline := ShaderMaterial.new()
		outline.shader = _with_stencil(Silhouette, i + 1)
		mask.next_pass = outline
		_outlines.append(mask)


# The stencil number is part of the shader code, it can't be a parameter.
func _with_stencil(source: Shader, number: int) -> Shader:
	var shader := Shader.new()
	shader.code = source.code.replace("compare_always, 1;", "compare_always, %d;" % number) \
			.replace("compare_not_equal, 1;", "compare_not_equal, %d;" % number)
	return shader


# Highlighted objects share these materials, so changes show at once.
func refresh_materials() -> void:
	var colors := [_settings.color_common, _settings.color_rare, _settings.color_legendary, _settings.color_container]
	var on_surface: bool = _settings.style in ["glow", "glint"]
	for slot in Slot.size():
		var material := _materials[slot]
		material.shader = Surface if on_surface else Outline
		_set_look(material, colors[slot])
	for mask in _outlines:
		_set_look(mask.next_pass, _settings.color_container)


func _set_look(material: ShaderMaterial, color: Color) -> void:
	material.set_shader_parameter("color", color)
	material.set_shader_parameter("brightness", _settings.brightness)
	if material.shader == Surface:
		material.set_shader_parameter("glint", _settings.style == "glint")
	else:
		material.set_shader_parameter("thickness", _settings.thickness / 1000.0)
		material.set_shader_parameter("pulse", _settings.style == "pulse")
		material.set_shader_parameter("rainbow", _settings.style == "rainbow")


# --- Keeping track -------------------------------------------------------------

func on_pickup_ready_post() -> void:
	var entry := Entry.new()
	entry.node = _lib._caller
	entry.shape = _lib._caller.collision
	_entries.append(entry)


func on_container_ready_post() -> void:
	var container = _lib._caller
	var entry := Entry.new()
	entry.node = container
	entry.is_container = true
	entry.stencil = _next_stencil
	_next_stencil = (_next_stencil + 1) % STENCIL_NUMBERS
	entry.is_corpse = container.corpse or container.containerName == "Corpse" \
			or container.scene_file_path.get_file().begins_with("Corpse")
	for shape in container.find_children("*", "CollisionShape3D", true, false):
		if shape.get_parent().is_in_group("Interactable"):
			entry.shape = shape
			break
	_entries.append(entry)


func containers() -> Array:
	var result := []
	for entry in _entries:
		if entry.is_container and is_instance_valid(entry.node):
			result.append(entry.node)
	return result


# --- Ten times a second ----------------------------------------------------------

func update(camera: Camera3D, map: Node, elapsed: float) -> void:
	_clock += elapsed
	var map_id := map.get_instance_id() if map != null else 0
	if map_id != _map_id:
		_map_id = map_id
		_contents.forget_all()

	var active: bool = _settings.enabled and camera != null and map != null and not gameData.menu
	if active and not _settings.in_shelters:
		# Every shelter map carries this type, so no list of names is needed.
		active = not gameData.shelter and map.get("mapType") != "Shelter"
	var cone := -1.0
	if active and _settings.light_only:
		active = gameData.flashlight or gameData.NVG
		cone = NVG_CONE if gameData.NVG else FLASHLIGHT_CONE

	var eye := camera.global_position if active else Vector3.ZERO
	var forward := -camera.global_basis.z if active else Vector3.FORWARD
	var item_range: float = _settings.item_distance ** 2
	var container_range: float = _settings.container_distance ** 2

	var kept := 0
	for entry in _entries:
		if not is_instance_valid(entry.node):
			continue
		_entries[kept] = entry   # drop freed objects while passing through
		kept += 1

		# An NPC has died: its gun, backpack and body can be looted from now on.
		# In shelters the same happens to the player's things when furniture is moved.
		var out_of_reach: bool = is_instance_valid(entry.shape) and entry.shape.disabled
		if entry.out_of_reach and not out_of_reach and not gameData.shelter:
			entry.in_reach_since = _clock
		entry.out_of_reach = out_of_reach

		var material: Material = null
		if active and entry.node.is_inside_tree():
			var offset := entry.node.global_position - eye
			var distance := offset.length_squared()
			if distance <= (container_range if entry.is_container else item_range) \
					and (cone < 0.0 or distance < 1.0 or forward.dot(offset.normalized()) >= cone):
				material = _material_for(entry)
		if material != entry.material:
			_apply(entry, material)
	_entries.resize(kept)


func _material_for(entry: Entry) -> Material:
	if not entry.node.is_visible_in_tree():
		return null
	if entry.out_of_reach or _clock - entry.in_reach_since < _settings.npc_delay:
		return null

	if entry.is_container:
		if not _settings.highlights_containers() or entry.node.locked:
			return null
		if entry.is_corpse and not _settings.corpses:
			return null
		if not (_settings.unchecked and _contents.is_unchecked(entry.node)) \
				and _contents.of(entry.node).items == 0:
			return null
		if _settings.style in ["glow", "glint"]:
			return _materials[Slot.CONTAINER]
		return _outlines[entry.stencil]

	var slot_data = entry.node.slotData
	if slot_data == null or slot_data.itemData == null:
		return null
	if not _settings.by_rarity:
		return _materials[Slot.COMMON]
	match slot_data.itemData.rarity:
		1: return _materials[Slot.RARE]
		2: return _materials[Slot.LEGENDARY]
	return _materials[Slot.COMMON]


func _apply(entry: Entry, material: Material) -> void:
	entry.material = material
	if not entry.searched:
		entry.searched = true
		_collect_meshes(entry)
	for mesh in entry.meshes:
		if is_instance_valid(mesh):
			mesh.material_overlay = material


func _collect_meshes(entry: Entry) -> void:
	for mesh in entry.node.find_children("*", "MeshInstance3D", true, false):
		if mesh.layers != 0:   # vanilla keeps collision meshes on no layer at all
			entry.meshes.append(mesh)
	if not entry.meshes.is_empty() or not entry.is_container:
		return
	# An NPC's container has no mesh of its own; the body belongs to the NPC above it.
	var owner := entry.node.get_parent()
	while owner != null:
		if "container" in owner and owner.container == entry.node:
			if "mesh" in owner and owner.mesh is MeshInstance3D:
				entry.meshes.append(owner.mesh)
			return
		owner = owner.get_parent()
