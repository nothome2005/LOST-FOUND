extends RefCounted

## Captures game resources and engine-calculated rules for the offline dashboard.
static func capture(probe: DirectiveEconomy, archive_credit: int, sorting_penalty: int) -> Dictionary:
	var equipment: Array[Dictionary] = []
	for product: EquipmentProduct in DirectiveEconomy.EQUIPMENT_CATALOG.products:
		probe.owned_equipment.clear()
		var requires: Array[String] = []
		var missing: EquipmentProduct = probe.get_missing_prerequisite(product.id)
		while missing != null:
			requires.append(String(missing.id))
			probe.owned_equipment[missing.id] = true
			missing = probe.get_missing_prerequisite(product.id)
		equipment.append({
			"id": String(product.id), "name": product.display_name,
			"category": product.category, "price": product.price, "requires": requires,
		})
	probe.owned_equipment.clear()

	var starter: ContrabandDirectiveData = probe.active_directives[0]
	var starter_total: int = starter.completion_bonus
	var starter_items: Array[Dictionary] = []
	for entry: ContrabandEntry in starter.entries:
		starter_items.append({
			"name": entry.display_name, "count": entry.target_count, "credit": entry.reward_per_unit,
		})
		starter_total += entry.target_count * entry.reward_per_unit

	var starting_balance: int = probe.balance
	var items: Array[Dictionary] = []
	for id: StringName in FindItemRegistry.get_all_item_ids():
		var item: FindItemData = FindItemRegistry.get_item_data(id)
		var credit: int = probe.process_scrap_item(id, item.display_name, item.base_value)
		items.append({"id": String(id), "name": item.display_name, "credit": credit})
	probe.balance = starting_balance
	probe.confiscation_log.clear()
	return {
		"startingBalance": starting_balance, "archiveCredit": archive_credit,
		"sortingPenalty": sorting_penalty, "equipment": equipment, "items": items,
		"starterCircular": {"bonus": starter.completion_bonus, "items": starter_items, "total": starter_total},
	}
