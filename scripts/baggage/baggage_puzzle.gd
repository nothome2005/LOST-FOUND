class_name BaggagePuzzle
extends Node3D

## Physical clues and optional attachments carried by a live suitcase.
enum Clue { FLIGHT, SEAT, ARITHMETIC, ULTRAVIOLET, WEAR }

@export var clue_position: Vector3 = Vector3(0.0, 0.32, 0.12)
@export var hardware_position: Vector3 = Vector3(0.14, 0.20, 0.26)
@export var font_chalk: Font = preload("res://resources/fonts/font_chalk.tres")
@export var font_marker: Font = preload("res://resources/fonts/font_marker.tres")
@onready var _clue: Label3D = %Clue
@onready var _ink: MeshInstance3D = %Ink
@onready var _padlock: BaggageLock = %Padlock
@onready var _key: BaggageLock = %Key
@onready var _seal: BaggageLock = %Seal

var special_find: StringName
var requires_review: bool
var _needs_uv: bool
var _uv_visible: bool


## Assigns the shipment code and evidence once for each live bag.
func configure(opening: BaggageOpening, seed_value: int) -> void:
	_clue.position = clue_position + Vector3.UP * 0.0012
	_ink.position = clue_position + Vector3.UP * 0.0006
	var parent_body: Node = get_parent()
	var bag_col: Color = Color.WHITE
	if parent_body != null and "bag_color" in parent_body:
		bag_col = parent_body.get("bag_color")
	var is_dark: bool = bag_col.get_luminance() < 0.38

	if seed_value == 0:
		for lock: BaggageLock in opening.locks:
			if not lock.dials.is_empty():
				var digits: Vector3i = lock.combination
				_clue.font = font_marker
				_clue.pixel_size = 0.00085
				_clue.modulate = Color(0.95, 0.93, 0.88, 0.95) if is_dark else Color(0.12, 0.12, 0.14, 0.95)
				_clue.text = "BAGGAGE TAG\nSU-%d%d%d" % [digits.x, digits.y, digits.z]
				_clue.show()
				lock.set_inspection_code(digits, "Read the flight number on the case")
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var tilt_angle: float = rng.randf_range(deg_to_rad(-4.0), deg_to_rad(4.0))
	_clue.rotation = Vector3(deg_to_rad(-90.0), tilt_angle, 0.0)
	var shipment: int = rng.randi_range(0, 39)
	if shipment == 0:
		special_find = &"sealed_dispatch"
	elif shipment == 1:
		special_find = &"prototype_compass"
	_padlock.position = hardware_position
	_seal.position = hardware_position
	_key.position = clue_position + Vector3(rng.randf_range(-0.17, 0.17), 0.004, -0.13)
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
			_clue.modulate = Color(0.95, 0.93, 0.88, 0.95) if is_dark else Color(0.12, 0.12, 0.14, 0.95)
			_clue.text = "BAGGAGE TAG\nSU-%03d" % code
			hint = "Read the flight number on the case"
		Clue.SEAT:
			code = rng.randi_range(1, 72)
			_clue.font = font_marker
			_clue.pixel_size = 0.00085
			_clue.modulate = Color(0.95, 0.93, 0.88, 0.95) if is_dark else Color(0.12, 0.12, 0.14, 0.95)
			_clue.text = "BOARDING TAG\nSEAT %02dB" % code
			hint = "Enter the seat number with leading zeros"
		Clue.ARITHMETIC:
			var left: int = rng.randi_range(7, 39)
			var right: int = rng.randi_range(6, 40)
			code = left + right
			_clue.font = font_chalk
			_clue.pixel_size = 0.0008
			_clue.modulate = Color(0.96, 0.94, 0.88, 0.95) if is_dark else Color(0.92, 0.86, 0.40, 0.95)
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


func _physics_process(_delta: float) -> void:
	var lamp: Node3D = get_tree().get_first_node_in_group(&"inspection_uv_lamp") as Node3D
	var visible_ink: bool = lamp != null and lamp.call("illuminates", _clue.global_position, get_parent())
	if visible_ink == _uv_visible:
		return
	_uv_visible = visible_ink
	_ink.set_instance_shader_parameter(&"uv_exposure", 1.0 if visible_ink else 0.0)
