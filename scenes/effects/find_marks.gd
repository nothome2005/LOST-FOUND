extends Sprite3D

## A single world-space flipbook shared by the player's manual find actions.
@onready var _clips: AnimationPlayer = %AnimationPlayer


## Leaves a few inward strokes at the spot the player's hand lifts the find from.
func on_pickup(item: RigidBody3D) -> void:
	var find: FindItem = item as FindItem
	if find != null and not find.is_in_group(&"intake_bin"):
		_play_mark(&"pickup", find)


## Sweeps a glint across the top of the exhibit after its final pose is set.
func on_exhibited(item: FindItem) -> void:
	_play_mark(&"exhibit", item)


func _play_mark(clip: StringName, item: FindItem) -> void:
	global_position = item.to_global(item.get_carry_pivot_offset())
	global_position.y += item.get_half_extents_in_basis(item.global_basis).y
	_clips.stop()
	_clips.play(clip)
	_clips.advance(0.0)
	show()
