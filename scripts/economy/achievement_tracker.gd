class_name AchievementTracker
extends RefCounted

## Computes live achievement progress and newly unlocked entries from economy state.

const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")


static func get_entries(economy: DirectiveEconomy, catalog: AchievementCatalog) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def: Dictionary in catalog.entries:
		var aid: StringName = def["id"]
		var target: int = int(def["target"])
		var prog: int = mini(target, get_progress(economy, aid))
		var unlocked: bool = economy.unlocked_achievements.get(aid, false) or prog >= target
		out.append({
			"id": aid,
			"title": def["title"],
			"desc": def["desc"],
			"cond": def["cond"],
			"progress": prog,
			"target": target,
			"unlocked": unlocked,
		})
	return out


static func evaluate_new_unlocks(economy: DirectiveEconomy, catalog: AchievementCatalog) -> Array[Dictionary]:
	var unlocked_now: Array[Dictionary] = []
	for def: Dictionary in catalog.entries:
		var aid: StringName = def["id"]
		if economy.unlocked_achievements.has(aid):
			continue
		var target: int = int(def["target"])
		if get_progress(economy, aid) >= target:
			economy.unlocked_achievements[aid] = true
			unlocked_now.append({"id": aid, "title": String(def["title"])})
	return unlocked_now


static func get_progress(economy: DirectiveEconomy, aid: StringName) -> int:
	match aid:
		&"first_bag", &"luggage_10", &"luggage_25":
			return economy.archived_luggage
		&"first_confiscate", &"confiscate_10":
			var hits: int = 0
			for entry: Dictionary in economy.confiscation_log:
				if int(entry.get("reward", 0)) >= 0:
					hits += 1
			return hits
		&"first_directive":
			return economy.completed_directives.size()
		&"credits_500":
			return economy.peak_balance
		&"first_equip", &"equip_5":
			return economy.owned_equipment.size()
		&"bestiary_10":
			return economy.discovered_items.size()
		&"bestiary_all":
			var std_count: int = 0
			for item_id: StringName in FindItemRegistry.ALL_ITEM_IDS:
				if economy.discovered_items.has(item_id):
					std_count += 1
			return std_count
		&"secret_item":
			for item_id: StringName in FindItemRegistry.SECRET_ITEM_IDS:
				if economy.discovered_items.has(item_id):
					return 1
			return 0
		&"ending_cleared":
			return 1 if economy.unlocked_endings.get(&"manifest_cleared", false) else 0
		&"ending_stowaway":
			return 1 if economy.unlocked_endings.get(&"stowaway_flight", false) else 0
		_:
			return 0
