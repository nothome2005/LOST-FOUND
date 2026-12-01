class_name BaggagePuzzle
extends Node3D

## Physical clues and optional attachments carried by a live suitcase.
enum Clue { FLIGHT, SEAT, ARITHMETIC, ULTRAVIOLET, WEAR }

## Realistic airline carrier prefixes shown on printed baggage tags.
const CARRIER_CODES: Array[String] = ["PS", "LO", "LH", "KL", "AF", "OS", "SK", "AY"]

@export var clue_position: Vector3 = Vector3(0.0, 0.32, 0.12)
@export var hardware_position: Vector3 = Vector3(0.14, 0.20, 0.26)
## Orientation of attached padlock / security seal in bag-local space.
@export var hardware_rotation_degrees: Vector3 = Vector3.ZERO
## Explicit safe surface position for the found key on this bag; falls back near clue_position if zero.
@export var key_position: Vector3 = Vector3.ZERO
## Orientation of the found key lying on the bag surface.
@export var key_rotation_degrees: Vector3 = Vector3(0.0, 18.0, 0.0)
## Uniform planar scale factor for fitting inscriptions cleanly inside narrow case panels.
@export_range(0.4, 1.4, 0.05) var clue_scale: float = 1.0
## Safe random planar jitter (X, Z) around clue_position in metres.
@export var clue_jitter: Vector2 = Vector2(0.025, 0.015)
@export var font_chalk: Font = preload("res://resources/fonts/font_chalk.tres")
@export var font_marker: Font = preload("res://resources/fonts/font_marker.tres")
@onready var _clue_mount: Node3D = %ClueMount
@onready var _clue: Label3D = %Clue
@onready var _ink: MeshInstance3D = %Ink
@onready var _padlock: BaggageLock = %Padlock
@onready var _key: BaggageLock = %Key
@onready var _seal: BaggageLock = %Seal

var special_find: StringName
var requires_review: bool
var _needs_uv: bool
var _uv_exposure: float = 0.0
var _opening: BaggageOpening
var _lid: Node3D
var _lid_rest_transform: Transform3D = Transform3D.IDENTITY


