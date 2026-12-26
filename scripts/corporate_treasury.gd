extends RefCounted

const CompanyRules = preload("res://scripts/company_rules.gd")
const DEFAULTS := {
	"founder_shares": 0, "public_shares": 0, "retained": 0, "reserve": 0, "founder_cash": 0,
	"deposit": {}, "deposits_closed": [], "dividends": [],
}

var funds := DEFAULTS.duplicate(true)


func _init() -> void:
	funds.founder_shares = int(CompanyRules.treasury.founder_shares)


func snapshot() -> Dictionary:
	return funds.duplicate(true)


func restore(saved: Dictionary, day: int, listed: bool) -> bool:
	for key in DEFAULTS:
		if typeof(saved.get(key)) != typeof(DEFAULTS[key]):
			return false
	funds = saved.duplicate(true)
	if funds.founder_shares <= 0 or funds.public_shares < 0 or (funds.public_shares > 0) != listed or funds.reserve < 0:
		return false
	if not funds.deposit.is_empty() and not valid_deposit(funds.deposit, day, false):
		return false
	for receipt in funds.deposits_closed:
		if not valid_deposit(receipt, day, true):
			return false
	var personal_total := 0
	var last_paid_on := 0
	for dividend in funds.dividends:
		if not dividend is Dictionary or not listed:
			return false
		for field in ["declared_on", "ex_on", "pay_on", "amount", "personal", "per_share_cents"]:
			if not dividend.get(field) is int or dividend[field] < 0:
				return false
		if dividend.declared_on <= last_paid_on or dividend.declared_on > day or dividend.ex_on <= dividend.declared_on or dividend.pay_on <= dividend.ex_on:
			return false
		if dividend.amount <= 0 or dividend.personal > dividend.amount:
			return false
		if dividend.pay_on <= day:
			personal_total += dividend.personal
		last_paid_on = dividend.pay_on
	return funds.founder_cash == personal_total


func valid_deposit(entry: Variant, day: int, closed: bool) -> bool:
	if not entry is Dictionary:
		return false
	for field in ["principal", "start_on", "matures_on", "interest"]:
		if not entry.get(field) is int or entry[field] < 0:
			return false
	if entry.principal <= 0 or entry.start_on <= 0 or entry.start_on > day or entry.matures_on <= entry.start_on:
		return false
	if closed:
		return entry.get("closed_on") is int and entry.get("earned") is int and entry.closed_on >= entry.start_on and entry.closed_on <= day and entry.earned == (entry.interest if entry.closed_on >= entry.matures_on else 0)
	return day < entry.matures_on


func share_count() -> int:
	return int(funds.founder_shares) + int(funds.public_shares)


func register_earnings(net: int) -> void:
	var terms := CompanyRules.treasury
	var profit_after_losses := maxi(0, net + mini(0, int(funds.retained)))
	var cap := floori(share_count() * int(terms.nominal_share_value) * float(terms.reserve_cap_percent) / 100.0)
	var contribution := mini(maxi(0, cap - int(funds.reserve)), floori(profit_after_losses * float(terms.reserve_profit_percent) / 100.0))
	funds.reserve += contribution
	funds.retained += net - contribution


func last_dividend() -> Dictionary:
	return funds.dividends.back() if not funds.dividends.is_empty() else {}


func payable_dividend(day: int) -> int:
	var dividend := last_dividend()
	return int(dividend.amount) if day < int(dividend.get("pay_on", 0)) else 0


func describe_dividend(amount: int) -> Dictionary:
	return {
		"amount": amount,
		"personal": floori(amount * float(funds.founder_shares) / share_count()),
		"per_share_cents": roundi(100.0 * amount / share_count()),
	}


func record_dividend(amount: int, day: int, ex_on: int, pay_on: int) -> void:
	var plan := describe_dividend(amount)
	plan.merge({"declared_on": day, "ex_on": ex_on, "pay_on": pay_on})
	funds.retained -= amount
	funds.dividends.append(plan)


func start_deposit(principal: int, day: int) -> void:
	var terms := CompanyRules.treasury
	var duration := int(terms.deposit_days)
	var earned := floori(principal * float(terms.deposit_annual_bps) * duration / (365.0 * 10_000.0))
	funds.deposit = {"principal": principal, "start_on": day, "matures_on": day + duration, "interest": earned}


func close_deposit(day: int) -> int:
	var receipt: Dictionary = funds.deposit
	var earned := int(receipt.interest) if day >= int(receipt.matures_on) else 0
	receipt.merge({"closed_on": day, "earned": earned})
	funds.deposits_closed.append(receipt)
	funds.deposit = {}
	return int(receipt.principal) + earned


func cash_flows(first_day: int, last_day: int) -> Dictionary:
	var flow := {"dividends_paid": 0, "deposit_interest": 0, "deposit_principal_returned": 0, "deposit_principal_placed": 0}
	for dividend in funds.dividends:
		if int(dividend.pay_on) >= first_day and int(dividend.pay_on) <= last_day:
			flow.dividends_paid += int(dividend.amount)
	for receipt in funds.deposits_closed:
		if int(receipt.start_on) >= first_day and int(receipt.start_on) <= last_day:
			flow.deposit_principal_placed += int(receipt.principal)
		if int(receipt.closed_on) >= first_day and int(receipt.closed_on) <= last_day:
			flow.deposit_principal_returned += int(receipt.principal)
			flow.deposit_interest += int(receipt.earned)
	if int(funds.deposit.get("start_on", 0)) >= first_day and int(funds.deposit.start_on) <= last_day:
		flow.deposit_principal_placed += int(funds.deposit.principal)
	return flow
