class_name DossierEntryCard
extends PanelContainer

## Reusable dossier paper card for Bestiary items and Achievements.

signal entry_selected(entry_id: StringName)

@export_group("Styles")
@export var style_unlocked: StyleBox
@export var style_locked: StyleBox
@export var style_selected: StyleBox

@onready var _icon_frame: Control = %IconFrame
@onready var _item_icon: TextureRect = %ItemIcon
## Text and progress are hidden for unidentified silhouettes.
@onready var _entry_details: VBoxContainer = %EntryDetails
@onready var _title_label: Label = %TitleLabel
@onready var _badge_label: Label = %BadgeLabel
@onready var _sub_label: Label = %SubLabel
@onready var _status_label: Label = %StatusLabel
@onready var _click_btn: Button = %ClickButton

var entry_id: StringName = &""
var _is_unlocked: bool = false
var _is_selected: bool = false
var _hover_tween: Tween


func _ready() -> void:
	pivot_offset = size * 0.5
	resized.connect(_update_pivot)
	_click_btn.pressed.connect(func() -> void: entry_selected.emit(entry_id))
	_click_btn.mouse_entered.connect(_on_hover_entered)
	_click_btn.mouse_exited.connect(_on_hover_exited)
	_click_btn.button_down.connect(_on_button_down)
	_click_btn.button_up.connect(_on_button_up)


func _update_pivot() -> void:
	pivot_offset = size * 0.5


## Populates the card with title, right badge, subtitle, status line, unlock state, and optional item icon.
func configure(
	id: StringName,
	title: String,
	badge: String,
	subtitle: String,
	status_text: String,
	unlocked: bool,
	icon_texture: Texture2D = null
) -> void:
	entry_id = id
	_is_unlocked = unlocked
	_entry_details.visible = not title.is_empty() or icon_texture == null
	_title_label.text = title if not title.is_empty() else "?"
	_badge_label.visible = not badge.is_empty()
	_sub_label.visible = not subtitle.is_empty()
	_status_label.visible = not status_text.is_empty()
	_badge_label.text = badge
	_sub_label.text = subtitle
	_status_label.text = status_text
	_status_label.add_theme_color_override(
		&"font_color",
		Color(0.11, 0.41, 0.22, 1.0) if unlocked else Color(0.28, 0.23, 0.18, 1.0)
	)
	_icon_frame.visible = (icon_texture != null)
	_item_icon.texture = icon_texture
	var mat: ShaderMaterial = _item_icon.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"is_discovered", unlocked)
	_apply_style()


## Updates selection highlight border.
func set_selected(selected: bool) -> void:
	var changed: bool = _is_selected != selected
	_is_selected = selected
	_apply_style()
	if changed and _is_selected and is_inside_tree():
		_update_pivot()
		if _hover_tween != null and _hover_tween.is_valid():
			_hover_tween.kill()
		var rest: Vector2 = Vector2(1.024, 1.024) if _click_btn.is_hovered() else Vector2.ONE
		_hover_tween = create_tween()
		_hover_tween.tween_property(self, "scale", Vector2(1.035, 1.035), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_hover_tween.tween_property(self, "scale", rest, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_hover_entered() -> void:
	_tween_scale(Vector2(1.024, 1.024), 0.10)


func _on_hover_exited() -> void:
	_tween_scale(Vector2.ONE, 0.13)


func _on_button_down() -> void:
	_tween_scale(Vector2(0.975, 0.975), 0.06)


func _on_button_up() -> void:
	_tween_scale(Vector2(1.024, 1.024) if _click_btn.is_hovered() else Vector2.ONE, 0.11)


func _tween_scale(target: Vector2, duration: float) -> void:
	_update_pivot()
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()
	_hover_tween = create_tween()
	_hover_tween.tween_property(self, "scale", target, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _apply_style() -> void:
	var target: StyleBox = style_selected if _is_selected else (style_unlocked if _is_unlocked else style_locked)
	if target != null:
		add_theme_stylebox_override(&"panel", target)
