class_name WorldBaggageOptimizer
extends Node3D

## Regulates loose world baggage without breaking Jolt physics or carts:
## 1) Demotes idle, Jolt-sleeping closed Suitcases back to lightweight PileBags (freeze stays false).
## 2) Consolidates distant or excess Jolt-sleeping PileBags into GPU-instanced MultiMeshes,
##    skipping carts, the moving aircraft ramp, the archive lift, and anything within 10m of the player.

const BaggageContentsData = preload("res://scripts/resources/baggage_contents_data.gd")

class WorldBagRecord extends RefCounted:
	var scene_index: int = -1
	var multimesh_idx: int = -1
	var global_transform: Transform3D = Transform3D.IDENTITY
	var bag_color: Color = Color.WHITE
	var has_sticker: bool = false
	var sticker_index: int = -1
	var has_tag: bool = true
	var tag_index: int = -1
	var tag_mount: int = -1
	var display_name: String = "Luggage"
	var disturb_radius: float = 1.0
	var shipment_seed: int = 0
	var contents_data: BaggageContentsData
	var saved_meta: Dictionary = {}
	var home_parent: Node

@export_group("Scenes & Meshes")
@export var pile_scenes: Array[PackedScene] = [
	preload("res://scenes/items/spinner_suitcase_pile.tscn"),
	preload("res://scenes/items/duck_bag_pile.tscn"),
	preload("res://scenes/items/travel_duffel_pile.tscn"),
	preload("res://scenes/items/leather_trunk_pile.tscn"),
	preload("res://scenes/items/metal_case_pile.tscn"),
]
@export var pile_meshes: Array[Mesh] = [
	preload("res://resources/meshes/pile/spinner_suitcase_pile.res"),
	preload("res://resources/meshes/pile/duck_bag_pile.res"),
	preload("res://resources/meshes/pile/travel_duffel_pile.res"),
	preload("res://resources/meshes/pile/leather_trunk_pile.res"),
	preload("res://resources/meshes/pile/metal_case_pile.res"),
]

@export_group("Demotion (Suitcase -> PileBag)")
## Seconds a closed, sleeping Suitcase must stay still before simplifying to a PileBag.
@export_range(0.5, 20.0, 0.25, "suffix:s") var demote_idle_delay: float = 4.0
## Minimum player distance for normal idle demotion.
@export_range(1.5, 15.0, 0.5, "suffix:m") var demote_min_distance: float = 3.5
## Maximum loose live Suitcases kept before speeding up demotion of the farthest sleeping ones.
@export_range(2, 40, 1) var max_live_suitcases: int = 10
## Maximum Suitcase-to-PileBag conversions performed per optimization tick.
@export_range(1, 32, 1) var max_demotes_per_tick: int = 6

@export_group("MultiMesh Consolidation")
## Seconds a sleeping PileBag must rest undisturbed before collapsing into MultiMesh.
@export_range(0.5, 15.0, 0.25, "suffix:s") var multimesh_settle_delay: float = 2.5
## Distance beyond which sleeping loose PileBags collapse into GPU MultiMesh instances.
@export_range(10.0, 45.0, 0.5, "suffix:m") var multimesh_collapse_distance: float = 16.0
## Distance within which collapsed MultiMesh bags re-expand into physical PileBags.
@export_range(6.0, 40.0, 0.5, "suffix:m") var multimesh_expand_distance: float = 12.0
## Safety radius around the player inside which physical PileBags are never collapsed.
@export_range(6.0, 16.0, 0.5, "suffix:m") var multimesh_min_distance: float = 10.0
## Maximum manifested loose PileBags kept before collapsing the farthest sleeping ones beyond min_distance.
@export_range(16, 140, 4) var max_manifested_free_bags: int = 60
## Maximum MultiMesh collapse/expand operations per tick to avoid frame spikes.
@export_range(2, 64, 2) var max_multimesh_ops_per_tick: int = 16
## Wide culling bounds covering the hangar, yard, apron, and aircraft hold.
@export var world_cull_aabb: AABB = AABB(Vector3(-40.0, -10.0, -60.0), Vector3(200.0, 40.0, 140.0))

@onready var _tick_timer: Timer = get_node_or_null("%TickTimer") as Timer

var _scene_path_to_index: Dictionary = {}
var _multimesh_instances: Array[MultiMeshInstance3D] = []
var _records_by_mesh: Array[Array] = []
var _sleep_times: Dictionary = {}
var _last_live_suitcases: int = 0
var _last_awake_free_bodies: int = 0