## Assigns the shipment code and evidence once for each live bag.
func configure(opening: BaggageOpening, seed_value: int) -> void:
	_bind_to_lid(opening)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value if seed_value != 0 else 0x4C465031

	var offset_x: float = rng.randf_range(-clue_jitter.x, clue_jitter.x)
	var offset_z: float = rng.randf_range(-clue_jitter.y, clue_jitter.y)
	var placed_pos: Vector3 = clue_position + Vector3(offset_x, 0.0, offset_z)
	_clue.position = placed_pos + Vector3.UP * 0.0012
	_ink.position = placed_pos + Vector3.UP * 0.0006

	var tilt_angle: float = rng.randf_range(deg_to_rad(-11.0), deg_to_rad(11.0))
	_clue.rotation = Vector3(deg_to_rad(-90.0), PI + tilt_angle, 0.0)
	_ink.rotation = Vector3(0.0, PI + tilt_angle, 0.0)
	_clue.scale = Vector3(clue_scale, clue_scale, 1.0)
	_ink.scale = Vector3(clue_scale, 1.0, clue_scale)

	var parent_body: Node = get_parent()
	var bag_col: Color = Color.WHITE
	if parent_body != null and "bag_color" in parent_body:
		bag_col = parent_body.get("bag_color")
	var is_dark: bool = bag_col.get_luminance() < 0.38

	if seed_value == 0:
		var carrier: String = CARRIER_CODES[rng.randi_range(0, CARRIER_CODES.size() - 1)]
		for lock: BaggageLock in opening.locks:
			if not lock.dials.is_empty():
				var digits: Vector3i = lock.combination
				_clue.font = font_marker
				_clue.pixel_size = 0.00085
				_clue.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
				_clue.modulate = Color(0.95, 0.93, 0.88, 0.95) if is_dark else Color(0.12, 0.12, 0.14, 0.95)
				_clue.text = "GATE TAG\n%s-%d%d%d" % [carrier, digits.x, digits.y, digits.z]
				_clue.show()
				lock.set_inspection_code(digits, "Read the flight number on the case")
		return

	var shipment: int = rng.randi_range(0, 39)
	if shipment == 0:
		special_find = &"sealed_dispatch"
	elif shipment == 1:
		special_find = &"prototype_compass"
	_padlock.position = hardware_position
	_padlock.rotation_degrees = hardware_rotation_degrees
	_seal.position = hardware_position
	_seal.rotation_degrees = hardware_rotation_degrees
	if key_position != Vector3.ZERO:
		_key.position = key_position + Vector3(rng.randf_range(-0.008, 0.008), 0.0, rng.randf_range(-0.008, 0.008))
		_key.rotation_degrees = key_rotation_degrees + Vector3(0.0, rng.randf_range(-12.0, 12.0), 0.0)
	else:
		var opp_sign: float = -1.0 if placed_pos.x >= 0.0 else 1.0
		_key.position = Vector3(opp_sign * rng.randf_range(0.04, 0.11), clue_position.y + 0.002, clampf(clue_position.z - 0.11, -0.07, 0.07))
		_key.rotation_degrees = key_rotation_degrees
	var dial_found: bool = false
	for lock: BaggageLock in opening.locks:
		if lock.dials.is_empty():
			continue
		dial_found = true
		_write_clue(lock, rng, is_dark)
	if dial_found:
		return
	var attachment_roll: int = rng.randi_range(0, 5)
	if attachment_roll == 0:
		_padlock.show()
		_key.show()
		if not _key.released.is_connected(_padlock.accept_found_key):
			_key.released.connect(_padlock.accept_found_key)
		if not _padlock.released.is_connected(_key.force_release):
			_padlock.released.connect(_key.force_release)
		opening.register_attachment(_padlock)
		opening.register_attachment(_key)
	elif attachment_roll == 1:
		_seal.show()
		opening.register_attachment(_seal)


func _write_clue(lock: BaggageLock, rng: RandomNumberGenerator, is_dark: bool = false) -> void:
	var kind: int = rng.randi_range(0, Clue.size() - 1)
	var code: int = rng.randi_range(100, 999)
	var hint: String
	match kind:
		Clue.FLIGHT:
			_clue.font = font_marker
			_clue.pixel_size = 0.00085
			_clue.horizontal_alignment = rng.randi_range(0, 2) as HorizontalAlignment
			_clue.modulate = Color(0.95, 0.93, 0.88, 0.95) if is_dark else Color(0.12, 0.12, 0.14, 0.95)
			while code == 123:
				code = rng.randi_range(101, 998)
			var carrier: String = CARRIER_CODES[rng.randi_range(0, CARRIER_CODES.size() - 1)]
			var label_templates: Array[String] = [
				"CARGO TAG\n%s-%03d",
				"TRANSFER TAG\n%s %03d",
				"GATE TAG %s\nFLT %03d",
			]
			var tpl: String = label_templates[rng.randi_range(0, label_templates.size() - 1)]
			_clue.text = tpl % [carrier, code]
			hint = "Read the flight number on the case"
		Clue.SEAT:
			code = rng.randi_range(1, 72)
			_clue.font = font_marker
			_clue.pixel_size = 0.00085
			_clue.horizontal_alignment = rng.randi_range(0, 2) as HorizontalAlignment
			_clue.modulate = Color(0.95, 0.93, 0.88, 0.95) if is_dark else Color(0.12, 0.12, 0.14, 0.95)
			var seat_letters: Array[String] = ["A", "B", "C", "F"]
			var row_col: String = seat_letters[rng.randi_range(0, seat_letters.size() - 1)]
			_clue.text = "BOARDING TAG\nSEAT %02d%s" % [code, row_col]
			hint = "Enter the seat number with leading zeros"
		Clue.ARITHMETIC:
			var left: int = rng.randi_range(7, 39)
			var right: int = rng.randi_range(6, 40)
			code = left + right
			_clue.font = font_chalk
			_clue.pixel_size = 0.0008
			_clue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_clue.modulate = Color(0.96, 0.94, 0.88, 0.95) if is_dark else Color(0.14, 0.12, 0.10, 0.95)
			_clue.text = "%d + %d = ?" % [left, right]
			hint = "The answer is scratched on the case"
		Clue.ULTRAVIOLET:
			_needs_uv = true
			requires_review = true
			hint = "Invisible ink · V to illuminate with the UV lamp"
		Clue.WEAR:
			hint = "Find the stained digit on each wheel"
	var digits: Vector3i = Vector3i(floori(code / 100.0), floori(code / 10.0) % 10, code % 10)
	lock.set_inspection_code(digits, hint)
	if kind == Clue.WEAR:
		lock.wear_combination_digits()
	_clue.visible = not _needs_uv and kind != Clue.WEAR
	_ink.visible = _needs_uv
	_ink.set_instance_shader_parameter(&"code_digits", Vector3(digits))
	set_physics_process(_needs_uv)


