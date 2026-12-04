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
@onready var _title_label: Label = %TitleLabel
@onready var _badge_label: Label = %BadgeLabel
@onready var _sub_label: Label = %SubLabel
@onready var _status_label: Label = %StatusLabel
@onready var _click_btn: Button = %ClickButton

var entry_id: StringName = &""
var _is_unlocked: bool = false
var _is_selected: bool = false


func _ready() -> void:
	_click_btn.pressed.connect(func() -> void: entry_selected.emit(entry_id))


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
	_title_label.text = title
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
	_is_selected = selected
	_apply_style()


func _apply_style() -> void:
	var target: StyleBox = style_selected if _is_selected else (style_unlocked if _is_unlocked else style_locked)
	if target != null:
		add_theme_stylebox_override(&"panel", target)
