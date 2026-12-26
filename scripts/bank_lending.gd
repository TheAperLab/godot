extends RefCounted

const DAYS_PER_YEAR := 365.0
const BASIS_POINTS := 10_000.0

var operating_funds := 0
var working: Array[Dictionary] = []
var projects := {}


func snapshot() -> Dictionary:
	return {"operating_funds": operating_funds, "working": working.duplicate(true), "projects": projects.duplicate(true)}


func restore(state: Dictionary, day: int, period: int, centers: Dictionary) -> bool:
	if not state.get("operating_funds") is int or state.operating_funds < 0:
		return false
	if not state.get("working") is Array or not state.get("projects") is Dictionary:
		return false
	var previous_due := period
	for loan in state.working:
		if not valid_fields(loan, ["balance", "annual_bps", "due_month"]):
			return false
		if loan.balance <= 0 or loan.due_month < previous_due:
			return false
		previous_due = loan.due_month
	for id in state.projects:
		var loan: Variant = state.projects[id]
		if not valid_fields(loan, ["total", "drawn", "balance", "annual_bps", "second_draw_on", "first_due_month", "installment"]):
			return false
		if int(centers.get(id, 0)) < loan.second_draw_on or loan.second_draw_on <= 0 or loan.drawn <= 0 or loan.drawn > loan.total or loan.balance > loan.drawn or loan.installment <= 0:
			return false
		var completion_draw: Variant = loan.get("completion_draw", 0)
		if not completion_draw is int or completion_draw < 0 or completion_draw >= loan.total:
			return false
		if day >= int(loan.second_draw_on) and loan.drawn < int(loan.total) - completion_draw:
			return false
		if completion_draw > 0 and ((loan.first_due_month > 0) != (loan.drawn == loan.total)):
			return false
		if completion_draw == 0 and loan.first_due_month == 0:
			return false
	working.assign(state.working.duplicate(true))
	projects = state.projects.duplicate(true)
	operating_funds = state.operating_funds
	return operating_funds <= working_balance()


func valid_fields(record: Variant, keys: Array) -> bool:
	if not record is Dictionary:
		return false
	for key in keys:
		if not record.get(key) is int or record[key] < 0:
			return false
	return true


func working_balance() -> int:
	var balance := 0
	for loan in working:
		balance += int(loan.balance)
	return balance


func construction_balance() -> int:
	var balance := 0
	for loan in projects.values():
		balance += int(loan.balance)
	return balance


func working_due(period: int) -> int:
	var due := 0
	for loan in working:
		if int(loan.due_month) <= period:
			due += int(loan.balance)
	return due


func construction_due(period: int) -> int:
	var due := 0
	for loan in projects.values():
		if int(loan.first_due_month) > 0 and period >= int(loan.first_due_month):
			due += mini(int(loan.balance), int(loan.installment))
	return due


func daily_interest(loans: Array) -> int:
	var interest := 0.0
	for loan in loans:
		interest += float(loan.balance) * int(loan.annual_bps) / (DAYS_PER_YEAR * BASIS_POINTS)
	return ceili(interest)


func draw_working(amount: int, annual_bps: int, due_month: int) -> void:
	var loan: Dictionary = working.back() if not working.is_empty() else {}
	if loan.get("due_month") == due_month and loan.get("annual_bps") == annual_bps:
		loan.balance += amount
	else:
		working.append({"balance": amount, "annual_bps": annual_bps, "due_month": due_month})
	operating_funds += amount


func repay_working(amount: int) -> int:
	var from_account := mini(operating_funds, amount)
	operating_funds -= from_account
	var remaining := amount
	while remaining > 0:
		var loan: Dictionary = working.front()
		var applied := mini(remaining, int(loan.balance))
		loan.balance -= applied
		remaining -= applied
		if loan.balance == 0:
			working.pop_front()
	return amount - from_account


func fund_construction(id: String, total: int, first_draw: int, second_draw_on: int, first_due_month: int, annual_bps: int, installments: int, completion_draw := 0) -> void:
	projects[id] = {
		"total": total, "drawn": first_draw, "balance": first_draw, "second_draw_on": second_draw_on,
		"first_due_month": first_due_month, "annual_bps": annual_bps, "installment": ceili(float(total) / installments),
	}
	if completion_draw > 0:
		projects[id]["completion_draw"] = completion_draw


func draw_on_progress(day: int) -> void:
	for loan in projects.values():
		if day == int(loan.second_draw_on):
			var scheduled_total := int(loan.total) - int(loan.get("completion_draw", 0))
			var tranche := maxi(0, scheduled_total - int(loan.drawn))
			loan.balance += tranche
			loan.drawn += tranche


func release_construction_balance(id: String, first_due_month: int) -> void:
	var loan: Dictionary = projects.get(id, {})
	if not loan.is_empty() and int(loan.first_due_month) == 0:
		loan.balance += int(loan.total) - int(loan.drawn)
		loan.drawn = loan.total
		loan.first_due_month = first_due_month


func repay_due_construction(period: int, available: int) -> int:
	var remaining := available
	for loan in projects.values():
		if int(loan.first_due_month) > 0 and period >= int(loan.first_due_month):
			var payment := mini(remaining, mini(int(loan.balance), int(loan.installment)))
			loan.balance -= payment
			remaining -= payment
	return available - remaining