func _ready() -> void:
	set_physics_process(false)
	_clue.shaded = true
	_clue.double_sided = false
	_clue.render_priority = 2
	_clue.outline_size = 0


func _physics_process(delta: float) -> void:
	var lamp: Node3D = get_tree().get_first_node_in_group(&"inspection_uv_lamp") as Node3D
	var target_exposure: float = 0.0
	if lamp != null and lamp.has_method(&"is_uv_lit_at"):
		if lamp.call(&"is_uv_lit_at", _clue.global_position, get_parent()):
			target_exposure = 1.0
	elif lamp != null and lamp.call(&"illuminates", _clue.global_position, get_parent()):
		target_exposure = 1.0
	var rate: float = 16.0 if target_exposure > _uv_exposure else 5.0
	var next_exposure: float = move_toward(_uv_exposure, target_exposure, rate * delta)
	if is_equal_approx(next_exposure, _uv_exposure):
		return
	_uv_exposure = next_exposure
	_ink.set_instance_shader_parameter(&"uv_exposure", _uv_exposure)


func _bind_to_lid(opening: BaggageOpening) -> void:
	if _opening != null and _opening.lid_progress_changed.is_connected(_on_lid_progress_changed):
		_opening.lid_progress_changed.disconnect(_on_lid_progress_changed)
	_opening = opening
	_lid = null
	_clue_mount.transform = Transform3D.IDENTITY
	if opening == null:
		return
	if opening.lid_grip != null:
		_lid = opening.lid_grip.get_parent() as Node3D
	elif opening.lid_tag != null:
		_lid = opening.lid_tag.get_parent() as Node3D
	if _lid == null:
		return
	var current_progress: float = opening.get_lid_progress()
	if current_progress > 0.0 and opening.lid_animation != null:
		opening.lid_animation.seek(0.0, true, true)
	_lid_rest_transform = _transform_relative_to_bag(_lid)
	if current_progress > 0.0 and opening.lid_animation != null:
		var clip_len: float = opening.lid_animation.get_animation(&"Open").length
		opening.lid_animation.seek(current_progress * clip_len, true, true)
	opening.lid_progress_changed.connect(_on_lid_progress_changed)
	_on_lid_progress_changed(current_progress)


func _on_lid_progress_changed(_progress: float) -> void:
	if _lid == null or not is_instance_valid(_lid):
		return
	var current_rel: Transform3D = _transform_relative_to_bag(_lid)
	_clue_mount.transform = transform.affine_inverse() * current_rel * _lid_rest_transform.affine_inverse()


func _transform_relative_to_bag(node: Node3D) -> Transform3D:
	var bag_body: Node = get_parent()
	var rel: Transform3D = Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != bag_body:
		if current is Node3D:
			rel = (current as Node3D).transform * rel
		current = current.get_parent()
	return rel
