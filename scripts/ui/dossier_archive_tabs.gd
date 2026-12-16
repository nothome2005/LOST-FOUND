class_name DossierArchiveTabs
extends ScrollContainer

## Builds and refreshes the Bestiary and Achievements card grids inside the dossier overlay.

signal bestiary_selected(item_id: StringName, changed: bool)
signal achievement_selected(achievement_id: StringName, changed: bool)

const ENTRY_CARD_SCENE: PackedScene = preload("res://scenes/ui/dossier_entry_card.tscn")
const BESTIARY_ICON_PATTERN: String = "res://assets/textures/ui/bestiary/%s.png"
const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")
const FindItemData = preload("res://scripts/resources/find_item_data.gd")

@onready var _std_header: Label = %BestiaryStandardHeader
@onready var _std_grid: GridContainer = %BestiaryStandardGrid
@onready var _sec_header: Label = %BestiarySecretHeader
@onready var _sec_grid: GridContainer = %BestiarySecretGrid
@onready var _achievements_summary: Label = %AchievementsSummary
@onready var _achievements_grid: GridContainer = %AchievementsGrid

var selected_bestiary_id: StringName = &"alarm_clock"
var selected_achievement_id: StringName = &"first_bag"

var _bestiary_cards: Dictionary[StringName, DossierEntryCard] = {}
var _bestiary_icons: Dictionary[StringName, Texture2D] = {}
var _achievement_cards: Dictionary[StringName, DossierEntryCard] = {}


func _ready() -> void:
	for pair: Array in [[FindItemRegistry.ALL_ITEM_IDS, _std_grid], [FindItemRegistry.SECRET_ITEM_IDS, _sec_grid]]:
		for item_id: StringName in pair[0]:
			var card: DossierEntryCard = ENTRY_CARD_SCENE.instantiate() as DossierEntryCard
			(pair[1] as GridContainer).add_child(card)
			card.entry_selected.connect(_on_bestiary_clicked)
			_bestiary_cards[item_id] = card
	for def: Dictionary in DirectiveEconomy.ACHIEVEMENT_CATALOG.entries:
		var aid: StringName = def["id"]
		var card: DossierEntryCard = ENTRY_CARD_SCENE.instantiate() as DossierEntryCard
		_achievements_grid.add_child(card)
		card.entry_selected.connect(_on_achievement_clicked)
		_achievement_cards[aid] = card


func refresh(economy: DirectiveEconomy) -> void:
	_refresh_bestiary_group(FindItemRegistry.ALL_ITEM_IDS, _std_header, "PERSONAL EFFECTS", economy)
	_refresh_bestiary_group(FindItemRegistry.SECRET_ITEM_IDS, _sec_header, "ANOMALIES", economy)
	_refresh_achievements(economy)


func sync_selection(tab_key: StringName) -> void:
	if tab_key == &"bestiary":
		for item_id: StringName in _bestiary_cards:
			_bestiary_cards[item_id].set_selected(item_id == selected_bestiary_id)
	elif tab_key == &"achievements":
		for aid: StringName in _achievement_cards:
			_achievement_cards[aid].set_selected(aid == selected_achievement_id)


func get_bestiary_icon(item_id: StringName) -> Texture2D:
	if not _bestiary_icons.has(item_id):
		var path: String = BESTIARY_ICON_PATTERN % String(item_id)
		_bestiary_icons[item_id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _bestiary_icons[item_id]


func get_visible_cards(tab_key: StringName) -> Array[Control]:
	var cards: Array[Control] = []
	var grids: Array = [_std_grid, _sec_grid] if tab_key == &"bestiary" else [_achievements_grid]
	for grid: Node in grids:
		for child: Node in grid.get_children():
			if child is Control and (child as Control).visible:
				cards.append(child as Control)
	return cards


func _on_bestiary_clicked(item_id: StringName) -> void:
	var changed: bool = selected_bestiary_id != item_id
	selected_bestiary_id = item_id
	bestiary_selected.emit(item_id, changed)


func _on_achievement_clicked(aid: StringName) -> void:
	var changed: bool = selected_achievement_id != aid
	selected_achievement_id = aid
	achievement_selected.emit(aid, changed)


func _refresh_bestiary_group(ids: Array[StringName], header: Label, title: String, economy: DirectiveEconomy) -> void:
	var found: int = 0
	for item_id: StringName in ids:
		var discovered: bool = economy != null and economy.is_item_discovered(item_id)
		if discovered:
			found += 1
		var data: FindItemData = FindItemRegistry.get_item_data(item_id)
		var card: DossierEntryCard = _bestiary_cards.get(item_id) as DossierEntryCard
		if card != null:
			card.configure(item_id, data.display_name if discovered else "", "%d CR" % data.base_value if discovered else "", data.category if discovered else "", "", discovered, get_bestiary_icon(item_id))
	header.text = "%s (%d / %d)" % [title, found, ids.size()]


func _refresh_achievements(economy: DirectiveEconomy) -> void:
	var entries: Array[Dictionary] = economy.get_achievement_entries() if economy != null else []
	var unlocked_count: int = 0
	for entry: Dictionary in entries:
		var aid: StringName = entry["id"]
		var unlocked: bool = bool(entry["unlocked"])
		if unlocked:
			unlocked_count += 1
		var card: DossierEntryCard = _achievement_cards.get(aid) as DossierEntryCard
		if card != null:
			card.configure(aid, String(entry["title"]), "%d/%d" % [int(entry["progress"]), int(entry["target"])], String(entry["cond"]), "UNLOCKED" if unlocked else "", unlocked)
	_achievements_summary.text = "%d / %d UNLOCKED" % [unlocked_count, entries.size()]