func _ready() -> void:
	add_to_group(&"world_baggage_optimizer")
	_build_scene_lookup()
	_setup_multimeshes()
	if _tick_timer == null:
		_tick_timer = Timer.new()
		_tick_timer.name = "TickTimer"
		_tick_timer.wait_time = 0.5
		_tick_timer.autostart = true
		add_child(_tick_timer)
	if not _tick_timer.timeout.is_connected(_on_tick_timeout):
		_tick_timer.timeout.connect(_on_tick_timeout)


func _build_scene_lookup() -> void:
	_scene_path_to_index.clear()
	for i: int in range(pile_scenes.size()):
		if pile_scenes[i] != null and not pile_scenes[i].resource_path.is_empty():
			_scene_path_to_index[pile_scenes[i].resource_path] = i


func _setup_multimeshes() -> void:
	if not _multimesh_instances.is_empty():
		return
	for i: int in range(pile_meshes.size()):
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "WorldBagMultiMesh_%d" % i
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = pile_meshes[i]
		mm.instance_count = 0
		mm.visible_instance_count = 0
		mmi.multimesh = mm
		mmi.custom_aabb = world_cull_aabb
		mmi.extra_cull_margin = 4.0
		add_child(mmi)
		VisualStyleApplier.register_luggage_visual(mmi)
		_multimesh_instances.append(mmi)
		var bucket: Array[WorldBagRecord] = []
		_records_by_mesh.append(bucket)


func _on_tick_timeout() -> void:
	run_optimization_tick(_tick_timer.wait_time if _tick_timer != null else 0.5)


## Runs one optimization pass: Suitcase->PileBag demotion and distant MultiMesh consolidation.
func run_optimization_tick(step_delta: float = 0.5) -> void:
	if not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	var player: Node3D = tree.get_first_node_in_group(&"player") as Node3D
	var player_pos: Vector3 = player.global_position if is_instance_valid(player) else Vector3.ZERO
	var has_player: bool = is_instance_valid(player)
	var focused_bag: Node = _get_player_focused_bag(player)
	var archive: ArchiveLiftSystem = tree.get_first_node_in_group(&"archive_lift") as ArchiveLiftSystem
	var aircraft: An225Mriya = tree.get_first_node_in_group(&"aircraft") as An225Mriya
	var push_carts: Array[Node] = tree.get_nodes_in_group(&"push_cart")

	var live_suitcases: Array[Suitcase] = []
	var free_piles: Array[PileBag] = []
	var awake_count: int = 0
	var seen_ids: Dictionary = {}

	for node: Node in tree.get_nodes_in_group(&"luggage"):
		var bag: BaggageBase = node as BaggageBase
		if not _is_eligible_free_bag(bag):
			continue
		var id: int = bag.get_instance_id()
		seen_ids[id] = true
		if bag.sleeping:
			_sleep_times[id] = float(_sleep_times.get(id, 0.0)) + step_delta
		else:
			_sleep_times[id] = 0.0
			awake_count += 1

		if bag is Suitcase:
			live_suitcases.append(bag as Suitcase)
		elif bag is PileBag:
			free_piles.append(bag as PileBag)

	_prune_tracking_dicts(seen_ids)
	_last_awake_free_bodies = awake_count
	_last_live_suitcases = live_suitcases.size()

	var demoted: int = _demote_idle_suitcases(live_suitcases, free_piles, player_pos, has_player, focused_bag, push_carts)
	_last_live_suitcases = maxi(0, _last_live_suitcases - demoted)
	_update_multimesh_consolidation(free_piles, player_pos, has_player, archive, aircraft, push_carts)


func _get_player_focused_bag(player: Node3D) -> Node:
	if not is_instance_valid(player):
		return null
	var interaction: Node = player.get("interaction") as Node
	if not is_instance_valid(interaction):
		return null
	return interaction.get("_last_focus") as Node


