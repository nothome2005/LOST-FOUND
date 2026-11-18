extends CharacterBody3D

@export_group("Movement")
@export_range(1.0, 8.0, 0.1, "suffix:m/s") var walk_speed: float = 3.4
@export_range(1.0, 10.0, 0.1, "suffix:m/s") var sprint_speed: float = 5.2
@export_range(1.0, 40.0, 0.5) var acceleration: float = 18.0
@export_group("Look")
@export_range(0.0005, 0.01, 0.0001) var mouse_sensitivity: float = 0.0022

@onready var camera: Camera3D = %Camera3D
@onready var interaction: RayCast3D = %Interaction

func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		if interaction.is_dragging():
			interaction.drag_baggage(event.relative, camera)
			get_viewport().set_input_as_handled()
			return
		rotate_y(-event.relative.x * mouse_sensitivity)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * mouse_sensitivity, -1.35, 1.35)
	elif event.is_action_pressed("interact"):
		interaction.interact()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("operate_baggage"):
		interaction.operate_baggage()
		get_viewport().set_input_as_handled()
	elif event.is_action_released("operate_baggage"):
		interaction.release_baggage()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_node_ready():
		interaction.release_baggage()

func _physics_process(delta: float) -> void:
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction: Vector3 = global_basis * Vector3(input.x, 0.0, input.y)
	var speed: float = sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	if interaction.is_dragging():
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		velocity.x = move_toward(velocity.x, direction.x * speed, acceleration * delta)
		velocity.z = move_toward(velocity.z, direction.z * speed, acceleration * delta)
		velocity = interaction.constrain_carry_velocity(velocity)
	if not is_on_floor():
		velocity += get_gravity() * delta
	else:
		velocity.y = 0.0
	move_and_slide()
