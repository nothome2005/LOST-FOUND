extends Node3D

## Headless checks for the wall-clock tick pair, the looping zipper pull,
## the surface-aware footsteps, the combination lock clicks and the toggle
## latch snaps, the exit door, the lid release click of the baggage, the fabric
## swishes and rustles, the cardboard set-down thuds and throw impacts, and the
## outdoor garden ambience.

const CLOCK_SCENE: PackedScene = preload("res://scenes/world/wall_clock.tscn")
const ZIPPER_SCENE: PackedScene = preload("res://scenes/baggage/duck_bag.tscn")
const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const TRUNK_SCENE: PackedScene = preload("res://scenes/baggage/leather_trunk.tscn")
const DOOR_SCENE: PackedScene = preload("res://scenes/world/hangar_door.tscn")
const BAG_SCENE: PackedScene = preload("res://scenes/baggage/duck_bag.tscn")
const DUCK_ITEM_SCENE: PackedScene = preload("res://scenes/items/duck_bag.tscn")
const DUFFEL_ITEM_SCENE: PackedScene = preload("res://scenes/items/travel_duffel.tscn")
const METAL_ITEM_SCENE: PackedScene = preload("res://scenes/items/metal_case.tscn")
const METAL_CASE_SCENE: PackedScene = preload("res://scenes/baggage/metal_case.tscn")
const PILE_TRUNK_SCENE: PackedScene = preload("res://scenes/items/leather_trunk_pile.tscn")

var _failures: int = 0


func _ready() -> void:
	_check_imported_streams()
	await _check_clock()
	await _check_zipper()
	await _check_footsteps()
	await _check_lock()
	await _check_latch()
	await _check_door()
	await _check_bag_opening()
	await _check_cloth()
	await _check_bag_impacts()
	await _check_ambience()
	print("AUDIO CUES RESULT: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	get_tree().quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK   ", message)
	else:
		_failures += 1
		push_error("FAIL " + message)