func _demote_idle_suitcases(live_suitcases: Array[Suitcase], free_piles: Array[PileBag], player_pos: Vector3, has_player: bool, focused_bag: Node, push_carts: Array[Node]) -> int:
	if live_suitcases.is_empty():
		return 0
	var over_budget: bool = live_suitcases.size() > max_live_suitcases
	var min_dist_sq: float = demote_min_distance * demote_min_distance
	var fast_delay: float = minf(1.5, demote_idle_delay)
	var candidates: Array[Suitcase] = []
	for s: Suitcase in live_suitcases:
		if not is_instance_valid(s) or s == focused_bag or not s.sleeping or not s.can_demote_to_pile():
			continue
		if _is_on_push_cart(s, push_carts):
			continue
		var sleep_t: float = float(_sleep_times.get(s.get_instance_id(), 0.0))
		var dist_sq: float = s.global_position.distance_squared_to(player_pos) if has_player else INF
		if (sleep_t >= demote_idle_delay and dist_sq >= min_dist_sq) or (over_budget and sleep_t >= fast_delay and dist_sq >= 9.0):
			candidates.append(s)

	if candidates.is_empty():
		return 0
	if has_player and candidates.size() > max_demotes_per_tick:
		candidates.sort_custom(func(a: Suitcase, b: Suitcase) -> bool:
			return a.global_position.distance_squared_to(player_pos) > b.global_position.distance_squared_to(player_pos)
		)

	var demoted: int = 0
	for s: Suitcase in candidates:
		if demoted >= max_demotes_per_tick:
			break
		var old_id: int = s.get_instance_id()
		var carried_sleep: float = float(_sleep_times.get(old_id, 0.0))
		var pile: PileBag = s.demote_to_pile()
		if pile != null:
			_sleep_times.erase(old_id)
			_sleep_times[pile.get_instance_id()] = carried_sleep
			free_piles.append(pile)
			demoted += 1
	return demoted


func _update_multimesh_consolidation(free_piles: Array[PileBag], player_pos: Vector3, has_player: bool, archive: ArchiveLiftSystem, aircraft: An225Mriya, push_carts: Array[Node]) -> void:
	var ops: int = 0
	var collapse_dist_sq: float = multimesh_collapse_distance * multimesh_collapse_distance
	var expand_dist_sq: float = multimesh_expand_distance * multimesh_expand_distance
	var min_dist_sq: float = multimesh_min_distance * multimesh_min_distance
	var manifested_count: int = free_piles.size()

	# 1) Expand nearby MultiMesh records back into physical PileBags (freeze=false, awake so gravity settles).
	if has_player:
		var expand_targets: Array[WorldBagRecord] = []
		for bucket: Array in _records_by_mesh:
			for rec: WorldBagRecord in bucket:
				var d_sq: float = rec.global_transform.origin.distance_squared_to(player_pos)
				if d_sq <= expand_dist_sq and (manifested_count < max_manifested_free_bags or d_sq <= min_dist_sq):
					expand_targets.append(rec)
		expand_targets.sort_custom(func(a: WorldBagRecord, b: WorldBagRecord) -> bool:
			return a.global_transform.origin.distance_squared_to(player_pos) < b.global_transform.origin.distance_squared_to(player_pos)
		)
		for rec: WorldBagRecord in expand_targets:
			if ops >= max_multimesh_ops_per_tick:
				break
			if manifested_count >= max_manifested_free_bags and rec.global_transform.origin.distance_squared_to(player_pos) > min_dist_sq:
				break
			var pile: PileBag = _expand_record(rec)
			if pile != null:
				manifested_count += 1
				ops += 1

	# 2) Collapse distant or excess sleeping PileBags into MultiMesh instances.
	var over_limit: bool = manifested_count > max_manifested_free_bags
	var collapse_candidates: Array[PileBag] = []
	for pile: PileBag in free_piles:
		if not is_instance_valid(pile) or pile.is_queued_for_deletion() or pile.freeze or not pile.sleeping:
			continue
		if float(_sleep_times.get(pile.get_instance_id(), 0.0)) < multimesh_settle_delay:
			continue
		if _get_scene_index(pile) < 0:
			continue
		if _is_protected_from_multimesh(pile, archive, aircraft, push_carts):
			continue
		var d_sq: float = pile.global_position.distance_squared_to(player_pos) if has_player else INF
		if d_sq >= collapse_dist_sq or (over_limit and d_sq >= min_dist_sq):
			collapse_candidates.append(pile)

	if collapse_candidates.is_empty():
		return
	if has_player:
		collapse_candidates.sort_custom(func(a: PileBag, b: PileBag) -> bool:
			return a.global_position.distance_squared_to(player_pos) > b.global_position.distance_squared_to(player_pos)
		)

	for pile: PileBag in collapse_candidates:
		if ops >= max_multimesh_ops_per_tick:
			break
		var d_sq: float = pile.global_position.distance_squared_to(player_pos) if has_player else INF
		if d_sq < collapse_dist_sq and manifested_count <= max_manifested_free_bags:
			break
		if _collapse_pile_bag(pile):
			manifested_count -= 1
			ops += 1


