class_name InspectionTools
extends Node3D

## Represents the terminal purchases equipped at the player's camera.

signal tools_state_changed(equipped_id: StringName, uv_active: bool, carrying: bool)

const TOOL_ORDER: Array[StringName] = [&"uv_light", &"seal_cutters", &"lockpick", &"decoder"]

@onready var _economy: DirectiveEconomy = get_node("/root/Directives") as DirectiveEconomy
@onready var _grip: Node3D = %ToolGrip
@onready var _beam: SpotLight3D = %UvBeam

var equipped: StringName = &""
var _uv_on: bool = false
var _uv_energy: float = 0.0
var _carrying: bool = false
var _base_beam_energy: float = 2.5
var _grip_rest_basis: Basis = Basis.IDENTITY
var _grip_rest_pos: Vector3 = Vector3(0.21, -0.15, -0.42)
var _base_fov: float = 78.0
var _action_offset: Vector3 = Vector3.ZERO
var _action_roll: float = 0.0
var _action_tween: Tween
var _has_aim_target: bool = false
var _aim_world_point: Vector3 = Vector3.ZERO


func _ready() -> void:
	if _beam != null:
		_base_beam_energy = _beam.light_energy
	if _grip != null:
		_grip_rest_basis = _grip.basis
		_grip_rest_pos = _grip.position
	var cam: Camera3D = get_parent() as Camera3D
	if cam != null:
		_base_fov = cam.fov
	_economy.equipment_availability_changed.connect(_on_equipment_availability_changed)
	_economy.equipment_purchased.connect(_on_equipment_purchased)
	_sync_shader_globals()
	tools_state_changed.emit(equipped, _uv_on, _carrying)


func _process(delta: float) -> void:
	var target_energy: float = 1.0 if (_uv_on and not _carrying and equipped == &"uv_light") else 0.0
	var ramp_rate: float = 16.0 if target_energy > _uv_energy else 4.5
	_uv_energy = move_toward(_uv_energy, target_energy, ramp_rate * delta)
	if _beam != null:
		_beam.light_energy = _base_beam_energy * _uv_energy
	if _grip != null:
		var fov_scale: float = 1.0
		var cam: Camera3D = get_parent() as Camera3D
		if cam != null and _base_fov > 1.0:
			fov_scale = clampf(tan(deg_to_rad(cam.fov * 0.5)) / tan(deg_to_rad(_base_fov * 0.5)), 0.35, 1.0)
		var target_pos: Vector3 = Vector3(_grip_rest_pos.x * fov_scale, _grip_rest_pos.y * fov_scale, _grip_rest_pos.z) + _action_offset
		_grip.position = _grip.position.lerp(target_pos, 1.0 - exp(-18.0 * delta))
		var target_basis: Basis = _grip_rest_basis
		if _has_aim_target and _grip.global_position.distance_squared_to(_aim_world_point) > 0.0025:
			var look_xform: Transform3D = _grip.global_transform.looking_at(_aim_world_point, Vector3.UP)
			var parent_basis: Basis = (_grip.get_parent() as Node3D).global_basis if _grip.get_parent() is Node3D else Basis.IDENTITY
			target_basis = (parent_basis.inverse() * look_xform.basis).orthonormalized()
		if not is_zero_approx(_action_roll):
			target_basis = target_basis * Basis(Vector3.FORWARD, _action_roll)
		_grip.basis = _grip.basis.slerp(target_basis, 1.0 - exp(-18.0 * delta)).orthonormalized()
	_sync_shader_globals()


