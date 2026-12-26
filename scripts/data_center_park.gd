extends RefCounted

const CompanyRules = preload("res://scripts/company_rules.gd")
const PHASE_DEFAULTS := {
	"grid_on": 0, "grid_paid": 0, "design": "", "review_on": 0, "started_on": 0,
	"civil_on": 0, "equipment_on": 0, "test_on": 0, "opened_on": 0, "cash_spent": 0,
	"tenant": "", "preleased_on": 0, "revised_on": 0,
}

var city_id: String
var profile: Dictionary
var site_id := ""
var land_paid := 0
var reserved_id := ""
var reserved_until := 0
var reservation_paid := 0
var phases: Array[Dictionary] = []


func _init(city: String) -> void:
	city_id = city
	profile = CompanyRules.park_cities[city]
	phases.append(PHASE_DEFAULTS.duplicate())
	if city == "chengdu":
		phases.append(PHASE_DEFAULTS.duplicate())


func loan_id(phase: int) -> String:
	return "%s_park_%d" % [city_id, phase + 1]


func project_label(phase: int) -> String:
	if city_id == "chengdu":
		return "成都一期" if phase == 0 else "成都二期"
	return String(profile.name)


func snapshot() -> Dictionary:
	return {
		"site_id": site_id, "land_paid": land_paid, "reserved_id": reserved_id,
		"reserved_until": reserved_until, "reservation_paid": reservation_paid, "phases": phases.duplicate(true),
	}


func restore(state: Dictionary, day: int) -> bool:
	for field in ["site_id", "reserved_id"]:
		if not state.get(field) is String or (not state[field].is_empty() and not profile.sites.has(state[field])):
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
		if not project.design.is_empty() and not CompanyRules.park_construction.designs.has(project.design):
			return false
		if not project.tenant.is_empty() and (not CompanyRules.park_construction.tenants.has(project.tenant) or project.preleased_on <= 0 or project.preleased_on > day or project.design.is_empty()):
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
	return profile.sites.get(site_id, {})


func active_reservation(day: int) -> String:
	return reserved_id if day <= reserved_until else ""


func clear_reservation() -> void:
	reserved_id = ""
	reserved_until = 0
	reservation_paid = 0


func construction_dates(phase: int, day: int) -> void:
	var project := phases[phase]
	var design: Dictionary = CompanyRules.park_construction.designs[project.design]
	project.started_on = day
	project.civil_on = day + int(design.civil_days[phase]) + int(profile.build_days)
	project.equipment_on = day + int(design.equipment_days[phase]) + int(profile.build_days)
	project.test_on = projected_acceptance(phase, day)


func projected_acceptance(phase: int, start: int) -> int:
	var project := phases[phase]
	var design: Dictionary = CompanyRules.park_construction.designs[project.design]
	return acceptance_day(int(project.grid_on), start, phase, design)


func estimated_duration(parcel: Dictionary) -> int:
	return acceptance_day(int(parcel.grid_days), review_days("air"), 0, CompanyRules.park_construction.designs.air)


func acceptance_day(grid_on: int, start: int, phase: int, design: Dictionary) -> int:
	var build_days := maxi(int(design.civil_days[phase]), int(design.equipment_days[phase])) + int(profile.build_days)
	return maxi(grid_on, start + build_days) + int(CompanyRules.park_construction.commission_days)


func review_days(design: String) -> int:
	return maxi(1, int(CompanyRules.park_construction.designs[design].review_days) + int(profile.review_days))


func build_cost(phase: int, design: String) -> int:
	var base: int = int(CompanyRules.park_construction.designs[design].build[phase])
	return roundi(base * int(profile.construction_percent) * (100 - int(profile.support_percent)) / 10_000.0)


func tenant_offer(id: String) -> Dictionary:
	var offer: Dictionary = CompanyRules.park_construction.tenants[id]
	if city_id == "chengdu":
		return offer
	offer = offer.duplicate()
	offer.name = String(profile.name) + ("媒体联盟" if id == "studio" else "模型服务商")
	offer.rate = roundi(int(offer.rate) * float(site().spot_rate) / 2050.0)
	offer.deadline_days = int(offer.deadline_days) + (30 if profile.overseas else 0) + maxi(0, int(profile.build_days))
	return offer


func prelease_deadline(project: Dictionary) -> int:
	if project.tenant.is_empty():
		return 0
	var extension := int(CompanyRules.park_construction.prelease_extension_days) if project.revised_on > 0 else 0
	return int(project.preleased_on) + int(tenant_offer(project.tenant).deadline_days) + extension


func operations(phase: int, day: int) -> Dictionary:
	var project := phases[phase]
	var terms := CompanyRules.park_construction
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
		var tenant := tenant_offer(project.tenant)
		if day < int(project.opened_on) + int(tenant.term_days):
			contracted = floori(capacity * int(tenant.share_percent) / 100.0)
			var discount := int(terms.prelease_extension_discount) if project.revised_on > 0 else 0
			result.prelease = roundi(contracted * int(tenant.rate) * (100 - discount) / 100.0)
	var spot := (capacity - contracted) * share / 100.0
	result.spot = roundi(spot * int(parcel.spot_rate))
	result.occupied_mw = contracted + spot
	result.cost = int(design.fixed_daily[phase]) + roundi(result.occupied_mw * float(design.pue) * int(parcel.power_cost))
	return result
