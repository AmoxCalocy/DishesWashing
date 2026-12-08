extends RefCounted
## Shared across order attempts in this run. File persistence is a later step.

const FIRST_WASH: OrderConfig = preload("res://Resources/Orders/first-wash.tres")
const AFTER_BREAKFAST: OrderConfig = preload("res://Resources/Orders/after-breakfast.tres")

var points: int = 0
var completed_orders: Dictionary[StringName, int] = {}
var first_rewards_claimed: Dictionary[StringName, bool] = {}
var tutorial_skipped: bool = false
var tutorial_completed: bool = false
var _results: Dictionary[int, Dictionary] = {}

func is_order_unlocked(order: OrderConfig) -> bool:
	if order == null:
		return false
	if order.order_id == FIRST_WASH.order_id:
		return true
	return order.order_id == AFTER_BREAKFAST.order_id and (tutorial_completed or tutorial_skipped)

func skip_tutorial() -> void:
	# Access is independent of completion, receipts and first-reward eligibility.
	tutorial_skipped = true

func has_result(attempt_id: int) -> bool:
	return _results.has(attempt_id)

func get_result(attempt_id: int) -> Dictionary:
	return _results[attempt_id].duplicate(true) if _results.has(attempt_id) else {}

## The session validates current gameplay before this synchronous commit.
func apply_result(attempt_id: int, snapshot: Dictionary) -> Dictionary:
	if has_result(attempt_id):
		return get_result(attempt_id)
	var result: Dictionary = snapshot.duplicate(true)
	var order_id: StringName = result.order_id
	var rinsing: Dictionary = result.rinsing
	var first: bool = not first_rewards_claimed.has(order_id)
	result["first_completion"] = first
	result["base_points"] = rinsing.base
	result["first_bonus"] = rinsing.first_bonus if first else 0
	result["foam_deduction"] = rinsing.first_deduction if first else rinsing.regular_deduction
	result["awarded_points"] = rinsing.first_points if first else rinsing.regular_points
	result["score"] = rinsing.score
	result.erase("rinsing")
	# No signals or awaits between the receipt, balance and completion records.
	points += result.awarded_points
	completed_orders[order_id] = completed_orders.get(order_id, 0) + 1
	first_rewards_claimed[order_id] = true
	if order_id == FIRST_WASH.order_id:
		tutorial_completed = true
	result["total_points"] = points
	_results[attempt_id] = result
	return get_result(attempt_id)