## Plays a snappy lunge/twist feedback motion when a hand tool operates on a lock or seal.
func play_tool_action(tool_id: StringName) -> void:
	if _grip == null or tool_id == &"":
		return
	if _action_tween != null:
		_action_tween.kill()
	_action_offset = Vector3.ZERO
	_action_roll = 0.0
	_action_tween = create_tween()
	match tool_id:
		&"seal_cutters":
			_action_tween.tween_property(self, "_action_offset", Vector3(-0.04, 0.02, -0.09), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_action_tween.parallel().tween_property(self, "_action_roll", -0.35, 0.07)
			_action_tween.tween_property(self, "_action_offset", Vector3.ZERO, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
			_action_tween.parallel().tween_property(self, "_action_roll", 0.0, 0.14)
		&"lockpick":
			_action_tween.tween_property(self, "_action_offset", Vector3(-0.025, 0.012, -0.075), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_action_tween.tween_property(self, "_action_roll", 0.55, 0.07).set_trans(Tween.TRANS_SINE)
			_action_tween.tween_property(self, "_action_roll", -0.35, 0.07).set_trans(Tween.TRANS_SINE)
			_action_tween.tween_property(self, "_action_offset", Vector3.ZERO, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
			_action_tween.parallel().tween_property(self, "_action_roll", 0.0, 0.12)
		_:
			_action_tween.tween_property(self, "_action_offset", Vector3(0.0, 0.0, -0.04), 0.08)
			_action_tween.tween_property(self, "_action_offset", Vector3.ZERO, 0.14)


func _on_equipment_availability_changed() -> void:
	if not _economy.equipment_available:
		_select(&"")
	else:
		tools_state_changed.emit(equipped, _uv_on, _carrying)


func _on_equipment_purchased(_id: StringName) -> void:
	tools_state_changed.emit(equipped, _uv_on, _carrying)


## Cycles owned tools and back to an empty hand.
func cycle_tool() -> void:
	var available: Array[StringName] = [&""]
	for model: Node3D in _grip.get_children():
		var id: StringName = model.get_meta(&"product_id")
		if _economy.is_equipment_active(id):
			available.append(id)
	if available.size() == 1:
		return
	_select(available[(available.find(equipped) + 1) % available.size()])
	var product: EquipmentProduct = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(equipped)
	_economy.notification_posted.emit("INSPECTION TOOLS", "Tools stowed" if product == null else product.display_name, true)


## Directly selects or toggles a tool slot by its product ID or 0-based tool index.
func select_tool(id: StringName) -> void:
	if id == &"":
		_select(&"")
		return
	if not _economy.is_equipment_active(id):
		return
	if id == &"uv_light":
		if equipped != &"uv_light":
			_select(&"uv_light")
			_uv_on = true
			_update_beam_visibility()
			tools_state_changed.emit(equipped, _uv_on, _carrying)
		else:
			toggle_uv()
		return
	_select(&"" if equipped == id else id)


## Selects or toggles one of the four inspection tool slots (0..3).
func select_slot(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= TOOL_ORDER.size():
		return false
	var id: StringName = TOOL_ORDER[slot_index]
	if not _economy.is_equipment_active(id):
		return false
	select_tool(id)
	return true


## Clicking the UV lamp or using the keyboard switches the beam.
func toggle_uv() -> bool:
	if not _economy.is_equipment_active(&"uv_light"):
		return false
	if equipped != &"uv_light":
		_select(&"uv_light")
	_uv_on = not _uv_on
	_update_beam_visibility()
	tools_state_changed.emit(equipped, _uv_on, _carrying)
	return true


## Stows the handheld model and pauses the beam while carrying bulky luggage or finds.
func set_carrying(carrying: bool) -> void:
	if _carrying == carrying:
		return
	_carrying = carrying
	if _grip != null:
		_grip.visible = not carrying
	_update_beam_visibility()
	tools_state_changed.emit(equipped, _uv_on, _carrying)


## Steers the UV spotlight onto the inspection cursor during close-up bag checks.
func aim_uv_at(world_point: Vector3) -> void:
	_has_aim_target = true
	_aim_world_point = world_point
	if _beam != null and _beam.global_position.distance_squared_to(world_point) > 0.0025:
		_beam.look_at(world_point, Vector3.UP)
	_sync_shader_globals()


## Restores forward UV beam orientation after leaving workbench inspection.
func reset_uv_aim() -> void:
	_has_aim_target = false
	if _beam != null:
		_beam.rotation = Vector3.ZERO
	_sync_shader_globals()


func _select(id: StringName) -> void:
	equipped = id
	_uv_on = false
	_update_beam_visibility()
	for model: Node3D in _grip.get_children():
		model.visible = model.get_meta(&"product_id") == id
	tools_state_changed.emit(equipped, _uv_on, _carrying)


func _update_beam_visibility() -> void:
	if _beam != null:
		_beam.visible = _uv_on and not _carrying and equipped == &"uv_light"


func _sync_shader_globals() -> void:
	if _beam == null or not is_inside_tree():
		return
	var cos_inner: float = cos(deg_to_rad(_beam.spot_angle * 0.28))
	var cos_outer: float = cos(deg_to_rad(_beam.spot_angle * 0.92))
	RenderingServer.global_shader_parameter_set(&"uv_beam_pos", _beam.global_position)
	RenderingServer.global_shader_parameter_set(&"uv_beam_dir", -_beam.global_basis.z)
	RenderingServer.global_shader_parameter_set(&"uv_beam_params", Vector4(_beam.spot_range, cos_inner, cos_outer, _beam.spot_angle_attenuation))
	RenderingServer.global_shader_parameter_set(&"uv_beam_energy", _uv_energy)


## Returns the current smoothed UV beam / phosphor energy (0.0..1.0).
func get_uv_energy() -> float:
	return _uv_energy


## Returns whether the UV beam currently has active or afterglow energy and unobstructed sight to point.
func is_uv_lit_at(point: Vector3, baggage: CollisionObject3D) -> bool:
	if _uv_energy <= 0.001 or _beam == null:
		return false
	var max_dist: float = _beam.spot_range + 0.35
	if point.distance_squared_to(_beam.global_position) > max_dist * max_dist:
		return false
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(_beam.global_position, point, 1)
	if baggage != null:
		ray.exclude = [baggage.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Only exposes ink in the focused cone with an unobstructed line of sight.
func illuminates(point: Vector3, baggage: CollisionObject3D) -> bool:
	if not _beam.visible:
		return false
	var offset: Vector3 = point - _beam.global_position
	if offset.length_squared() > _beam.spot_range * _beam.spot_range:
		return false
	if offset.normalized().dot(-_beam.global_basis.z) < cos(deg_to_rad(_beam.spot_angle)):
		return false
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(_beam.global_position, point, 1)
	if baggage != null:
		ray.exclude = [baggage.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
