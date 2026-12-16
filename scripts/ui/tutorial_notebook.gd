class_name TutorialNotebook
extends Control

const TutorialKeycaps = preload("res://scripts/ui/tutorial_keycaps.gd")

## Hanging spiral-bound tutorial notebook with slide-down, 3D perspective unfold,
## page-flip, and fold-away animations.

signal opened
signal closed
signal confirmed
signal page_changed(page_index: int)

@export_group("Data")
@export var notebook_data: TutorialNotebookData
@export var open_on_ready: bool = false
@export var handle_keyboard_input: bool = true
@export_group("Testing")
@export var always_restart_tutorial: bool = false
@export_group("Animation")
@export_range(0.15, 1.5, 0.01, "suffix:s") var slide_in_duration: float = 0.52
@export_range(0.0, 0.8, 0.01, "suffix:s") var closed_hold_duration: float = 0.18
@export_range(0.2, 1.5, 0.01, "suffix:s") var unfold_duration: float = 0.64
@export_range(0.0, 2.0, 0.05, "suffix:deg") var idle_sway_degrees: float = 0.28
@export_range(1.0, 12.0, 0.5, "suffix:s") var preview_loop_duration: float = 4.5

const _HIDDEN_Y: float = -450.0
const _HALF_PI_SAFE: float = 1.555
const _CONFIRM_REST_Y: float = 678.0

@onready var _hanging_rig: Control = %HangingRig
@onready var _right_dock: Control = %RightDock
@onready var _front_cover_flip: SubViewportContainer = %FrontCoverFlip
@onready var _bottom_half_flip: SubViewportContainer = %BottomHalfFlip
@onready var _cover_title_label: Label = %CoverTitleLabel
@onready var _cover_subtitle_label: Label = %CoverSubtitleLabel
@onready var _step_title_label: Label = %StepTitleLabel
@onready var _step_subtitle_label: Label = %StepSubtitleLabel
@onready var _preview_texture: TextureRect = %PreviewTexture
@onready var _preview_video: VideoStreamPlayer = %PreviewVideo
@onready var _media_badge_label: Label = %MediaBadgeLabel
@onready var _rec_dot: Panel = %RecDot
@onready var _video_progress: ProgressBar = %VideoProgress
@onready var _section_tag_label: Label = %SectionTagLabel
@onready var _top_page_content: Control = %TopPageContent
@onready var _instructions_heading: RichTextLabel = %InstructionsHeadingLabel
@onready var _instructions_body: RichTextLabel = %InstructionsRichText
@onready var _sticky_note: Control = %StickyNote
@onready var _tip_label: RichTextLabel = %TipLabel
@onready var _prev_page_button: Button = %PrevPageButton
@onready var _next_page_button: Button = %NextPageButton
@onready var _page_counter_label: Label = %PageCounterLabel
@onready var _pagination_row: HBoxContainer = %PaginationRow
@onready var _confirm_anchor: Control = %ConfirmButtonAnchor
@onready var _confirm_button: Button = %ConfirmButton
@onready var _confirm_action_label: Label = %ConfirmActionLabel

var _current_page_index: int = 0
var _visible_pages: Array[TutorialPageData] = []
var _is_open: bool = false
var _is_animating: bool = false
var _main_tween: Tween
var _page_tween: Tween
var _preview_tween: Tween
var _rec_tween: Tween
var _sticky_tween: Tween
var _preview_duration: float
var _idle_time: float = 0.0
var _front_mat: ShaderMaterial
var _bottom_mat: ShaderMaterial


func _ready() -> void:
	_front_mat = _front_cover_flip.material as ShaderMaterial
	if _front_mat != null:
		_front_mat = _front_mat.duplicate() as ShaderMaterial
		_front_cover_flip.material = _front_mat
	_bottom_mat = _bottom_half_flip.material as ShaderMaterial
	if _bottom_mat != null:
		_bottom_mat = _bottom_mat.duplicate() as ShaderMaterial
		_bottom_half_flip.material = _bottom_mat

	_prev_page_button.pressed.connect(prev_page)
	_next_page_button.pressed.connect(next_page)
	_confirm_button.pressed.connect(confirm)
	UiFeedback.attach_button(_confirm_button, 1.03, 0.97, 0.12)
	UiFeedback.attach_button(_prev_page_button, 1.08, 0.94, 0.1)
	UiFeedback.attach_button(_next_page_button, 1.08, 0.94, 0.1)

	_apply_cover_data()
	if notebook_data != null:
		_visible_pages.assign(notebook_data.pages)
	if open_on_ready:
		_apply_page_data(0)
		open_notebook(0)
	else:
		_set_instant_hidden()


