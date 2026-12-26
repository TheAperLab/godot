extends RefCounted

const CompanyRules = preload("res://scripts/company_rules.gd")
const LOAN_IDS := ["chengdu_park_1", "chengdu_park_2"]
const PHASE_DEFAULTS := {
	"grid_on": 0, "grid_paid": 0, "design": "", "review_on": 0, "started_on": 0,
	"civil_on": 0, "equipment_on": 0, "test_on": 0, "opened_on": 0, "cash_spent": 0,
	"tenant": "", "preleased_on": 0, "revised_on": 0,
}

var site_id := ""
var land_paid := 0
var reserved_id := ""
var reserved_until := 0
var reservation_paid := 0
var phases: Array[Dictionary] = []


func _init() -> void:
	phases.assign([PHASE_DEFAULTS.duplicate(), PHASE_DEFAULTS.duplicate()])


func snapshot() -> Dictionary:
	return {
		"site_id": site_id, "land_paid": land_paid, "reserved_id": reserved_id,
		"reserved_until": reserved_until, "reservation_paid": reservation_paid, "phases": phases.duplicate(true),
	}


func restore(state: Dictionary, day: int) -> bool:
	for field in ["site_id", "reserved_id"]:
		if not state.get(field) is String or (not state[field].is_empty() and not CompanyRules.chengdu_park.sites.has(state[field])):
			return false
	for field in ["land_paid", "reserved_until", "reservation_paid"]:
		if not state.get(field) is int or state[field] < 0:
			return false
	if not state.get("phases") is Array or state.phases.size() != phases.size():
		return false
	for project in state.phases:
		if not project is Dictionary:
			return false
		for field in PHASE_DEFAULTS:
			if typeof(project.get(field)) != typeof(PHASE_DEFAULTS[field]):
				return false
			if project[field] is int and project[field] < 0:
				return false
		if not project.design.is_empty() and not CompanyRules.chengdu_park.designs.has(project.design):
			return false
		if not project.tenant.is_empty() and (not CompanyRules.chengdu_park.tenants.has(project.tenant) or project.preleased_on <= 0 or project.preleased_on > day or project.design.is_empty()):
			return false
		if project.revised_on > 0 and (project.tenant.is_empty() or project.revised_on < project.preleased_on or project.revised_on > day):
			return false
		if project.started_on > 0 and (project.design.is_empty() or project.grid_on == 0 or project.started_on > day or project.civil_on <= project.started_on or project.equipment_on <= project.started_on or project.test_on <= maxi(project.civil_on, project.equipment_on)):
			return false
		if project.opened_on > 0 and (project.started_on == 0 or project.opened_on < project.test_on or project.opened_on > day):
			return false
		if project.grid_on > 0 and state.site_id.is_empty():
			return false
	site_id = state.site_id
	land_paid = state.land_paid
	reserved_id = state.reserved_id
	reserved_until = state.reserved_until
	reservation_paid = state.reservation_paid
	phases.assign(state.phases.duplicate(true))
	return true


func site() -> Dictionary:
	return CompanyRules.chengdu_park.sites.get(site_id, {})


func active_reservation(day: int) -> String:
	return reserved_id if day <= reserved_until else ""


func clear_reservation() -> void:
	reserved_id = ""
	reserved_until = 0
	reservation_paid = 0


func construction_dates(phase: int, day: int) -> void:
	var project := phases[phase]
	var design: Dictionary = CompanyRules.chengdu_park.designs[project.design]
	project.started_on = day
	project.civil_on = day + int(design.civil_days[phase])
	project.equipment_on = day + int(design.equipment_days[phase])
	project.test_on = maxi(int(project.grid_on), maxi(int(project.civil_on), int(project.equipment_on))) + int(CompanyRules.chengdu_park.commission_days)


func prelease_deadline(project: Dictionary) -> int:
	if project.tenant.is_empty():
		return 0
	var extension := int(CompanyRules.chengdu_park.prelease_extension_days) if project.revised_on > 0 else 0
	return int(project.preleased_on) + int(CompanyRules.chengdu_park.tenants[project.tenant].deadline_days) + extension


func operations(phase: int, day: int) -> Dictionary:
	var project := phases[phase]
	var terms := CompanyRules.chengdu_park
	var result := {"prelease": 0, "spot": 0, "cost": 0, "penalty": 0, "occupied_mw": 0.0}
	var deadline := prelease_deadline(project)
	var last_late_day := deadline + int(terms.prelease_grace_days)
	if int(project.opened_on) == 0:
		if deadline > 0 and day > deadline and day <= last_late_day:
			result.penalty = int(terms.prelease_penalty_daily)
		return result
	var parcel := site()
	var design: Dictionary = terms.designs[project.design]
	var capacity := int(design.it_mw[phase])
	var months_open := floori(float(day - int(project.opened_on)) / 30)
	var share := int(terms.spot_fill_percent[mini(months_open, terms.spot_fill_percent.size() - 1)])
	var contracted := 0
	if deadline > 0 and int(project.opened_on) <= last_late_day:
		var tenant: Dictionary = terms.tenants[project.tenant]
		if day < int(project.opened_on) + int(tenant.term_days):
			contracted = floori(capacity * int(tenant.share_percent) / 100.0)
			var discount := int(terms.prelease_extension_discount) if project.revised_on > 0 else 0
			result.prelease = roundi(contracted * int(tenant.rate) * (100 - discount) / 100.0)
	var spot := (capacity - contracted) * share / 100.0
	result.spot = roundi(spot * int(parcel.spot_rate))
	result.occupied_mw = contracted + spot
	result.cost = int(design.fixed_daily[phase]) + roundi(result.occupied_mw * float(design.pue) * int(parcel.power_cost))
	return result
