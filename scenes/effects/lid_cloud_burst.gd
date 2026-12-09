extends Node3D

## Keeps the newly emitted clouds just outside the closed lid.
const EDGE_OFFSET: float = 0.021

@onready var _front: CPUParticles3D = %FrontClouds
@onready var _left: CPUParticles3D = %LeftClouds
@onready var _right: CPUParticles3D = %RightClouds


## Reuses three small emitters at the free edges of the case that the player shut.
func play_at_seam(seam: Transform3D, along_zipper: bool) -> void:
	var half_size: Vector2 = Vector2(seam.basis.x.length(), seam.basis.z.length())
	var orientation: Basis = seam.basis.orthonormalized()
	global_transform = Transform3D(orientation, seam.origin + orientation.y * EDGE_OFFSET)
	_front.position.z = -half_size.y - EDGE_OFFSET
	var side_x: float = half_size.x + EDGE_OFFSET
	var side_z: float = 0.0 if along_zipper else -half_size.y * 0.40
	_left.position = Vector3(-side_x, 0.0, side_z)
	_right.position = Vector3(side_x, 0.0, side_z)

	var side_turn: float = 90.0 if along_zipper else 66.0
	_left.rotation_degrees.y = side_turn
	_right.rotation_degrees.y = -side_turn
	if not along_zipper:
		_front.restart()
	_left.restart()
	_right.restart()
