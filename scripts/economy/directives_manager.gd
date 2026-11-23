extends Node

## Global coordinator for command directives, notices, and player balance.

signal directive_received(directive: ContrabandDirectiveData)
signal item_confiscated(item_id: StringName, reward: int, item_name: String, progress: String)
signal directive_completed(directive: ContrabandDirectiveData, total_bonus: int)
signal balance_changed(new_balance: int)
signal notification_posted(title: String, message: String, is_success: bool)

const ContrabandEntry = preload("res://scripts/resources/contraband_entry.gd")
const ContrabandDirectiveData = preload("res://scripts/resources/contraband_directive_data.gd")
const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")

var balance: int = 50
var active_directives: Array[ContrabandDirectiveData] = []
var completed_directives: Array[ContrabandDirectiveData] = []
var confiscation_log: Array[Dictionary] = []

func _init() -> void:
	if active_directives.is_empty():
		_init_default_directives()

func _ready() -> void:
	pass

## Creates starting dispatch from command with list of prohibited items.
func _init_default_directives() -> void:
	var d: ContrabandDirectiveData = ContrabandDirectiveData.new()
	d.id = &"dir_starter_security"
	d.code_name = "CIRCULAR #04-SEC"
	d.sender = "Aviation Security Service"
	d.subject = "Notice: Undeclared Contraband"
	d.date_str = "Shift 1 — Terminal North"
	d.memo_text = "Attention Sorting Shift Officer!\n\nIntelligence reports undeclared contraband items present within the incoming luggage intake.\n\nConduct luggage inspection on the workbench, confiscate the identified items, and deposit them into the sorting intake bin for secured storage.\nA service bonus is awarded for each recovered item."
	d.completion_bonus = 150

	# Item 1: Watch (electronics)
	var e1: ContrabandEntry = ContrabandEntry.new()
	e1.item_id = &"wristwatch"
	e1.display_name = "Wristwatch"
	e1.target_count = 1
	e1.reward_per_unit = 60
	d.entries.append(e1)

	# Item 2: Duck (concealed container)
	var e2: ContrabandEntry = ContrabandEntry.new()
	e2.item_id = &"toy_duck"
	e2.display_name = "Rubber Duck"
	e2.target_count = 1
	e2.reward_per_unit = 45
	d.entries.append(e2)

	# Item 3: Moon lamp (uninspected fixture)
	var e3: ContrabandEntry = ContrabandEntry.new()
	e3.item_id = &"moon_lamp"
	e3.display_name = "Moon Lamp"
	e3.target_count = 1
	e3.reward_per_unit = 80
	d.entries.append(e3)

	active_directives.append(d)


## Checks if an item is prohibited by any active directive.
func is_item_prohibited(item_id: StringName) -> bool:
	for dir: ContrabandDirectiveData in active_directives:
		if dir.is_completed:
			continue
		for entry: ContrabandEntry in dir.entries:
			if entry.item_id == item_id and not entry.is_fulfilled:
				return true
	return false


## Executes confiscation of a found prohibited item.
func confiscate_item(item_id: StringName, item_display_name: String) -> Dictionary:
	var result: Dictionary = {
		"success": false,
		"reward": 0,
		"directive_completed": false,
		"entry": null,
		"directive": null,
	}

	for dir: ContrabandDirectiveData in active_directives:
		if dir.is_completed:
			continue
		for entry: ContrabandEntry in dir.entries:
			if entry.item_id == item_id and not entry.is_fulfilled:
				entry.add_confiscated()
				var reward: int = entry.reward_per_unit
				balance += reward

				result["success"] = true
				result["reward"] = reward
				result["entry"] = entry
				result["directive"] = dir

				confiscation_log.append({
					"item_id": item_id,
					"name": item_display_name,
					"reward": reward,
					"time": Time.get_time_string_from_system()
				})

				item_confiscated.emit(item_id, reward, item_display_name, entry.get_progress_string())
				balance_changed.emit(balance)

				# Check directive completion
				if dir.check_completion():
					balance += dir.completion_bonus
					result["directive_completed"] = true
					result["bonus"] = dir.completion_bonus
					active_directives.erase(dir)
					completed_directives.append(dir)
					directive_completed.emit(dir, dir.completion_bonus)
					balance_changed.emit(balance)
					notification_posted.emit(
						"DIRECTIVE COMPLETED!",
						"Circular fulfilled: %s (+%d CR)" % [dir.code_name, dir.completion_bonus],
						true
					)
				else:
					notification_posted.emit(
						"ITEM CONFISCATED",
						"%s (+%d CR) [%s]" % [item_display_name, reward, entry.get_progress_string()],
						true
					)

				return result

	return result


## Returns active notices for display on the claims board.
func get_board_entries(max_count: int = 3) -> Array[ContrabandEntry]:
	var list: Array[ContrabandEntry] = []
	for dir: ContrabandDirectiveData in active_directives:
		for entry: ContrabandEntry in dir.entries:
			list.append(entry)
			if list.size() >= max_count:
				return list
	return list


## Accepts standard non-prohibited item (scrap/sorting intake).
func process_scrap_item(item_id: StringName, item_display_name: String, base_value: int) -> int:
	var payout: int = maxi(5, int(base_value * 0.5))
	balance += payout
	balance_changed.emit(balance)
	confiscation_log.append({
		"item_id": item_id,
		"name": item_display_name + " (Processed)",
		"reward": payout,
		"time": Time.get_time_string_from_system()
	})
	notification_posted.emit("RECYCLED DEPOSIT", "%s (+%d CR)" % [item_display_name, payout], false)
	return payout