func _process(delta: float) -> void:
	if _preview_video.is_playing():
		var duration: float = _preview_video.get_stream_length()
		_video_progress.value = 100.0 * _preview_video.stream_position / (duration if duration > 0.0 else _preview_duration)
	if _is_open and not _is_animating and idle_sway_degrees > 0.0:
		_idle_time += delta
		_hanging_rig.rotation_degrees = sin(_idle_time * 1.35) * idle_sway_degrees


func _unhandled_key_input(event: InputEvent) -> void:
	if not handle_keyboard_input or not visible:
		return
	if event.is_action_pressed(&"tutorial_confirm"):
		confirm()
	elif event.is_action_pressed(&"tutorial_previous"):
		prev_page()
	elif event.is_action_pressed(&"tutorial_next"):
		next_page()
	else:
		return
	get_viewport().set_input_as_handled()


func open_steps(step_ids: Array[StringName], start_step: StringName = &"") -> bool:
	_visible_pages.clear()
	var start_page: int = 0
	for page: TutorialPageData in notebook_data.pages:
		if page != null and step_ids.has(page.step_id):
			if page.step_id == start_step:
				start_page = _visible_pages.size()
			_visible_pages.append(page)
	if _visible_pages.is_empty():
		return false
	open_notebook(start_page)
	return true


func dismiss() -> void:
	if not visible:
		return
	_kill_tweens()
	_set_instant_hidden()
	closed.emit()


func confirm() -> void:
	if not visible:
		return
	_kill_tweens()
	_set_instant_hidden()
	confirmed.emit()
	closed.emit()


func set_surface_visible(enabled: bool) -> void:
	if _right_dock.visible != enabled:
		_right_dock.visible = enabled
		_preview_video.paused = not enabled


func get_visible_dock_left() -> float:
	return _right_dock.get_global_rect().position.x if _right_dock.is_visible_in_tree() else INF


func set_bench_pointer_active(active: bool) -> void:
	_bottom_half_flip.mouse_filter = Control.MOUSE_FILTER_IGNORE if active else Control.MOUSE_FILTER_STOP
	var ptr: Vector2 = get_global_mouse_position()
	var over_confirm: bool = _confirm_button.is_visible_in_tree() and _confirm_button.get_global_rect().has_point(ptr)
	_right_dock.modulate.a = 0.12 if (active and not over_confirm and _right_dock.get_global_rect().has_point(ptr)) else 1.0


