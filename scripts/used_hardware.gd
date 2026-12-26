extends RefCounted

const HardwareMarket = preload("res://scripts/hardware_market.gd")

var conditions: Dictionary[int, int] = {}
var claimed := {}
var claim_week := 0


func snapshot(day: int) -> Dictionary:
	return {"conditions": conditions.duplicate(), "claimed": claimed.duplicate(true) if claim_week == HardwareMarket.used_week(day) else {}}


func restore(state: Dictionary, day: int, owned: Array[bool]) -> bool:
	var saved_conditions: Variant = state.get("conditions", {})
	var saved_claims: Variant = state.get("claimed", {})
	if not saved_conditions is Dictionary or not saved_claims is Dictionary:
		return false
	for slot in saved_conditions:
		var value: Variant = saved_conditions[slot]
		if not slot is int or slot < 0 or slot >= owned.size() or not owned[slot]:
			return false
		if not value is int or value <= 0 or value > HardwareMarket.FULL_CONDITION:
			return false
	for key in saved_claims:
		var grade_counts: Variant = saved_claims[key]
		if not HardwareMarket.cards_by_key.has(key) or not grade_counts is Dictionary:
			return false
		for grade in grade_counts:
			if not HardwareMarket.used_pricing.grades.has(grade) or not grade_counts[grade] is int or grade_counts[grade] <= 0:
				return false
	conditions.assign(saved_conditions)
	claimed = saved_claims.duplicate(true)
	claim_week = HardwareMarket.used_week(day)
	return true


func condition(slot: int) -> int:
	return int(conditions.get(slot, HardwareMarket.FULL_CONDITION))


func wear(slot: int, load_ratio: float) -> void:
	var loss := roundi(float(HardwareMarket.used_pricing.wear_per_full_day) * load_ratio)
	if loss > 0:
		conditions[slot] = maxi(int(HardwareMarket.used_pricing.minimum_condition), condition(slot) - loss)


func purchases_this_week(key: String, grade: String, day: int) -> int:
	return int(claimed.get(key, {}).get(grade, 0)) if claim_week == HardwareMarket.used_week(day) else 0


func purchase(slot: int, key: String, grade: String, day: int) -> void:
	var week := HardwareMarket.used_week(day)
	if claim_week != week:
		claimed.clear()
		claim_week = week
	var grade_counts: Dictionary = claimed.get_or_add(key, {})
	grade_counts[grade] = int(grade_counts.get(grade, 0)) + 1
	conditions[slot] = int(HardwareMarket.used_pricing.grades[grade].condition)
