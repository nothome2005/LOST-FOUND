extends Node

## Applies an initial money (credits) balance for debug runs.

## Starting credits balance.
@export_range(0, 999999, 10, "suffix:CR") var starting_money: int = 1000

## Backwards-compatibility aliases
var starting_balance: int:
	get:
		return starting_money
	set(value):
		starting_money = value

var starting_credits: int:
	get:
		return starting_money
	set(value):
		starting_money = value


func prepare(main: Node) -> void:
	_set_balance(main)


func apply(main: Node) -> void:
	_set_balance(main)


func _set_balance(main: Node = null) -> void:
	var economy: DirectiveEconomy = _get_directives(main)
	if economy != null:
		economy.balance = starting_money
		economy.balance_changed.emit(economy.balance)


func _get_directives(main: Node = null) -> DirectiveEconomy:
	if is_inside_tree():
		return get_node_or_null("/root/Directives") as DirectiveEconomy
	if main != null and main.is_inside_tree():
		return main.get_node_or_null("/root/Directives") as DirectiveEconomy
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		return tree.root.get_node_or_null("Directives") as DirectiveEconomy
	return null


func describe() -> String:
	return "Money: %d CR" % starting_money
