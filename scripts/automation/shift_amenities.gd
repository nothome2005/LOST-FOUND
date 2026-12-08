extends Node

## Operates the purchased desk appliances and cassette collection.
@export var coffee_duration: float = 180.0
@export var coffee_multiplier: float = 1.3
@export var tapes: Array[AudioStream]

@onready var _economy: DirectiveEconomy = get_node("/root/Directives") as DirectiveEconomy
@onready var _deck_audio: AudioStreamPlayer3D = %CassetteAudio

var _track: int


func _on_appliance_operated(product: StringName) -> void:
	match product:
		&"tape_player":
			if _deck_audio.playing:
				_deck_audio.stop()
			else:
				_play_tape()
		&"cassette_set":
			if not _economy.owns_equipment(&"tape_player"):
				_economy.notification_posted.emit("CASSETTE COLLECTION", "Order Tape Deck & Cassette 01 first.", false)
				return
			if not tapes.is_empty():
				_track = (_track + 1) % tapes.size()
				_play_tape()
		&"coffee_maker":
			get_tree().call_group(&"player", &"apply_coffee", coffee_multiplier, coffee_duration)
			_economy.notification_posted.emit("COFFEE BREAK", "+30% walking speed · 3 minutes", true)
		&"desk_fan":
			var fan: Node = get_parent().get_node_or_null("%DeskFan")
			if fan != null:
				var anim: AnimationPlayer = fan.get_node_or_null("%MachineAnimation") as AnimationPlayer
				var audio: AudioStreamPlayer3D = fan.get_node_or_null("%MachineAudio") as AudioStreamPlayer3D
				var turning_off: bool = anim != null and anim.is_playing()
				if anim != null:
					if turning_off:
						anim.pause()
					else:
						anim.play(&"Idle")
				if audio != null:
					if turning_off:
						audio.stop()
					else:
						audio.play()


func _play_tape() -> void:
	if tapes.is_empty():
		return
	_deck_audio.stream = tapes[_track]
	_deck_audio.play()


func _on_cassette_finished() -> void:
	_play_tape()