func open_notebook(start_page: int = 0) -> void:
	_kill_tweens()
	_apply_cover_data()
	_apply_page_data(start_page)
	visible = true
	_top_page_content.modulate.a = 1.0
	_is_open = false
	_is_animating = true
	_idle_time = 0.0
	_hanging_rig.position = Vector2(0.0, _HIDDEN_Y)
	_hanging_rig.rotation_degrees = -2.4
	_front_cover_flip.visible = true
	_set_front_flip_angle(0.0)
	_bottom_half_flip.visible = false
	_set_bottom_flip_angle(_HALF_PI_SAFE)
	_confirm_anchor.visible = false
	_confirm_anchor.modulate.a = 0.0
	_confirm_anchor.position.y = _CONFIRM_REST_Y - 14.0

	var half_unfold: float = unfold_duration * 0.46
	var second_unfold: float = unfold_duration * 0.54
	_main_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_main_tween.tween_property(_hanging_rig, "position:y", 0.0, slide_in_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_main_tween.parallel().tween_property(_hanging_rig, "rotation_degrees", 1.15, slide_in_duration * 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_main_tween.chain().tween_property(_hanging_rig, "rotation_degrees", 0.0, maxf(closed_hold_duration, 0.14)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if closed_hold_duration > 0.14:
		_main_tween.tween_interval(closed_hold_duration - 0.14)
	_main_tween.tween_method(_set_front_flip_angle, 0.0, _HALF_PI_SAFE, half_unfold).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_main_tween.tween_callback(_on_unfold_midpoint)
	_main_tween.tween_method(_set_bottom_flip_angle, _HALF_PI_SAFE, 0.0, second_unfold).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_main_tween.parallel().tween_property(_hanging_rig, "position:y", 7.0, second_unfold * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_main_tween.parallel().tween_property(_hanging_rig, "rotation_degrees", 0.85, second_unfold * 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_main_tween.tween_property(_hanging_rig, "position:y", 0.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_main_tween.parallel().tween_property(_hanging_rig, "rotation_degrees", 0.0, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_main_tween.parallel().tween_callback(func() -> void: _confirm_anchor.visible = true)
	_main_tween.parallel().tween_property(_confirm_anchor, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_main_tween.parallel().tween_property(_confirm_anchor, "position:y", _CONFIRM_REST_Y, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_main_tween.tween_callback(_on_open_finished)


func close_notebook() -> void:
	if not visible or (not _is_open and not _is_animating):
		return
	_kill_tweens()
	_is_open = false
	_is_animating = true
	var half_fold: float = unfold_duration * 0.38
	_main_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_main_tween.tween_property(_confirm_anchor, "modulate:a", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_main_tween.parallel().tween_property(_confirm_anchor, "position:y", _CONFIRM_REST_Y - 12.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_main_tween.tween_callback(func() -> void: _confirm_anchor.visible = false)
	_main_tween.tween_method(_set_bottom_flip_angle, 0.0, _HALF_PI_SAFE, half_fold).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_main_tween.tween_callback(_on_fold_midpoint)
	_main_tween.tween_method(_set_front_flip_angle, _HALF_PI_SAFE, 0.0, half_fold).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_main_tween.parallel().tween_property(_hanging_rig, "position:y", -6.0, half_fold * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_main_tween.tween_property(_hanging_rig, "position:y", 8.0, 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_main_tween.tween_property(_hanging_rig, "position:y", _HIDDEN_Y, slide_in_duration * 0.72).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_main_tween.parallel().tween_property(_hanging_rig, "rotation_degrees", -2.0, slide_in_duration * 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_main_tween.tween_callback(_on_close_finished)


func next_page() -> void:
	if _visible_pages.size() > 1 and _is_open and not _is_animating:
		go_to_page((_current_page_index + 1) % _visible_pages.size())


func prev_page() -> void:
	if _visible_pages.size() > 1 and _is_open and not _is_animating:
		go_to_page((_current_page_index - 1 + _visible_pages.size()) % _visible_pages.size())


func go_to_page(index: int) -> void:
	if _visible_pages.is_empty():
		return
	var target_index: int = clampi(index, 0, _visible_pages.size() - 1)
	if target_index == _current_page_index:
		return
	if _page_tween != null and _page_tween.is_running():
		_page_tween.kill()
	var sway_dir: float = 1.0 if target_index > _current_page_index else -1.0
	_page_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_page_tween.tween_method(_set_bottom_flip_angle, 0.0, 0.92, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_page_tween.parallel().tween_property(_top_page_content, "modulate:a", 0.35, 0.11)
	_page_tween.parallel().tween_property(_hanging_rig, "rotation_degrees", sway_dir * 0.85, 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_page_tween.tween_callback(func() -> void:
		_apply_page_data(target_index)
		_start_preview()
		_animate_sticky_note()
		page_changed.emit(_current_page_index))
	_page_tween.tween_method(_set_bottom_flip_angle, 0.92, 0.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_page_tween.parallel().tween_property(_top_page_content, "modulate:a", 1.0, 0.14)
	_page_tween.parallel().tween_property(_hanging_rig, "rotation_degrees", 0.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func set_preview_state(rig_y: float, front_angle: float, bottom_angle: float, show_front: bool, show_bottom: bool, show_confirm: bool) -> void:
	_kill_tweens()
	visible = true
	_is_animating = false
	_is_open = show_bottom and bottom_angle <= 0.01
	_hanging_rig.position = Vector2(0.0, rig_y)
	_hanging_rig.rotation_degrees = 0.0
	_front_cover_flip.visible = show_front
	_set_front_flip_angle(front_angle)
	_bottom_half_flip.visible = show_bottom
	_set_bottom_flip_angle(bottom_angle)
	_confirm_anchor.visible = show_confirm
	_confirm_anchor.modulate.a = 1.0 if show_confirm else 0.0
	_confirm_anchor.position.y = _CONFIRM_REST_Y
	if show_bottom:
		_start_preview()
	else:
		_stop_preview()


func is_notebook_open() -> bool: return _is_open
func set_objective_progress(progress: String) -> void: _section_tag_label.text = progress


func _on_unfold_midpoint() -> void:
	_front_cover_flip.visible = false
	_bottom_half_flip.visible = true
	_set_bottom_flip_angle(_HALF_PI_SAFE)
	_start_preview()


func _on_fold_midpoint() -> void:
	_bottom_half_flip.visible = false
	_front_cover_flip.visible = true
	_set_front_flip_angle(_HALF_PI_SAFE)


func _on_open_finished() -> void:
	_is_animating = false
	_is_open = true
	_idle_time = 0.0
	_set_bottom_flip_angle(0.0)
	_animate_sticky_note()
	opened.emit()


func _on_close_finished() -> void:
	_is_animating = false
	_is_open = false
	visible = false
	_stop_preview()
	closed.emit()


func _set_instant_hidden() -> void:
	visible = false
	_stop_preview()
	_is_open = false
	_is_animating = false
	_hanging_rig.position = Vector2(0.0, _HIDDEN_Y)
	_front_cover_flip.visible = true
	_set_front_flip_angle(0.0)
	_bottom_half_flip.visible = false
	_set_bottom_flip_angle(_HALF_PI_SAFE)
	_confirm_anchor.visible = false
	_confirm_anchor.modulate.a = 0.0


func _apply_cover_data() -> void:
	if notebook_data == null:
		return
	_cover_title_label.text = notebook_data.cover_title
	_cover_subtitle_label.text = notebook_data.cover_subtitle
	var label_text: String = notebook_data.confirm_label
	for prefix: String in ["[ ENTER ]", "[ENTER]"]:
		if label_text.begins_with(prefix):
			label_text = label_text.substr(prefix.length()).strip_edges()
			break
	_confirm_action_label.text = label_text


func _apply_page_data(index: int) -> void:
	var total: int = _visible_pages.size()
	if total == 0:
		return
	_current_page_index = clampi(index, 0, total - 1)
	var page: TutorialPageData = _visible_pages[_current_page_index]
	if page == null:
		return
	_step_title_label.text = page.step_title
	_step_subtitle_label.text = page.step_subtitle
	_section_tag_label.text = page.section_tag
	_media_badge_label.text = page.media_badge
	_preview_texture.texture = page.preview_texture
	_stop_preview()
	_preview_video.stream = page.get_preview_video()
	_preview_duration = page.preview_duration
	_instructions_heading.text = TutorialKeycaps.format_bbcode(page.instructions_heading, 17)
	_instructions_body.text = TutorialKeycaps.format_bbcode(page.instructions_bbcode, 17)
	_sticky_note.visible = not page.tip_text.strip_edges().is_empty()
	_tip_label.text = TutorialKeycaps.format_bbcode(page.tip_text, 13)
	_page_counter_label.text = "Page %d/%d" % [_current_page_index + 1, total]
	var multi_page: bool = total > 1
	_pagination_row.visible = multi_page
	_prev_page_button.disabled = not multi_page
	_next_page_button.disabled = not multi_page


func _set_front_flip_angle(angle: float) -> void:
	if _front_mat != null:
		_front_mat.set_shader_parameter(&"flip_angle", angle)


func _set_bottom_flip_angle(angle: float) -> void:
	if _bottom_mat != null:
		_bottom_mat.set_shader_parameter(&"flip_angle", angle)


func _stop_preview() -> void:
	_preview_video.stop()
	_preview_video.hide()
	for tw: Tween in [_preview_tween, _rec_tween]:
		if tw != null and tw.is_running():
			tw.kill()
	_rec_dot.modulate.a = 1.0
	_video_progress.value = 0.0


func _start_preview() -> void:
	_stop_preview()
	_rec_tween = create_tween().set_loops().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_rec_tween.tween_property(_rec_dot, "modulate:a", 0.28, 0.65).set_trans(Tween.TRANS_SINE)
	_rec_tween.tween_property(_rec_dot, "modulate:a", 1.0, 0.65).set_trans(Tween.TRANS_SINE)
	if _preview_video.stream != null:
		_preview_video.show()
		_preview_video.play()
		return
	if _preview_texture.texture == null:
		return
	_preview_tween = create_tween().set_loops().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_preview_tween.tween_property(_video_progress, "value", 100.0, preview_loop_duration).set_trans(Tween.TRANS_LINEAR)
	_preview_tween.tween_callback(func() -> void: _video_progress.value = 0.0)


func _animate_sticky_note() -> void:
	if not _sticky_note.visible:
		return
	if _sticky_tween != null and _sticky_tween.is_running():
		_sticky_tween.kill()
	_sticky_note.rotation_degrees = -5.6
	_sticky_note.scale = Vector2(0.93, 0.93)
	_sticky_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	_sticky_tween.tween_property(_sticky_note, "rotation_degrees", -2.75, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sticky_tween.tween_property(_sticky_note, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _kill_tweens() -> void:
	for tw: Tween in [_main_tween, _page_tween, _sticky_tween]:
		if tw != null and tw.is_running():
			tw.kill()