func _is_on_push_cart(bag: RigidBody3D, push_carts: Array[Node]) -> bool:
	for cart: Node in push_carts:
		if is_instance_valid(cart) and cart.has_method(&"is_bag_on_cart") and bool(cart.call(&"is_bag_on_cart", bag)):
			return true
	return false


func _is_protected_from_multimesh(pile: PileBag, archive: ArchiveLiftSystem, aircraft: An225Mriya, push_carts: Array[Node]) -> bool:
	if is_instance_valid(archive) and archive.luggage_detector != null and archive.luggage_detector.overlaps_body(pile):
		return true
	if is_instance_valid(aircraft) and aircraft.is_point_on_ramp(pile.global_position):
		return true
	return _is_on_push_cart(pile, push_carts)


func _collapse_pile_bag(pile: PileBag) -> bool:
	var scene_idx: int = _get_scene_index(pile)
	if scene_idx < 0 or scene_idx >= _multimesh_instances.size():
		return false
	var rec: WorldBagRecord = WorldBagRecord.new()
	rec.scene_index = scene_idx
	rec.global_transform = pile.global_transform
	rec.bag_color = pile.bag_color
	rec.has_sticker = pile.has_sticker
	rec.sticker_index = pile.sticker_index
	rec.has_tag = pile.has_tag
	rec.tag_index = pile.tag_index
	rec.tag_mount = pile.tag_mount
	rec.display_name = pile.display_name
	rec.disturb_radius = pile.disturb_radius
	rec.shipment_seed = pile.shipment_seed
	rec.contents_data = pile.contents_data
	rec.home_parent = pile.resolve_world_home()
	for key: StringName in BaggageBase.PERSISTENT_META_KEYS:
		if pile.has_meta(key):
			rec.saved_meta[key] = pile.get_meta(key)

	var bucket: Array = _records_by_mesh[scene_idx]
	var mmi: MultiMeshInstance3D = _multimesh_instances[scene_idx]
	var mm: MultiMesh = mmi.multimesh
	var idx: int = bucket.size()
	rec.multimesh_idx = idx
	bucket.append(rec)

	if mm.instance_count < bucket.size():
		var new_cap: int = maxi(16, bucket.size() * 2)
		mm.instance_count = new_cap
		var inv_self: Transform3D = global_transform.affine_inverse()
		for i: int in range(bucket.size()):
			var existing: WorldBagRecord = bucket[i] as WorldBagRecord
			mm.set_instance_transform(i, inv_self * existing.global_transform)
			mm.set_instance_custom_data(i, existing.bag_color)
	else:
		mm.set_instance_transform(idx, global_transform.affine_inverse() * rec.global_transform)
		mm.set_instance_custom_data(idx, rec.bag_color)
	mm.visible_instance_count = bucket.size()

	_sleep_times.erase(pile.get_instance_id())
	pile.queue_free()
	return true


func _expand_record(rec: WorldBagRecord) -> PileBag:
	if rec == null or rec.scene_index < 0 or rec.scene_index >= pile_scenes.size():
		return null
	_remove_record_from_multimesh(rec)
	var scene: PackedScene = pile_scenes[rec.scene_index]
	if scene == null:
		return null
	var pile: PileBag = scene.instantiate() as PileBag
	if pile == null:
		return null
	pile.skip_randomization = true
	pile.bag_color = rec.bag_color
	pile.has_sticker = rec.has_sticker
	pile.sticker_index = rec.sticker_index
	pile.has_tag = rec.has_tag
	pile.tag_index = rec.tag_index
	pile.tag_mount = rec.tag_mount
	pile.display_name = rec.display_name
	pile.disturb_radius = rec.disturb_radius
	pile.shipment_seed = rec.shipment_seed
	pile.contents_data = rec.contents_data
	for key: Variant in rec.saved_meta.keys():
		pile.set_meta(key as StringName, rec.saved_meta[key])

	var parent: Node = rec.home_parent if (is_instance_valid(rec.home_parent) and rec.home_parent.is_inside_tree()) else get_tree().current_scene
	if parent != null and parent.is_inside_tree():
		parent.add_child(pile)
		pile.global_transform = rec.global_transform
		pile._home = parent
	else:
		pile.transform = rec.global_transform
	pile.freeze = false
	pile.sleeping = false
	return pile