func _check_imported_streams() -> void:
	for path: String in [
			"res://assets/audio/clock_tick.wav",
			"res://assets/audio/clock_tock.wav",
	]:
		var stream: AudioStreamWAV = load(path)
		_check(stream != null, "%s imports" % path)
		if stream != null:
			_check(stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "%s is a one-shot" % path)
			_check(stream.get_length() > 0.15 and stream.get_length() < 0.25,
					"%s holds a single tick" % path)
	for index: int in range(1, 14):
		var path: String = "res://assets/audio/zipper_pull_%d.wav" % index
		var stream: AudioStreamWAV = load(path)
		_check(stream != null, "%s imports" % path)
		if stream != null:
			_check(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s loops forward" % path)
			_check(stream.get_length() > 0.55 and stream.get_length() < 1.6,
					"%s matches a drag-length take" % path)
	for index: int in range(1, 3):
		_check_shot_stream("res://assets/audio/footstep_soft_%d.wav" % index, "sneaker step", 0.3, 0.35)
	for index: int in range(1, 7):
		_check_shot_stream("res://assets/audio/footstep_metal_%d.wav" % index, "metal step", 0.3, 0.35)
	for index: int in range(1, 5):
		_check_shot_stream("res://assets/audio/lock_dial_%d.wav" % index, "dial click", 0.1, 0.15)
	for index: int in range(1, 3):
		_check_shot_stream("res://assets/audio/lock_unlock_%d.wav" % index, "release clunk", 0.5, 0.6)
	for index: int in range(1, 3):
		_check_shot_stream("res://assets/audio/latch_click_%d.wav" % index, "latch snap", 0.14, 0.19)
	for index: int in range(1, 3):
		_check_shot_stream("res://assets/audio/door_hinge_%d.wav" % index, "hinge creak", 0.35, 0.5)
	for index: int in range(1, 3):
		_check_shot_stream("res://assets/audio/door_close_%d.wav" % index, "door slam", 0.45, 0.65)
	_check_shot_stream("res://assets/audio/hatch_slide.wav", "hatch slide", 2.2, 2.3)
	for index: int in range(1, 5):
		_check_shot_stream("res://assets/audio/bag_open_%d.wav" % index, "handle release", 0.32, 0.46)
	for index: int in range(1, 4):
		_check_shot_stream("res://assets/audio/cloth_swish_%d.wav" % index, "camera swish", 0.5, 0.8)
	for index: int in range(1, 5):
		_check_shot_stream("res://assets/audio/cloth_rustle_%d.wav" % index, "fabric rustle", 0.62, 1.15)
	for index: int in range(1, 4):
		_check_shot_stream("res://assets/audio/bag_drop_%d.wav" % index, "set-down thud", 0.25, 0.65)
	for index: int in range(1, 6):
		_check_shot_stream("res://assets/audio/bag_hit_%d.wav" % index, "landing strike", 0.22, 0.26)
	var ambience: AudioStreamOggVorbis = load("res://assets/audio/outdoor_ambience.ogg")
	_check(ambience != null, "outdoor ambience imports")
	if ambience != null:
		_check(ambience.loop, "outdoor ambience loops")
		_check(ambience.get_length() > 165.0 and ambience.get_length() < 170.0,
				"outdoor loop keeps the whole garden take")


func _check_shot_stream(path: String, label: String, min_length: float, max_length: float) -> void:
	var stream: AudioStreamWAV = load(path)
	_check(stream != null, "%s imports" % path)
	if stream == null:
		return
	_check(stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "%s is a one-shot" % path)
	_check(stream.get_length() > min_length and stream.get_length() < max_length,
			"%s holds one %s" % [path, label])


func _check_clock() -> void:
	var clock: WallClock = CLOCK_SCENE.instantiate()
	add_child(clock)
	var audio: AudioStreamPlayer3D = clock.get_node("%TickAudio")
	_check(audio != null, "clock owns a 3D tick player")
	var pool: AudioStreamRandomizer = audio.stream as AudioStreamRandomizer
	_check(pool != null, "clock ticks use an AudioStreamRandomizer")
	if pool != null:
		_check(pool.playback_mode == AudioStreamRandomizer.PLAYBACK_SEQUENTIAL,
				"clock alternates tick and tock")
		_check(pool.streams_count == 2, "clock randomizer holds both timbres")
		_check(pool.random_pitch > 1.0, "clock ticks vary their pitch")
	var timer: Timer = clock.get_node("UpdateTimer")
	await timer.timeout
	_check(audio.playing, "clock plays its tick together with the second hand")
	clock.queue_free()
	await get_tree().process_frame


func _check_zipper() -> void:
	var bag: Node3D = ZIPPER_SCENE.instantiate()
	add_child(bag)
	var lock: BaggageLock = bag.get_node("Model/DuckBag/LockMount/ZipperPull")
	var camera: Camera3D = Camera3D.new()
	camera.position = Vector3(0.5, 0.6, 1.0)
	add_child(camera)
	camera.look_at(lock.global_position)
	var audio: ZipperSlideAudio = lock.get_node("SlideAudio")
	_check(audio != null, "zipper owns a 3D slide player")
	var pool: AudioStreamRandomizer = audio.stream as AudioStreamRandomizer
	_check(pool != null, "zipper slides use an AudioStreamRandomizer")
	if pool != null:
		_check(pool.playback_mode == AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS,
				"zipper takes avoid immediate repeats")
		_check(pool.streams_count == 13, "zipper randomizer holds thirteen takes")
		var slots_loaded: bool = true
		for slot: int in range(pool.streams_count):
			if pool.get_stream(slot) == null:
				slots_loaded = false
		_check(slots_loaded, "every zipper take resolves to a stream")
		_check(pool.random_pitch > 1.0, "zipper takes vary their pitch")
	var area: Area3D = lock.get_node("Slider/PickArea")
	lock.set_available(true)
	_check(lock.begin_drag(area), "zipper slider can be grabbed")
	for direction: Vector2 in [Vector2(30, 0), Vector2(-30, 0), Vector2(0, 30), Vector2(0, -30)]:
		lock.drag(direction, camera)
	_check(audio.playing, "zipper loop starts while the slider moves")
	await get_tree().create_timer(0.25).timeout
	_check(not audio.playing, "silence timer stops the loop when the slider holds still")
	lock.begin_drag(area)
	for direction: Vector2 in [Vector2(30, 0), Vector2(-30, 0)]:
		lock.drag(direction, camera)
	_check(audio.playing, "zipper loop restarts on the next pull")
	lock.end_drag()
	_check(not audio.playing, "releasing the slider stops the loop")
	lock.reset_lock()
	await get_tree().create_timer(0.05).timeout
	_check(audio.playing and is_equal_approx(audio.pitch_scale, audio.return_pitch),
			"closing stroke plays with a lower pitch")
	await get_tree().create_timer(0.6).timeout
	_check(not audio.playing, "closing stroke stops once the slider parks")
	bag.queue_free()
	camera.queue_free()


func _check_footsteps() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(30, 1, 30)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	add_child(floor_body)
	var player: CharacterBody3D = PLAYER_SCENE.instantiate()
	add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	await get_tree().create_timer(0.2).timeout
	var footsteps: FootstepAudio = player.get_node("Footsteps")
	_check(footsteps.floor_ray.is_colliding(), "footstep probe reports the floor under the player")
	var soft: AudioStreamPlayer3D = footsteps.soft_steps
	var metal: AudioStreamPlayer3D = footsteps.metal_steps
	var soft_pool: AudioStreamRandomizer = soft.stream as AudioStreamRandomizer
	var metal_pool: AudioStreamRandomizer = metal.stream as AudioStreamRandomizer
	_check(soft_pool != null and soft_pool.streams_count == 2, "sneaker steps hold two takes")
	_check(metal_pool != null and metal_pool.streams_count == 6, "metal steps hold six takes")
	if soft_pool != null:
		_check(soft_pool.playback_mode == AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS,
				"sneaker takes avoid immediate repeats")
	if metal_pool != null:
		_check(metal_pool.playback_mode == AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS,
				"metal takes avoid immediate repeats")
	Input.action_press("move_forward")
	await get_tree().create_timer(0.15).timeout
	_check(soft.playing, "sneaker step plays while walking on the hangar floor")
	_check(not metal.playing, "metal steps stay silent on the hangar floor")
	await get_tree().create_timer(0.55).timeout
	_check(footsteps.step_timer.wait_time > 0.3 and footsteps.step_timer.wait_time < 0.45,
			"step cadence follows the walking speed")
	Input.action_release("move_forward")
	await get_tree().create_timer(0.6).timeout
	_check(not soft.playing, "steps stop when the player stands still")
	floor_body.add_to_group(&"aircraft")
	Input.action_press("move_forward")
	await get_tree().create_timer(0.15).timeout
	_check(metal.playing, "metal steps play on an aircraft surface")
	Input.action_release("move_forward")
	player.queue_free()
	floor_body.queue_free()
	await get_tree().process_frame


func _check_lock() -> void:
	var trunk: Node3D = TRUNK_SCENE.instantiate()
	add_child(trunk)
	var lock: BaggageLock = trunk.get_node("Model/LeatherTrunk/LockMount/CombinationLock")
	var dial_audio: AudioStreamPlayer3D = lock.get_node("DialAudio")
	var unlock_audio: AudioStreamPlayer3D = lock.get_node("UnlockAudio")
	var dial_pool: AudioStreamRandomizer = dial_audio.stream as AudioStreamRandomizer
	var unlock_pool: AudioStreamRandomizer = unlock_audio.stream as AudioStreamRandomizer
	_check(dial_pool != null and dial_pool.streams_count == 4, "combination dials hold four clicks")
	_check(unlock_pool != null and unlock_pool.streams_count == 2, "unlock holds two clunks")
	if dial_pool != null:
		_check(dial_pool.playback_mode == AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS,
				"dial clicks avoid immediate repeats")
	if unlock_pool != null:
		_check(unlock_pool.playback_mode == AudioStreamRandomizer.PLAYBACK_SEQUENTIAL,
				"unlock alternates its clunks")
	lock.set_available(true)
	lock.operate(lock.targets[0])
	await get_tree().create_timer(lock.dial_turn_duration + 0.06).timeout
	_check(dial_audio.playing, "dial clicks as it settles into the detent")
	_check(not lock.is_released(), "a single digit does not open the lock")
	lock.operate(lock.targets[1])
	lock.operate(lock.targets[1])
	await get_tree().create_timer(lock.dial_turn_duration + 0.06).timeout
	_check(not lock.is_released(), "two digits do not open the lock")
	lock.operate(lock.targets[2])
	lock.operate(lock.targets[2])
	lock.operate(lock.targets[2])
	await get_tree().create_timer(lock.dial_turn_duration + 0.06).timeout
	_check(lock.is_released(), "the correct combination releases the lock")
	_check(unlock_audio.playing, "release clunk plays when the combination opens")
	trunk.queue_free()
	await get_tree().process_frame


func _check_latch() -> void:
	var metal_case: BaggageOpening = METAL_CASE_SCENE.instantiate()
	add_child(metal_case)
	var latch: BaggageLock = metal_case.get_node("Model/MetalCase/LockMountLeft/ToggleLatch")
	for path: String in [
			"Model/MetalCase/LockMountLeft/ToggleLatch",
			"Model/MetalCase/LockMountRight/ToggleLatch",
	]:
		var mechanism: BaggageLock = metal_case.get_node(path)
		var audio: AudioStreamPlayer3D = mechanism.get_node("UnlockAudio")
		var pool: AudioStreamRandomizer = audio.stream as AudioStreamRandomizer
		_check(mechanism.unlock_audio == audio, "%s wires its latch snap" % path)
		_check(pool != null and pool.streams_count == 2, "%s holds two latch snaps" % path)
	latch.set_available(true)
	latch.operate(latch.targets[0])
	_check(latch.is_releasing(), "the latch starts its release flip")
	await get_tree().create_timer(0.55).timeout
	_check(latch.is_released(), "the latch finishes its release flip")
	var snap: AudioStreamPlayer3D = latch.get_node("UnlockAudio")
	_check(snap.playing, "the latch snaps as it settles open")
	metal_case.queue_free()
	await get_tree().process_frame


func _check_door() -> void:
	var door: HangarDoor = DOOR_SCENE.instantiate()
	add_child(door)
	var hinge: AudioStreamPlayer3D = door.get_node("HingeAudio")
	var slam: AudioStreamPlayer3D = door.get_node("CloseAudio")
	_check(door.hinge_audio == hinge and door.close_audio == slam,
			"door exports point at its audio players")
	var hinge_pool: AudioStreamRandomizer = hinge.stream as AudioStreamRandomizer
	var slam_pool: AudioStreamRandomizer = slam.stream as AudioStreamRandomizer
	_check(hinge_pool != null and hinge_pool.streams_count == 2, "hinge creaks hold two takes")
	_check(slam_pool != null and slam_pool.streams_count == 2, "door slams hold two takes")
	if hinge_pool != null:
		_check(hinge_pool.playback_mode == AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS,
				"hinge creaks avoid immediate repeats")
	if slam_pool != null:
		_check(slam_pool.playback_mode == AudioStreamRandomizer.PLAYBACK_SEQUENTIAL,
				"door slams alternate their takes")
	var leaf: AnimatableBody3D = door.get_node("LeafCollision")
	door.toggle_door()
	_check(door.is_open and hinge.playing, "opening swing creaks and marks the leaf open")
	door.toggle_door()
	_check(door.is_open, "a second press is ignored while the leaf swings")
	await get_tree().create_timer(1.4).timeout
	_check(absf(leaf.rotation.y + 1.7453293) < 0.02, "leaf rests fully open against the stoop")
	door.toggle_door()
	_check(not door.is_open and hinge.playing, "closing swing creaks on the way back")
	await get_tree().create_timer(1.0).timeout
	_check(slam.playing, "slam lands when the leaf reaches the frame")
	_check(absf(leaf.rotation.y) < 0.02, "leaf rests shut in the frame")
	door.force_close_and_lock()
	door.toggle_door()
	_check(door.is_locked and not door.is_open, "a locked door refuses to swing")
	door.queue_free()
	await get_tree().process_frame


func _check_bag_opening() -> void:
	for path: String in [
			"res://scenes/baggage/duck_bag.tscn",
			"res://scenes/baggage/leather_trunk.tscn",
			"res://scenes/baggage/metal_case.tscn",
			"res://scenes/baggage/spinner_suitcase.tscn",
			"res://scenes/baggage/travel_duffel.tscn",
	]:
		var scene: PackedScene = load(path)
		var baggage: BaggageOpening = scene.instantiate()
		var player: AudioStreamPlayer3D = baggage.get_node("OpenAudio")
		_check(baggage.open_audio == player, "%s wires its open click" % path)
		baggage.free()
	var bag: BaggageOpening = BAG_SCENE.instantiate()
	add_child(bag)
	var audio: AudioStreamPlayer3D = bag.get_node("OpenAudio")
	var pool: AudioStreamRandomizer = audio.stream as AudioStreamRandomizer
	_check(pool != null and pool.streams_count == 4, "handle pool holds four release clicks")
	if pool != null:
		_check(pool.playback_mode == AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS,
				"handle clicks avoid immediate repeats")
		_check(pool.random_pitch > 1.0, "handle clicks vary their pitch")
	_check(not audio.playing, "the lid stays silent while shut")
	bag._set_lid_progress(0.2)
	_check(audio.playing, "pulling the lid open plays the handle release")
	bag._set_lid_progress(0.0)
	await get_tree().create_timer(0.8).timeout
	_check(not audio.playing, "the release click runs out")
	bag._set_lid_progress(0.15)
	_check(audio.playing, "a fresh pull from shut cues the click again")
	bag.queue_free()
	await get_tree().process_frame


func _check_cloth() -> void:
	var swish_pool: AudioStreamRandomizer = load("res://resources/audio/cloth_swishes.tres")
	var rustle_pool: AudioStreamRandomizer = load("res://resources/audio/cloth_rustles.tres")
	_check(swish_pool != null and swish_pool.streams_count == 3, "camera swishes hold three takes")
	_check(rustle_pool != null and rustle_pool.streams_count == 4, "fabric rustles hold four takes")
	if swish_pool != null:
		_check(swish_pool.playback_mode == AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS,
				"camera swishes avoid immediate repeats")
		_check(swish_pool.random_pitch > 1.0, "camera swishes vary their pitch")
	if rustle_pool != null:
		_check(rustle_pool.playback_mode == AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS,
				"fabric rustles avoid immediate repeats")
		_check(rustle_pool.random_pitch > 1.0, "fabric rustles vary their pitch")

	var player: CharacterBody3D = PLAYER_SCENE.instantiate()
	add_child(player)
	var inspection_audio: AudioStreamPlayer = player.get_node("%InspectionAudio")
	_check(inspection_audio != null and inspection_audio.stream == swish_pool,
			"player carries the camera swish")
	var bag: RigidBody3D = DUCK_ITEM_SCENE.instantiate()
	bag.freeze = true
	add_child(bag)
	bag.global_position = Vector3(0.0, 1.42, -1.0)
	var viewpoint: Marker3D = Marker3D.new()
	add_child(viewpoint)
	viewpoint.global_position = Vector3(0.0, 1.65, -0.9)
	bag.set("inspection_view", viewpoint)
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.call("_begin_inspection")
	_check(player.call("is_inspecting"), "the aimed case docks into the inspection camera")
	_check(inspection_audio.playing, "swish plays when the camera slides to the workbench")
	inspection_audio.stop()
	player.call("_end_inspection", true)
	_check(inspection_audio.playing, "swish plays again on the way back")
	player.queue_free()
	bag.queue_free()
	viewpoint.queue_free()
	await get_tree().process_frame

	var anchor: Node3D = Node3D.new()
	add_child(anchor)
	var duffel: RigidBody3D = DUFFEL_ITEM_SCENE.instantiate()
	add_child(duffel)
	duffel.global_position = Vector3(2.0, 1.0, 2.0)
	var duffel_audio: AudioStreamPlayer3D = duffel.get_node("ClothAudio")
	_check(duffel.get("cloth_audio") == duffel_audio, "the soft duffel wires its fabric rustle")
	_check(duffel_audio.stream == rustle_pool, "the duffel uses the fabric rustle pool")
	duffel.pick_up(anchor)
	_check(duffel_audio.playing, "lifting the fabric duffel rustles")
	duffel_audio.stop()
	duffel.place(Transform3D(Basis(), Vector3(2.0, 2.0, 2.0)))
	_check(duffel_audio.playing, "setting the fabric duffel down rustles too")
	duffel.queue_free()
	anchor.queue_free()

	var duck: RigidBody3D = DUCK_ITEM_SCENE.instantiate()
	add_child(duck)
	var duck_audio: AudioStreamPlayer3D = duck.get_node("ClothAudio")
	_check(duck.get("cloth_audio") == duck_audio and duck_audio.stream == rustle_pool,
			"the plush duck bag wires the same fabric rustle pool")
	duck.queue_free()
	var metal: RigidBody3D = METAL_ITEM_SCENE.instantiate()
	add_child(metal)
	_check(metal.get("cloth_audio") == null, "hard cases stay silent when lifted")
	metal.queue_free()
	await get_tree().process_frame


func _check_bag_impacts() -> void:
	var drop_pool: AudioStreamRandomizer = load("res://resources/audio/bag_drops.tres")
	var hit_pool: AudioStreamRandomizer = load("res://resources/audio/bag_hits.tres")
	_check(drop_pool != null and drop_pool.streams_count == 3, "set-down thuds hold three takes")
	_check(hit_pool != null and hit_pool.streams_count == 5, "landing strikes hold five takes")
	if drop_pool != null:
		_check(drop_pool.playback_mode == AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS,
				"set-down thuds avoid immediate repeats")
		_check(drop_pool.random_pitch > 1.0, "set-down thuds vary their pitch")
	if hit_pool != null:
		_check(hit_pool.playback_mode == AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS,
				"landing strikes avoid immediate repeats")
		_check(hit_pool.random_pitch > 1.0, "landing strikes vary their pitch")
	for path: String in [
			"res://scenes/items/duck_bag.tscn",
			"res://scenes/items/travel_duffel.tscn",
			"res://scenes/items/leather_trunk.tscn",
			"res://scenes/items/metal_case.tscn",
			"res://scenes/items/spinner_suitcase.tscn",
	]:
		var scene: PackedScene = load(path)
		var bag: RigidBody3D = scene.instantiate()
		var drop_player: AudioStreamPlayer3D = bag.get_node("DropAudio")
		var hit_player: AudioStreamPlayer3D = bag.get_node("ImpactAudio")
		_check(bag.get("drop_audio") == drop_player and drop_player.stream == drop_pool,
				"%s wires its set-down thud" % path)
		_check(bag.get("impact_audio") == hit_player and hit_player.stream == hit_pool,
				"%s wires its landing strike" % path)
		bag.free()

	for path: String in [
			"res://scenes/items/duck_bag_pile.tscn",
			"res://scenes/items/travel_duffel_pile.tscn",
			"res://scenes/items/leather_trunk_pile.tscn",
			"res://scenes/items/metal_case_pile.tscn",
			"res://scenes/items/spinner_suitcase_pile.tscn",
	]:
		var scene: PackedScene = load(path)
		var pile: RigidBody3D = scene.instantiate()
		add_child(pile)
		var pile_drop: AudioStreamPlayer3D = pile.get_node("DropAudio")
		var pile_hit: AudioStreamPlayer3D = pile.get_node("ImpactAudio")
		_check(pile.get("drop_audio") == pile_drop and pile_drop.stream == drop_pool,
				"%s wires its set-down thud" % path)
		_check(pile.get("impact_audio") == pile_hit and pile_hit.stream == hit_pool,
				"%s wires its landing strike" % path)
		pile.free()

	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(30, 1, 30)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	add_child(floor_body)

	var duck: RigidBody3D = DUCK_ITEM_SCENE.instantiate()
	add_child(duck)
	var drop_audio: AudioStreamPlayer3D = duck.get_node("DropAudio")
	duck.global_position = Vector3(3.0, 0.5, 3.0)
	duck.place(Transform3D(Basis(), Vector3(3.0, 0.1, 3.0)))
	_check(drop_audio.playing, "setting a bag down plays the cardboard thud")

	var metal: RigidBody3D = METAL_ITEM_SCENE.instantiate()
	add_child(metal)
	var impact_audio: AudioStreamPlayer3D = metal.get_node("ImpactAudio")
	metal.global_position = Vector3(6.0, 2.0, 6.0)
	metal.throw(Vector3.ZERO, Vector3.ZERO)
	_check(metal.contact_monitor, "a thrown bag starts watching for its landing")
	var struck: bool = false
	for frame: int in range(120):
		await get_tree().physics_frame
		if impact_audio.playing:
			struck = true
			break
	_check(struck, "the landing strike plays when the thrown bag hits the floor")
	await get_tree().physics_frame
	_check(not metal.contact_monitor, "landing watch stops after the first impact")

	var pile_trunk: RigidBody3D = PILE_TRUNK_SCENE.instantiate()
	add_child(pile_trunk)
	var pile_impact: AudioStreamPlayer3D = pile_trunk.get_node("ImpactAudio")
	pile_trunk.global_position = Vector3(9.0, 2.0, 9.0)
	pile_trunk.throw(Vector3.ZERO, Vector3.ZERO)
	_check(pile_trunk.contact_monitor, "a thrown pile bag starts watching for its landing")
	var pile_struck: bool = false
	for frame: int in range(120):
		await get_tree().physics_frame
		if pile_impact.playing:
			pile_struck = true
			break
	_check(pile_struck, "the landing strike plays when a thrown pile bag hits the floor")
	await get_tree().physics_frame
	_check(not pile_trunk.contact_monitor, "a pile bag stops watching after the first impact")
	pile_trunk.queue_free()

	metal.queue_free()
	duck.queue_free()
	floor_body.queue_free()
	await get_tree().process_frame


func _check_ambience() -> void:
	var scene: PackedScene = load("res://scenes/world/outdoor_ambience.tscn")
	var ambience: OutdoorAmbience = scene.instantiate() as OutdoorAmbience
	add_child(ambience)
	_check(ambience.playing, "outdoor ambience starts together with the world")
	_check(ambience.stream is AudioStreamOggVorbis
			and (ambience.stream as AudioStreamOggVorbis).loop,
			"outdoor ambience plays a seamless loop")
	ambience._on_interior_changed(true)
	_check(is_equal_approx(ambience.volume_db, ambience.indoor_volume_db),
			"the garden starts muffled while the player is inside")
	ambience._on_interior_changed(false)
	await get_tree().create_timer(ambience.transition_duration + 0.15).timeout
	_check(is_equal_approx(ambience.volume_db, ambience.outdoor_volume_db),
			"stepping outside brings the garden to full level")
	ambience._on_interior_changed(true)
	await get_tree().create_timer(ambience.transition_duration + 0.15).timeout
	_check(is_equal_approx(ambience.volume_db, ambience.indoor_volume_db),
			"the garden fades under the hangar roof")
	ambience.queue_free()
	await get_tree().process_frame

	var world: Node = load("res://scenes/world/main.tscn").instantiate()
	var ambience_node: OutdoorAmbience = world.get_node("OutdoorAmbience") as OutdoorAmbience
	var blender: EnvironmentBlender = world.get_node("Hangar/WorldEnvironment") as EnvironmentBlender
	var wired: bool = false
	for connection: Dictionary in blender.get_signal_connection_list("interior_changed"):
		if connection.callable.get_object() == ambience_node:
			wired = true
	_check(wired, "the hangar interior blend drives the outdoor ambience")
	world.free()
