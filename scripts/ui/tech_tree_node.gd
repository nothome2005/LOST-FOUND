class_name TechTreeNode
extends PanelContainer

## Renders a single equipment node card inside the paper dossier tech tree.

signal node_selected(product_id: StringName)
signal purchase_requested(product_id: StringName)

@export var product_id: StringName
@export var icon_texture: Texture2D
@export var padlock_texture: Texture2D
@export var note_warning: String = ""

@export_group("Card Styles")
@export var style_ready: StyleBox
@export var style_owned: StyleBox
@export var style_locked: StyleBox
@export var style_dismantled: StyleBox
@export var style_vacuum_ready: StyleBox
@export var style_vacuum_locked: StyleBox

@onready var _title_label: Label = %TitleLabel
@onready var _price_label: Label = %PriceLabel
@onready var _warning_label: Label = %WarningLabel
@onready var _stamp_label: Label = %StampLabel
@onready var _category_label: Label = %CategoryLabel
@onready var _icon_rect: TextureRect = %IconRect
@onready var _hit_button: Button = %HitButton
@onready var _economy: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy

var _product: EquipmentProduct
var _is_selected: bool = false
var _last_click_msec: int = 0
var _prev_state_key: StringName = &""
var _active_base_style: StyleBox
var _selected_styles: Dictionary[StyleBox, StyleBoxFlat] = {}
var _hover_tween: Tween
var _stamp_tween: Tween


func _ready() -> void:
	_product = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(product_id)
	assert(_product != null, "TechTreeNode has invalid product_id: %s" % product_id)
	_title_label.text = _product.display_name
	_price_label.text = "%d CR" % _product.price
	_category_label.text = _product.category
	_warning_label.visible = not note_warning.is_empty()
	_warning_label.text = "⚠ " + note_warning
	pivot_offset = size * 0.5
	resized.connect(_update_pivot)
	_hit_button.pressed.connect(_on_hit_pressed)
	_hit_button.mouse_entered.connect(_on_hover_entered)
	_hit_button.mouse_exited.connect(_on_hover_exited)
	_hit_button.button_down.connect(_on_button_down)
	_hit_button.button_up.connect(_on_button_up)
	refresh_state()


func _update_pivot() -> void:
	pivot_offset = size * 0.5


## Returns the catalog product resource represented by this card.
func get_product() -> EquipmentProduct:
	return _product


## Computes the current progression state key: ready, owned, locked, or dismantled.
func get_state_key() -> StringName:
	if _economy == null:
		return &"locked"
	if String(product_id).begins_with("turtle") and _economy.owns_equipment(&"vacuum"):
		return &"dismantled"
	if _economy.owns_equipment(product_id):
		return &"owned"
	if not _economy.equipment_available or not _economy.are_all_requirements_met(product_id):
		return &"locked"
	return &"ready"


## Marks whether this node is currently focused in the right-hand dossier slip.
func set_selected(value: bool) -> void:
	if _is_selected == value:
		return
	_is_selected = value
	_apply_current_style()
	if _is_selected and is_inside_tree():
		_update_pivot()
		if _hover_tween != null and _hover_tween.is_valid():
			_hover_tween.kill()
		var rest: Vector2 = Vector2(1.028, 1.028) if _hit_button.is_hovered() else Vector2.ONE
		_hover_tween = create_tween()
		_hover_tween.tween_property(self, "scale", Vector2(1.032, 1.032), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_hover_tween.tween_property(self, "scale", rest, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Updates card background, ink stamp label, and icon based on economy state.
func refresh_state() -> void:
	if _product == null:
		return
	var state_key: StringName = get_state_key()
	var state_changed: bool = _prev_state_key != &"" and _prev_state_key != state_key
	_prev_state_key = state_key
	var is_vacuum: bool = product_id == &"vacuum"

	match state_key:
		&"owned":
			_apply_card_style(style_vacuum_ready if is_vacuum else style_owned)
			_stamp_label.text = "[ INSTALLED ]" if _economy.equipment_available else "[ STANDBY ]"
			_stamp_label.modulate = Color(0.61, 0.32, 0.05, 1.0)
			_icon_rect.texture = icon_texture
			_icon_rect.modulate = Color.WHITE
		&"dismantled":
			_apply_card_style(style_dismantled)
			_stamp_label.text = "[ DISMANTLED ]"
			_stamp_label.modulate = Color(0.65, 0.18, 0.15, 1.0)
			_icon_rect.texture = icon_texture
			_icon_rect.modulate = Color(0.85, 0.75, 0.72, 0.9)
		&"ready":
			_apply_card_style(style_vacuum_ready if is_vacuum else style_ready)
			_stamp_label.text = "[ AVAILABLE ]"
			_stamp_label.modulate = Color(0.11, 0.41, 0.22, 1.0)
			_icon_rect.texture = icon_texture
			_icon_rect.modulate = Color.WHITE
		_:
			_apply_card_style(style_vacuum_locked if is_vacuum else style_locked)
			_stamp_label.text = "LOCKED"
			_stamp_label.modulate = Color(0.28, 0.24, 0.21, 1.0)
			_icon_rect.texture = padlock_texture if padlock_texture != null else icon_texture
			_icon_rect.modulate = Color.WHITE

	if state_changed:
		_pop_stamp()


func _pop_stamp() -> void:
	if _stamp_tween != null and _stamp_tween.is_valid():
		_stamp_tween.kill()
	_stamp_label.pivot_offset = _stamp_label.size * 0.5
	_stamp_label.scale = Vector2(1.24, 1.24)
	_stamp_tween = create_tween()
	_stamp_tween.tween_property(_stamp_label, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_hover_entered() -> void:
	_tween_scale(Vector2(1.028, 1.028), 0.11)


func _on_hover_exited() -> void:
	_tween_scale(Vector2.ONE, 0.14)


func _on_button_down() -> void:
	_tween_scale(Vector2(0.975, 0.975), 0.06)


func _on_button_up() -> void:
	_tween_scale(Vector2(1.028, 1.028) if _hit_button.is_hovered() else Vector2.ONE, 0.12)


func _tween_scale(target: Vector2, duration: float) -> void:
	_update_pivot()
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()
	_hover_tween = create_tween()
	_hover_tween.tween_property(self, "scale", target, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _apply_card_style(style: StyleBox) -> void:
	_active_base_style = style
	_apply_current_style()


func _apply_current_style() -> void:
	if _active_base_style == null:
		return
	if not _is_selected:
		add_theme_stylebox_override(&"panel", _active_base_style)
		return
	var sel_style: StyleBoxFlat = _selected_styles.get(_active_base_style) as StyleBoxFlat
	if sel_style == null and _active_base_style is StyleBoxFlat:
		sel_style = (_active_base_style as StyleBoxFlat).duplicate() as StyleBoxFlat
		sel_style.bg_color = sel_style.bg_color.lightened(0.05)
		sel_style.set_border_width_all(2)
		sel_style.border_color = Color(0.11, 0.41, 0.22, 0.95)
		sel_style.shadow_color = Color(0.11, 0.41, 0.22, 0.28)
		sel_style.shadow_size = 7
		sel_style.shadow_offset = Vector2(0, 3)
		_selected_styles[_active_base_style] = sel_style
	add_theme_stylebox_override(&"panel", sel_style if sel_style != null else _active_base_style)


func _on_hit_pressed() -> void:
	var now: int = Time.get_ticks_msec()
	node_selected.emit(product_id)
	if now - _last_click_msec <= 340:
		_last_click_msec = 0
		purchase_requested.emit(product_id)
	else:
		_last_click_msec = now