func _remove_record_from_multimesh(rec: WorldBagRecord) -> void:
	var scene_idx: int = rec.scene_index
	if scene_idx < 0 or scene_idx >= _records_by_mesh.size():
		return
	var bucket: Array = _records_by_mesh[scene_idx]
	var idx: int = rec.multimesh_idx
	if idx < 0 or idx >= bucket.size():
		return
	var mmi: MultiMeshInstance3D = _multimesh_instances[scene_idx]
	var mm: MultiMesh = mmi.multimesh
	var last_idx: int = bucket.size() - 1
	if idx < last_idx:
		var last_rec: WorldBagRecord = bucket[last_idx] as WorldBagRecord
		bucket[idx] = last_rec
		last_rec.multimesh_idx = idx
		mm.set_instance_transform(idx, global_transform.affine_inverse() * last_rec.global_transform)
		mm.set_instance_custom_data(idx, last_rec.bag_color)
	bucket.pop_back()
	mm.visible_instance_count = bucket.size()
	rec.multimesh_idx = -1


## Returns squared distance to the closest collapsed bag in the apron/hold sweep zone, or INF.
func peek_nearest_record_dist_sq(origin: Vector3, min_x: float, max_dist_sq: float) -> float:
	var best: float = max_dist_sq
	for bucket: Array in _records_by_mesh:
		for rec: WorldBagRecord in bucket:
			var pos: Vector3 = rec.global_transform.origin
			if pos.x < min_x:
				continue
			var d_sq: float = origin.distance_squared_to(pos)
			if d_sq < best:
				best = d_sq
	return best if best < max_dist_sq else INF


## Materializes and returns the closest collapsed bag in the sweep zone for GroundVacuum.
func claim_nearest_record(origin: Vector3, min_x: float, max_dist_sq: float) -> PileBag:
	var best_rec: WorldBagRecord
	var best_dist: float = max_dist_sq
	for bucket: Array in _records_by_mesh:
		for rec: WorldBagRecord in bucket:
			var pos: Vector3 = rec.global_transform.origin
			if pos.x < min_x:
				continue
			var d_sq: float = origin.distance_squared_to(pos)
			if d_sq < best_dist:
				best_dist = d_sq
				best_rec = rec
	if best_rec == null:
		return null
	return _expand_record(best_rec)


## Materializes and returns the closest collapsed bag resting inside the aircraft hold.
func claim_nearest_record_in_hold(aircraft: An225Mriya, origin: Vector3) -> PileBag:
	if aircraft == null:
		return null
	var best_rec: WorldBagRecord
	var best_dist: float = INF
	for bucket: Array in _records_by_mesh:
		for rec: WorldBagRecord in bucket:
			var pos: Vector3 = rec.global_transform.origin
			if not aircraft.is_point_in_hold(pos):
				continue
			var d_sq: float = origin.distance_squared_to(pos)
			if d_sq < best_dist:
				best_dist = d_sq
				best_rec = rec
	if best_rec == null:
		return null
	return _expand_record(best_rec)


func _is_eligible_free_bag(bag: BaggageBase) -> bool:
	if not is_instance_valid(bag) or bag.is_queued_for_deletion() or not bag.is_inside_tree() or not bag.visible:
		return false
	if bag.freeze or bag.collision_layer == 0 or bag.get_collision_layer_value(BaggageBase.PILE_DECOR_LAYER):
		return false
	if bag.has_meta(&"cargo_coord") or bag.has_meta(&"automation_handled") or bag.has_meta(&"archive_in_transit"):
		return false
	if bag.inspection_view != null or bag.is_in_group(&"tutorial_starter"):
		return false
	if _is_inside_cart_hierarchy(bag):
		return false
	return true


func _is_inside_cart_hierarchy(node: Node) -> bool:
	var cursor: Node = node.get_parent()
	while is_instance_valid(cursor):
		if cursor.is_in_group(&"luggage_cart") or cursor.is_in_group(&"push_cart"):
			return true
		cursor = cursor.get_parent()
	return false


func _get_scene_index(pile: PileBag) -> int:
	if pile == null or pile.scene_file_path.is_empty():
		return -1
	return int(_scene_path_to_index.get(pile.scene_file_path, -1))


func _prune_tracking_dicts(seen_ids: Dictionary) -> void:
	for id: Variant in _sleep_times.keys():
		if not seen_ids.has(id):
			_sleep_times.erase(id)


## Total number of loose bags currently consolidated into MultiMesh instances.
func get_collapsed_count() -> int:
	var total: int = 0
	for bucket: Array in _records_by_mesh:
		total += bucket.size()
	return total


## Number of loose awake (non-sleeping) RigidBody3D bags tracked on the latest tick.
func get_awake_free_body_count() -> int:
	return _last_awake_free_bodies


## Number of loose live Suitcase instances tracked on the latest tick.
func get_live_suitcase_count() -> int:
	return _last_live_suitcases
