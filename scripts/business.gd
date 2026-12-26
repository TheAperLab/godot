extends RefCounted

const ModelMarket = preload("res://scripts/model_market.gd")
const HardwareMarket = preload("res://scripts/hardware_market.gd")
const UsedHardware = preload("res://scripts/used_hardware.gd")
const CompanyRules = preload("res://scripts/company_rules.gd")
const CorporateTreasury = preload("res://scripts/corporate_treasury.gd")
const BankLending = preload("res://scripts/bank_lending.gd")
const DataCenterPark = preload("res://scripts/data_center_park.gd")
const STARTING_CASH := 200_000
const DAYS_PER_MONTH := 30
const CHAPTER_COUNT := 6
const HISTORICAL_CHAPTER_STARTS := [1, 2, 3, 4, 13, 19]
const HISTORICAL_LISTING_MONTH := 24
const REVIEW_CHAPTER := 5
const REVIEW_DAYS := 3
const REVIEW_FEE := 25_000
const LISTING_DELIVERIES := 24
const LISTING_CLIENTS := 4
const LONG_CONTRACT_MONTH := 3
const LONG_CONTRACT_FIRST_DAY := DAYS_PER_MONTH * 2 + 1
const LONG_CONTRACT_DAYS := 20
const LONG_CONTRACT_LAST_SIGN_DAY := LONG_CONTRACT_FIRST_DAY + DAYS_PER_MONTH - LONG_CONTRACT_DAYS
const LONG_CONTRACT_RATE := 20_000
const LONG_CONTRACT_WORK := 75
const LONG_CONTRACT_PENALTY := 12_000
const LONG_CONTRACT_CLIENT := "青禾制作联盟"
const DAILY_API_LIMIT := 2
const OPERATING_COST := 7_000
const HOME_RACK_LIMIT := 2
const HOSTED_RACK_LIMIT := 6
const CLASSIC_CARD_COUNT := 6
const RACK_PRICE := 8_000
const BOOST_COST := 4_500
const BOOST_TRAFFIC := 3
const TRAINING_VRAM := 16
const TRAINING_GATE_MW := 1_000
const BUILD_POWER_MW := 16_000
const EXPANSION_DEALS := 14
const GRID_FEE := 45_000
const BUILD_COST := 120_000
const BUILD_DAYS := 2
const FACILITY_BOOK_VALUE := 80_000
const EVICTION_THRESHOLD := 20
const CREDIT_LIMIT := 300_000
const INTEREST_RATE := 0.006
const MONTHLY_PRINCIPAL_RATE := 0.10
const CURRENT_MODEL := -2
const COMPANY_BILL_FIELDS := ["center_income", "center_cost", "accountant_wages", "factoring_fee", "partner_fee", "park_prelease_penalty"]
const BANK_BILL_FIELDS := ["working_interest", "construction_interest"]
const DEFAULT_COMPANY := {
	"listed_on": 0, "close": 0, "prior_close": 0, "filed_month": 0, "accountant": false,
	"factored_on": 0, "factored_amount": 0, "centers": {}, "providers": {},
}
const BILL_FIELDS := [
	"revenue", "facility_income", "long_contract_income", "review_fee", "costs", "net", "hardware", "energy", "site", "ads", "interest", "boost", "overhead", "maintenance", "wages", "kwh", "api_cost", "contract_penalty",
	"center_income", "center_cost", "accountant_wages", "factoring_fee", "partner_fee",
	"working_interest", "construction_interest", "park_prelease_penalty",
]
const SAVED_FIELDS := [
	"day", "cash", "debt", "delivered", "trained", "location", "grid_reserved", "construction_days",
	"tenant_index", "tenant_days", "tenant_total", "campaign", "price", "awareness", "public_favor",
	"ad_pressure", "boosting", "trial_offered", "neighbors", "quiet", "finished", "end_reason",
	"leased", "owned", "bought_on", "installed", "jobs", "racks", "history", "customers",
	"month_closed", "crew", "crew_wages", "crew_dispatched", "auto_dispatch", "long_contract_slot", "long_contract_signed_day",
	"review_started_on", "listing_offer", "historical_calendar", "api_orders", "contract_backup",
]
const HISTORICAL_SAVE_FIELDS := ["historical_calendar", "api_orders", "contract_backup"]

enum Service { SINGLE, MULTI, TRAINING, RENTAL }
enum Site { HOME, SHARED, PARK, FULL, OWNED }

const LISTING_OFFERS := [
	{"name": "稳健发行", "proceeds": 300_000, "cash": 150_000, "profit": 100_000, "concentration": 50},
	{"name": "扩大募资", "proceeds": 600_000, "cash": 500_000, "profit": 350_000, "concentration": 35},
]

static var HARDWARE: Array[Dictionary] = HardwareMarket.cards

const CREWS := [
	{"name": "老板亲自调度", "hire": 0, "wage": 0, "limit": 0, "deals": 0, "training": false},
	{"name": "运维工程师", "hire": 10_000, "wage": 3_500, "limit": 2, "deals": 3, "training": false},
	{"name": "运维小组", "hire": 24_000, "wage": 7_500, "limit": 4, "deals": 9, "training": true},
]

const MODELS := [
	{"name": "DeepSeek Flash", "vram": 24, "speed": 5, "parallel_cost": 1, "quality": 1},
	{"name": "Qwen4 35B A3B", "vram": 54, "speed": 4, "parallel_cost": 2, "quality": 2},
	{"name": "Kimi K3.1 Pro", "vram": 108, "speed": 3, "parallel_cost": 3, "quality": 3},
]

const LOCATIONS := [
	{"name": "家中机房", "power_mw": 0.012, "rent": 0, "signing_fee": 0, "deals": 0, "tariff": 1.5, "scale": 1},
	{"name": "共享托管机房", "power_mw": 80.0, "rent": 5_000, "signing_fee": 22_000, "deals": 3, "tariff": 1.2, "scale": 18},
	{"name": "园区算力协议", "power_mw": 1_250.0, "rent": 16_000, "signing_fee": 75_000, "deals": 9, "tariff": 0.95, "scale": 55},
	{"name": "整机房长租", "power_mw": 16_000.0, "rent": 28_000, "signing_fee": 95_000, "deals": EXPANSION_DEALS, "tariff": 0.85, "scale": 100},
	{"name": "自建机房", "power_mw": 16_000.0, "rent": 9_000, "tariff": 0.82, "scale": 105},
]

const TENANCIES := [
	{"name": "高校计算中心", "power_gw": 4, "daily": 17_000, "days": 2},
	{"name": "模型服务商", "power_gw": 8, "daily": 30_000, "days": 3},
	{"name": "企业专属分区", "power_gw": 12, "daily": 46_000, "days": 4},
]

const CAMPAIGNS := [
	{"name": "暂停推广", "cost": 0, "traffic": 0, "awareness": 0, "pressure": 0},
	{"name": "社区投放", "cost": 2_000, "traffic": 3, "awareness": 2, "pressure": 2},
	{"name": "搜索推广", "cost": 6_000, "traffic": 6, "awareness": 5, "pressure": 4},
	{"name": "全渠道推广", "cost": 12_000, "traffic": 10, "awareness": 9, "pressure": 7},
]

const PRICES := [
	{"name": "标准价", "discount": 0, "traffic": 0, "awareness": 0, "favor": 1},
	{"name": "降价 15%", "discount": 15, "traffic": 2, "awareness": 2, "favor": 3},
	{"name": "降价 30%", "discount": 30, "traffic": 4, "awareness": 4, "favor": 1},
]

# Each row specifies the customer, load, quality or base model, reward, and optional concurrency.
const CONTRACTS := [
	[
		["独立研究员", 60, 1, 24_000],
		["翻译工作室", 74, 1, 25_500],
		["独立游戏团队", 86, 1, 28_000],
		["产品设计师", 74, 2, 31_000],
		["咨询顾问", 95, 2, 36_000],
		["投研分析师", 112, 3, 43_000],
	],
	[
		["在线客服平台", 124, 1, 39_000, 16],
		["内容创作工具", 150, 1, 45_000, 21],
		["电商推荐团队", 134, 2, 47_000, 12],
		["直播运营团队", 155, 1, 47_000, 24],
		["高校学习助手", 132, 2, 51_000, 16],
		["假日客服中心", 168, 2, 57_000, 20],
	],
	[
		["律所知识库", 168, 1, 116_000],
		["金融研究组", 220, 2, 140_000],
		["创意写作平台", 150, 0, 91_000],
		["合同审阅团队", 253, 1, 144_000],
		["保险理赔部门", 216, 2, 139_000],
		["专属写作助手", 132, 1, 97_000],
	],
	[
		["独立渲染师", 56, 0, 11_500],
		["建筑设计小组", 70, 0, 13_000],
		["短片制作团队", 112, 0, 18_000],
		["可视化工作室", 83, 0, 14_500],
		["图像处理工作室", 132, 0, 21_000],
		["创业公司批处理", 148, 0, 24_000],
	],
]

var day := 1
var cash := STARTING_CASH
var debt := 0
var delivered := 0
var trained := 0
var location := Site.HOME
var grid_reserved := false
var construction_days := 0
var tenant_index := -1
var tenant_days := 0
var tenant_total := 0
var campaign := 0
var price := 0
var awareness := 0
var public_favor := 50
var ad_pressure := 0
var boosting := false
var trial_offered := false
var neighbors := 100
var quiet := false
var finished := false
var end_reason := ""
var leased: Array[bool] = []
var owned: Array[bool] = []
var bought_on: Array[int] = []
var installed: Array[int] = []
var jobs: Array[Dictionary] = []
var racks: Array[int] = []
var history: Array[Dictionary] = []
var customers: Dictionary = {}
var month_closed := false
var crew := 0
var crew_wages := 0
var crew_dispatched := 0
var auto_dispatch := false
var long_contract_slot := -1
var long_contract_signed_day := 0
var review_started_on := 0
var listing_offer := -1
var company := DEFAULT_COMPANY.duplicate(true)
var treasury := CorporateTreasury.new()
var lending := BankLending.new()
var used_hardware := UsedHardware.new()
var parks: Dictionary[String, DataCenterPark] = {}
var historical_calendar := true
var api_orders: Array[Dictionary] = []
var contract_backup := -1
var market_day := 0
var current_market := {"api": 0, "weights": 0}
var deployment_quarter := 0
var deployment_models: Array[int] = []


func _init(use_historical_calendar := true) -> void:
	historical_calendar = use_historical_calendar
	initialize_parks()
	extend_fleet()


func initialize_parks() -> void:
	parks.clear()
	for city in CompanyRules.park_cities:
		parks[city] = DataCenterPark.new(city)


func extend_fleet() -> void:
	while leased.size() < HARDWARE.size():
		leased.append(false)
		owned.append(false)
		bought_on.append(0)
		installed.append(-1)
		jobs.append({})


func snapshot() -> Dictionary:
	var state := {}
	for field in SAVED_FIELDS:
		state[field] = get(field)
	state["company"] = company
	state["treasury"] = treasury.snapshot()
	state["bank_lending"] = lending.snapshot()
	state["used_hardware"] = used_hardware.snapshot(day)
	var projects := {}
	for city in parks:
		var park := parks[city]
		if not park.site_id.is_empty() or not park.active_reservation(day).is_empty():
			projects[city] = park.snapshot()
	state["data_center_parks"] = projects
	return state.duplicate(true)


func restore_snapshot(state: Dictionary) -> bool:
	var before_contract := not state.has("long_contract_slot") and not state.has("long_contract_signed_day")
	var before_listing := not state.has("review_started_on") and not state.has("listing_offer")
	var before_calendar := not state.has("historical_calendar")
	if before_calendar:
		historical_calendar = false
		api_orders.clear()
		contract_backup = -1
	market_day = 0
	deployment_quarter = 0
	if before_contract:
		long_contract_slot = -1
		long_contract_signed_day = 0
	if before_listing:
		review_started_on = 0
		listing_offer = -1
	for field in SAVED_FIELDS:
		var value: Variant = state.get(field)
		var original: Variant = get(field)
		if before_contract and field in ["long_contract_slot", "long_contract_signed_day"]:
			continue
		if before_listing and field in ["review_started_on", "listing_offer"]:
			continue
		if before_calendar and field in HISTORICAL_SAVE_FIELDS:
			continue
		if typeof(value) != typeof(original):
			return false
		if original is Array:
			for element in value:
				if typeof(element) != original.get_typed_builtin():
					return false
			original.assign(value.duplicate(true))
		else:
			set(field, value.duplicate(true) if value is Dictionary else value)
	var previous_final_day := DAYS_PER_MONTH * (2 if before_contract else LONG_CONTRACT_MONTH)
	if (before_listing and day > previous_final_day) or (before_contract and day >= LONG_CONTRACT_FIRST_DAY):
		return false
	if before_listing and day == previous_final_day and month_closed and cash > 0 and finished and end_reason == "complete":
		finished = false
		end_reason = ""
	if leased.size() >= CLASSIC_CARD_COUNT and leased.size() < HARDWARE.size():
		for entries in [owned, bought_on, installed, jobs]:
			if entries.size() != leased.size():
				return false
		extend_fleet()
	var saved_company: Variant = state.get("company", {})
	if not saved_company is Dictionary:
		return false
	for key in DEFAULT_COMPANY:
		var value: Variant = saved_company.get(key, DEFAULT_COMPANY[key])
		if typeof(value) != typeof(DEFAULT_COMPANY[key]):
			return false
		company[key] = value.duplicate(true) if value is Dictionary else value
	if historical_calendar and end_reason == "listed" and not state.has("company"):
		if listing_offer < 0 or listing_offer >= LISTING_OFFERS.size() or not month_closed or cash <= 0:
			return false
		open_public_market()
		end_reason = ""
		finished = false
	if not valid_snapshot():
		return false
	if not restore_parks(state):
		return false
	used_hardware = UsedHardware.new()
	var used_state: Variant = state.get("used_hardware", {})
	if not used_state is Dictionary or not used_hardware.restore(used_state, day, owned):
		return false
	lending = BankLending.new()
	if state.has("bank_lending"):
		var financed_centers: Dictionary = company.centers.duplicate()
		for park in parks.values():
			for phase in range(park.phases.size()):
				financed_centers[park.loan_id(phase)] = int(park.phases[phase].test_on)
		if not state.bank_lending is Dictionary or not lending.restore(state.bank_lending, day, month(), financed_centers):
			return false
		if not historical_calendar and (not lending.working.is_empty() or not lending.projects.is_empty()):
			return false
	if state.has("treasury"):
		return state.treasury is Dictionary and treasury.restore(state.treasury, day, listed())
	if historical_calendar:
		migrate_treasury()
	return true


func restore_parks(state: Dictionary) -> bool:
	initialize_parks()
	var saved: Variant = state.get("data_center_parks", {})
	if not saved is Dictionary:
		return false
	if not state.has("data_center_parks") and state.has("chengdu_park"):
		saved = {"chengdu": state.chengdu_park}
	for city in saved:
		if not parks.has(city) or not saved[city] is Dictionary or not parks[city].restore(saved[city], day):
			return false
	var chengdu := parks["chengdu"]
	if company.centers.has("chengdu") and chengdu.site_id.is_empty():
		chengdu.site_id = "east"
		if int(company.centers.chengdu) == 0:
			chengdu.land_paid = int(CompanyRules.centers.chengdu.land)
			company.centers.erase("chengdu")
	return true


func valid_snapshot() -> bool:
	if day < 1 or location < Site.HOME or location > Site.OWNED:
		return false
	if campaign < 0 or campaign >= CAMPAIGNS.size() or price < 0 or price >= PRICES.size():
		return false
	if crew < 0 or crew >= CREWS.size() or tenant_index < -1 or tenant_index >= TENANCIES.size():
		return false
	if not end_reason in ["", "insolvent", "evicted", "listed"] or finished != (not end_reason.is_empty()):
		return false
	if review_started_on != 0 and (review_started_on < first_day_of_month(first_month_of_chapter(REVIEW_CHAPTER)) or review_started_on > day):
		return false
	if won() and (listing_offer < 0 or listing_offer >= LISTING_OFFERS.size() or month() < listing_month() or not review_ready()):
		return false
	if end_reason == "listed" and (historical_calendar or not month_closed or cash <= 0):
		return false
	if not won() and listing_offer != -1:
		return false
	if history.size() != (day if finished or month_closed else day - 1):
		return false
	if month_closed != (last_of_month() and history.size() == day):
		return false
	for index in range(history.size()):
		var report := history[index]
		if report.get("day") != index + 1 or not report.get("completed") is int:
			return false
		for field in BILL_FIELDS:
			if (field in COMPANY_BILL_FIELDS or field in BANK_BILL_FIELDS) and not report.has(field):
				continue
			if field == "long_contract_income" and index + 1 < first_day_of_month(LONG_CONTRACT_MONTH) and not report.has(field):
				continue
			if field == "review_fee" and index + 1 < first_day_of_month(LONG_CONTRACT_MONTH + 1) and not report.has(field):
				continue
			if not historical_calendar and field in ["api_cost", "contract_penalty"] and not report.has(field):
				continue
			if not report.get(field) is int:
				return false
		if report.has("loan_payment"):
			var payment: Variant = report.loan_payment
			if not payment is Dictionary or not payment.get("due") is int or not payment.get("paid") is int:
				return false
			if index + 2 != first_day_of_month(month_of_day(index + 1) + 1) or payment.due <= 0 or payment.paid < 0 or payment.paid > payment.due:
				return false
			if payment.paid < payment.due and (not bankrupt() or index + 1 != day):
				return false
			if payment.has("working"):
				var due := 0
				var paid := 0
				for key in ["working", "construction", "legacy"]:
					var entry: Variant = payment.get(key)
					if not entry is Dictionary or not entry.get("due") is int or not entry.get("paid") is int or entry.due < 0 or entry.paid < 0 or entry.paid > entry.due:
						return false
					due += int(entry.due)
					paid += int(entry.paid)
				if due != payment.due or paid != payment.paid or not payment.working.get("from_account") is int or payment.working.from_account < 0 or payment.working.from_account > payment.working.paid:
					return false
		if index + 1 >= first_day_of_month(LONG_CONTRACT_MONTH + 1):
			if not report.get("client_revenue") is Dictionary:
				return false
			for name in report.client_revenue:
				if not name is String or not report.client_revenue[name] is int or report.client_revenue[name] <= 0:
					return false
	if not valid_company() or racks.size() > rack_limit() or not valid_equipment():
		return false
	if long_contract_signed_day == 0:
		if long_contract_slot != -1:
			return false
	else:
		var signed_month := month_of_day(long_contract_signed_day)
		if long_contract_slot < 0 or long_contract_slot >= HARDWARE.size() or not contract_offered_in(signed_month) or long_contract_signed_day > mini(day, contract_last_sign_day(signed_month)):
			return false
		if long_contract_active() and (not device_active(long_contract_slot) or not jobs[long_contract_slot].is_empty()):
			return false
	if not valid_api_orders():
		return false
	if contract_backup != -1 and (not historical_calendar or long_contract_signed_day <= 0 or not ModelMarket.available(contract_backup, "api", day)):
		return false
	for customer in customers:
		if not customer is String or not customers[customer] is int or customers[customer] < 1:
			return false
		var parts: PackedStringArray = customer.split(":")
		if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
			return false
		var service := int(parts[0])
		var contract := int(parts[1])
		if service < 0 or service >= CONTRACTS.size() or contract < 0 or contract >= CONTRACTS[service].size():
			return false
	return true


func valid_equipment() -> bool:
	for fields in [leased, owned, bought_on, installed, jobs]:
		if fields.size() != HARDWARE.size():
			return false
	for slot in racks:
		if slot < -1 or slot >= HARDWARE.size():
			return false
	for slot in range(HARDWARE.size()):
		if racks.count(slot) != (1 if device_active(slot) else 0) or (leased[slot] and owned[slot]):
			return false
		if not historical_calendar and slot >= CLASSIC_CARD_COUNT and device_active(slot):
			return false
		if installed[slot] != -1 and not weights_released(installed[slot]):
			return false
		var job := jobs[slot]
		if job.is_empty():
			continue
		if not device_active(slot) or not job.get("remaining") is int or job.remaining <= 0 or not job.get("started") is bool or not job.get("order") is Dictionary:
			return false
		var order: Dictionary = job.order
		if not order.get("id") is String or not order.get("title") is String:
			return false
		for field in ["day", "type", "work", "requirement", "reward", "parallel"]:
			if not order.get(field) is int:
				return false
		if order.type < Service.SINGLE or order.type > Service.RENTAL or order.work < job.remaining:
			return false
	return true


func net_worth() -> int:
	var pending := 0 if month_closed else int(monthly_bill().net) - current_receivable_advance()
	return spendable_cash() + lending.operating_funds - outstanding_debt() + pending + int(treasury.funds.deposit.get("principal", 0)) + property_value() + equipment_value() + racks.size() * RACK_PRICE


func property_value() -> int:
	var value := FACILITY_BOOK_VALUE if location == Site.OWNED else 0
	for park in parks.values():
		if park.site_id.is_empty():
			continue
		value += park.land_paid
		for phase in range(park.phases.size()):
			var project: Dictionary = park.phases[phase]
			var finance: Dictionary = lending.projects.get(park.loan_id(phase), {})
			value += int(project.grid_paid) + int(project.cash_spent) + int(finance.get("drawn", 0))
	for id in company.centers:
		var site: Dictionary = CompanyRules.centers[id]
		value += int(site.land)
		if int(company.centers[id]) > 0:
			var financing: Dictionary = lending.projects.get(id, {})
			value += int(site.build) - int(financing.get("total", 0)) + int(financing.get("drawn", 0))
	return value


func won() -> bool:
	return end_reason == "listed" or listed()


func listed() -> bool:
	return company.listed_on > 0


func bankrupt() -> bool:
	return end_reason == "insolvent"


func chapter() -> int:
	return chapter_for_month(month())


func chapter_for_month(period: int) -> int:
	if historical_calendar:
		for index in range(CHAPTER_COUNT - 1, -1, -1):
			if period >= HISTORICAL_CHAPTER_STARTS[index]:
				return index + 1
	return clampi(period, 1, CHAPTER_COUNT)


func first_month_of_chapter(chapter_number: int) -> int:
	return HISTORICAL_CHAPTER_STARTS[chapter_number - 1] if historical_calendar else chapter_number


func month() -> int:
	return month_of_day(day)


func month_of_day(operating_day: int) -> int:
	if historical_calendar:
		var date := ModelMarket.date_at(operating_day)
		return (int(date.year) - 2025) * 12 + int(date.month)
	return floori(float(operating_day - 1) / DAYS_PER_MONTH) + 1


func day_of_month() -> int:
	return day - first_day_of_month(month()) + 1


func first_day_of_month(period: int) -> int:
	return ModelMarket.month_start(period) if historical_calendar else (period - 1) * DAYS_PER_MONTH + 1


func days_in_month() -> int:
	var period := month()
	return first_day_of_month(period + 1) - first_day_of_month(period)


func last_of_month() -> bool:
	return day == first_day_of_month(month() + 1) - 1


func listing_month() -> int:
	return HISTORICAL_LISTING_MONTH if historical_calendar else CHAPTER_COUNT


func awaiting_next_month() -> bool:
	return month_closed and not finished


func move_at_month_end_issue() -> String:
	return location_issue(Site.SHARED) if awaiting_next_month() and chapter() == 1 else "可在第一章结算时选择托管机房。"


func advance_month(move_to_shared: bool) -> String:
	if not awaiting_next_month():
		return "当前无法进入下一章。"
	if move_to_shared:
		var issue := move_at_month_end_issue()
		if not issue.is_empty():
			return issue
		move_to(Site.SHARED)
	if chapter() == 1 and not history.is_empty():
		history.back()["chapter_two_site"] = location
	if listed() and company.filed_month < month():
		move_share_price(int(CompanyRules.stock.late_report_bps))
	month_closed = false
	advance_day()
	return ""


func start_listing_review() -> String:
	if finished or chapter() < REVIEW_CHAPTER or month_closed:
		return "请在第五章开始后的经营日安排审阅。"
	if review_started_on > 0:
		return "审阅已经安排。"
	review_started_on = day
	return ""


func review_ready() -> bool:
	return review_started_on > 0 and history.size() >= review_started_on + REVIEW_DAYS - 1


func listing_metrics() -> Dictionary:
	var last_closed_month := month() if month_closed else month() - 1
	var clients := {}
	var deliveries := 0
	var profit := 0
	var revenue := 0
	var first_month := maxi(LONG_CONTRACT_MONTH + 1, last_closed_month - 1)
	for index in range(first_day_of_month(first_month) - 1, first_day_of_month(last_closed_month + 1) - 1):
		var report := history[index]
		deliveries += int(report.completed)
		profit += int(report.net)
		revenue += int(report.revenue)
		for name in report.get("client_revenue", {}):
			clients[name] = int(clients.get(name, 0)) + int(report.client_revenue[name])
	var largest := 0
	var dominant_client := ""
	for name in clients:
		if int(clients[name]) > largest:
			largest = int(clients[name])
			dominant_client = name
	return {
		"profit": profit, "net_cash": cash - outstanding_debt(), "clients": clients.size(), "deliveries": deliveries,
		"concentration": ceili(100.0 * largest / revenue) if revenue > 0 else 100, "dominant_client": dominant_client,
	}


func listing_issue(index: int) -> String:
	if index < 0 or index >= LISTING_OFFERS.size():
		return "请选择可用的发行方案。"
	if listed():
		return "公司已上市。"
	if finished or month() < listing_month() or not month_closed:
		return "2026 年 12 月起可在月末申请发行。" if historical_calendar else "最终章的月末结算后可以申请发行。"
	if not review_ready():
		return "需要先完成 %d 天的上市审阅。" % REVIEW_DAYS
	if historical_calendar and company.filed_month != month():
		return "请先提交本期财务报表。"
	var offer: Dictionary = LISTING_OFFERS[index]
	var metrics := listing_metrics()
	if int(metrics.profit) < int(offer.profit):
		return "最近两个月的经营利润不足。"
	if int(metrics.net_cash) < int(offer.cash) or 2 * outstanding_debt() > cash:
		return "扣除贷款后的现金不足，或贷款余额超过现金的一半。"
	if int(metrics.deliveries) < LISTING_DELIVERIES or int(metrics.clients) < LISTING_CLIENTS:
		return "近期交付量或付费客户数不足。"
	if int(metrics.concentration) > int(offer.concentration):
		return "最大客户的营收占比过高。"
	if construction_days > 0 or tenant_days > 0:
		return "请先完成在建机房和分区租约。"
	if company.centers.values().any(func(opening: int) -> bool: return opening > day):
		return "请等在建算力中心投运后再申请发行。"
	for park in parks.values():
		if park.phases.any(func(project: Dictionary) -> bool: return project.started_on > 0 and project.opened_on == 0):
			return "请等%s园区在建项目完成验收后再申请发行。" % park.profile.name
	for job in jobs:
		if not job.is_empty():
			return "请先交付仍在运行的任务。"
	return ""


func complete_listing(index: int) -> String:
	var issue := listing_issue(index)
	if not issue.is_empty():
		return issue
	listing_offer = index
	cash += int(LISTING_OFFERS[index].proceeds)
	if historical_calendar:
		open_public_market()
	else:
		end_reason = "listed"
		finished = true
	return ""


func valid_company() -> bool:
	if not historical_calendar:
		return company == DEFAULT_COMPANY
	if company.listed_on < 0 or company.listed_on > day:
		return false
	if listed():
		if month_of_day(company.listed_on) < listing_month() or company.close < 1 or company.prior_close < 1:
			return false
		if company.listed_on != first_day_of_month(month_of_day(company.listed_on) + 1) - 1:
			return false
	elif company.close != 0 or company.prior_close != 0:
		return false
	var latest_closed := month() if month_closed else month() - 1
	if company.filed_month < 0 or company.filed_month > latest_closed:
		return false
	if company.factored_on < 0 or company.factored_on > day or company.factored_amount < 0:
		return false
	if company.factored_on > 0 and (not company.accountant or company.factored_amount == 0):
		return false
	for id in company.centers:
		if not CompanyRules.centers.has(id) or not company.centers[id] is int or company.centers[id] < 0 or company.centers[id] > day + int(CompanyRules.centers[id].days):
			return false
	for id in company.providers:
		if not CompanyRules.providers.has(id) or not company.providers[id] is int or company.providers[id] <= 0 or company.providers[id] > day:
			return false
	return true


func open_public_market() -> void:
	var issue_price := int(CompanyRules.stock.issue_price_cents[listing_offer])
	company.listed_on = day
	company.close = issue_price
	company.prior_close = issue_price
	company.filed_month = month()
	treasury.funds.public_shares = offering_share_count(listing_offer)


func offering_share_count(index: int) -> int:
	return ceili(int(LISTING_OFFERS[index].proceeds) * 100.0 / int(CompanyRules.stock.issue_price_cents[index]))


func migrate_treasury() -> void:
	treasury = CorporateTreasury.new()
	var period := 1
	var closing_day := first_day_of_month(2) - 1
	var net := 0
	for report in history:
		net += int(report.net)
		if report.day == closing_day:
			treasury.register_earnings(net)
			if report.day == company.listed_on:
				treasury.funds.public_shares = offering_share_count(listing_offer)
			period += 1
			closing_day = first_day_of_month(period + 1) - 1
			net = 0


func spendable_cash() -> int:
	return cash - treasury.payable_dividend(day)


func operating_cash_reserve() -> int:
	var fixed := OPERATING_COST + int(venue().rent) + rent_total() + int(CREWS[crew].wage) + total_daily_interest()
	if company.accountant:
		fixed += int(CompanyRules.accounting.daily)
	for slot in range(owned.size()):
		if owned[slot]:
			fixed += device_maintenance(slot)
	for id in company.centers:
		var opens_on := int(company.centers[id])
		if opens_on > 0 and opens_on <= day + int(CompanyRules.treasury.cash_reserve_days):
			fixed += int(CompanyRules.centers[id].daily)
	for park in parks.values():
		if park.site_id.is_empty():
			continue
		for phase in range(park.phases.size()):
			if int(park.phases[phase].opened_on) > 0:
				fixed += int(park.operations(phase, day).cost)
	var booked_shortfall := 0 if month_closed else maxi(0, current_receivable_advance() - int(monthly_bill().net))
	return fixed * int(CompanyRules.treasury.cash_reserve_days) + booked_shortfall + principal_due(last_closed_period() + 1)


func dividend_limit() -> int:
	return maxi(0, mini(int(treasury.funds.retained), available_treasury_cash()))


func dividend_issue() -> String:
	if not listed() or finished or not month_closed or month() % 3 != 0 or day <= int(company.listed_on):
		return "上市后的季度末开放现金分红。"
	if int(treasury.last_dividend().get("declared_on", 0)) == day:
		return "本季度已批准现金分红。"
	if company.filed_month != month():
		return "请先披露本季度最后一个月的报表。"
	if dividend_limit() <= 0:
		return "扣除安全现金后，本季度没有可分配金额。"
	return ""


func declare_dividend(amount: int) -> String:
	var issue := dividend_issue()
	if not issue.is_empty():
		return issue
	if amount <= 0 or amount > dividend_limit():
		return "分红金额超过当前可分配上限。"
	var ex_on := next_business_day(day)
	treasury.record_dividend(amount, day, ex_on, next_business_day(ex_on))
	return ""


func next_business_day(from_day: int) -> int:
	var next := from_day + 1
	while int(ModelMarket.date_at(next).weekday) in [0, 6]:
		next += 1
	return next


func available_treasury_cash() -> int:
	var remaining_principal := maxi(0, outstanding_debt() - principal_due(last_closed_period() + 1))
	return maxi(0, spendable_cash() - operating_cash_reserve() - remaining_principal)


func deposit_issue(amount: int) -> String:
	if not historical_calendar or chapter() < 4 or finished:
		return "第四章起可办理公司定期存款。"
	if not treasury.funds.deposit.is_empty():
		return "公司已有一笔未到期存款。"
	if amount <= 0 or amount > available_treasury_cash():
		return "扣除债务和经营预留后，可投资现金不足。"
	return ""


func place_deposit(amount: int) -> String:
	var issue := deposit_issue(amount)
	if not issue.is_empty():
		return issue
	treasury.start_deposit(amount, day)
	cash -= amount
	return ""


func withdraw_deposit() -> String:
	if finished or treasury.funds.deposit.is_empty():
		return "当前没有可取出的存款。"
	cash += treasury.close_deposit(day)
	return ""


func treasury_flows(period: int) -> Dictionary:
	return treasury.cash_flows(first_day_of_month(period), mini(day, first_day_of_month(period + 1) - 1))


func advance_treasury() -> void:
	var deposit: Dictionary = treasury.funds.deposit
	if not deposit.is_empty() and day == int(deposit.matures_on):
		cash += treasury.close_deposit(day)
	var dividend := treasury.last_dividend()
	if day == int(dividend.get("ex_on", 0)):
		company.prior_close = company.close
		company.close = maxi(1, int(company.close) - int(dividend.per_share_cents))
	if day == int(dividend.get("pay_on", 0)):
		cash -= int(dividend.amount)
		treasury.funds.founder_cash += int(dividend.personal)


func move_share_price(basis_points: int) -> void:
	company.prior_close = company.close
	company.close = maxi(1, roundi(company.close * (1.0 + basis_points / 10_000.0)))


func submit_financials() -> String:
	if not historical_calendar or finished or not month_closed or not review_ready():
		return "完成财务审阅后，可在月末提交报表。"
	if company.filed_month == month():
		return "本期报表已提交。"
	company.filed_month = month()
	return ""


func accountant_issue() -> String:
	if not historical_calendar or finished or month_closed or chapter() < 4:
		return "第四章起可在经营日聘用资深会计。"
	if company.accountant:
		return "资深会计已到岗。"
	return "现金不足以支付入职费。" if spendable_cash() < int(CompanyRules.accounting.hire) else ""


func hire_accountant() -> String:
	var issue := accountant_issue()
	if not issue.is_empty():
		return issue
	cash -= int(CompanyRules.accounting.hire)
	company.accountant = true
	return ""


func receivable_offer() -> int:
	if not company.accountant or finished or month_closed or current_receivable_advance() > 0:
		return 0
	var bill := monthly_bill()
	var order_income := int(bill.revenue) - int(bill.long_contract_income) - int(bill.facility_income) - int(bill.center_income)
	return floori(order_income * float(CompanyRules.accounting.receivable_percent) / 100.0)


func factor_receivables() -> String:
	var amount := receivable_offer()
	if amount <= 0:
		return "本月暂无可保理的已交付订单。"
	company.factored_on = day
	company.factored_amount = amount
	cash += amount
	return ""


func current_receivable_advance() -> int:
	if company.factored_on > 0 and month_of_day(company.factored_on) == month():
		return company.factored_amount
	return 0


func center_issue(id: String, financed := false) -> String:
	if not historical_calendar or finished or month_closed or chapter() < 4 or not CompanyRules.centers.has(id):
		return "第四章起可在经营日投资新算力中心。"
	if not company.centers.has(id):
		return "在城市园区规划中安排选址和建设。"
	var site: Dictionary = CompanyRules.centers[id]
	if int(company.centers.get(id, 0)) > 0:
		return "该项目已开工。"
	if site.listed and not listed():
		return "该地块向已上市公司开放。"
	if awareness < int(site.awareness):
		return "知名度达到 %d 后开放。" % int(site.awareness)
	var investment := int(site.build)
	if financed:
		var credit_issue := construction_underwriting_issue()
		if not credit_issue.is_empty():
			return credit_issue
		investment -= construction_credit(id)
	return "现金不足以支付投资。" if spendable_cash() <= investment else ""


func construction_credit(id: String) -> int:
	return floori(int(CompanyRules.centers[id].build) * float(CompanyRules.lending.construction.financed_percent) / 100.0)


func construction_underwriting_issue() -> String:
	var period := last_closed_period()
	if period < 2 or int(monthly_bill(period).net) + int(monthly_bill(period - 1).net) <= 0:
		return "建设贷要求最近两期已结算的经营净额合计为正。"
	return ""


func invest_center(id: String, financed := false) -> String:
	var issue := center_issue(id, financed)
	if not issue.is_empty():
		return issue
	var site: Dictionary = CompanyRules.centers[id]
	company.centers[id] = day + int(site.days)
	var credit := 0
	if financed:
		credit = construction_credit(id)
		var terms: Dictionary = CompanyRules.lending.construction
		var first_draw := ceili(credit * float(terms.first_draw_percent) / 100.0)
		var midpoint := day + ceili(int(site.days) / 2.0)
		var first_due := month_of_day(int(company.centers[id])) + 1
		lending.fund_construction(id, credit, first_draw, midpoint, first_due, int(terms.annual_bps), int(terms.installments))
	cash -= int(site.build) - credit
	return ""


func park_first_phase_online() -> bool:
	var legacy_opening := int(company.centers.get("chengdu", 0))
	return int(parks["chengdu"].phases[0].opened_on) > 0 or (legacy_opening > 0 and day >= legacy_opening)


func park_grid_capacity(phase: int, city := "chengdu") -> float:
	var park := parks[city]
	var parcel := park.site()
	if parcel.is_empty():
		return 0.0
	if phase == 0:
		return float(parcel.grid_mw)
	var first: Dictionary = CompanyRules.park_construction.designs.get(park.phases[0].design, {})
	var committed := float(CompanyRules.park_construction.legacy_power_mw) if first.is_empty() else int(first.it_mw[0]) * float(first.pue)
	return int(parcel.grid_mw) + int(parcel.upgrade_mw) - committed


func park_land_cost(id: String, city := "chengdu") -> int:
	var park := parks[city]
	var credit := park.reservation_paid if park.active_reservation(day) == id else 0
	return int(park.profile.sites[id].land) - credit


func park_phase_issue(phase: int, city := "chengdu") -> String:
	if not parks.has(city):
		return "该城市没有可投资的园区。"
	var park := parks[city]
	if not historical_calendar or chapter() < 4 or phase < 0 or phase >= park.phases.size():
		return "第四章起可在经营日推进算力园区。"
	if park.profile.overseas and not listed():
		return "上市后可在海外购地和建设。"
	if phase == 1 and (not listed() or not park_first_phase_online()):
		return "公司上市且一期投运后，可以启动成都二期。"
	if phase == 0 and company.centers.has(city):
		return "此园区按存档中的原方案建设和运营。"
	if finished:
		return "经营已结束。"
	if month_closed:
		return "本期账单已结算，进入下个月后可办理园区业务。"
	if awareness < int(park.profile.awareness):
		return "知名度达到 %d 后开放%s园区。" % [int(park.profile.awareness), park.profile.name]
	return ""


func park_action_issue(action: String, phase: int, choice: String, city := "chengdu") -> String:
	var issue := park_phase_issue(phase, city)
	if not issue.is_empty():
		return issue
	var park := parks[city]
	var terms := CompanyRules.park_construction
	if action == "release":
		return "" if phase == 0 and not park.active_reservation(day).is_empty() else "当前没有生效的地块保留。"
	if action in ["reserve", "buy"]:
		if phase != 0 or not park.site_id.is_empty() or not park.profile.sites.has(choice):
			return "当前无法选择这块地。"
		var reserved := park.active_reservation(day)
		if not reserved.is_empty() and (action == "reserve" or reserved != choice):
			return "请先完成或放弃当前地块保留。"
		var price := park_land_cost(choice, city) if action == "buy" else int(park.profile.sites[choice].deposit)
		return "可用现金不足以支付地款。" if spendable_cash() < price else ""
	if park.site_id.is_empty():
		return "请先买地。"
	var project := park.phases[phase]
	match action:
		"grid":
			if int(project.grid_on) > 0:
				return "接电工程已签约。"
			return "可用现金不足以支付接电费。" if spendable_cash() < park_grid_fee(phase, city) else ""
		"design":
			if int(project.grid_on) == 0 or int(project.started_on) > 0 or not project.tenant.is_empty() or not terms.designs.has(choice):
				return "接电签约后可以选方案；开工或预租后锁定方案。"
			if project.design == choice:
				return "已经选用该方案。"
			var design: Dictionary = terms.designs[choice]
			return "供电容量不足，请选另一方案或地块。" if int(design.it_mw[phase]) * float(design.pue) > park_grid_capacity(phase, city) else ""
		"prelease":
			if project.design.is_empty() or not project.tenant.is_empty() or int(project.opened_on) > 0 or not terms.tenants.has(choice):
				return "选定设计后、验收前可签一份预租。"
			return ""
		"extend":
			if project.tenant.is_empty() or int(project.opened_on) > 0 or int(project.revised_on) > 0 or day > park.prelease_deadline(project) + int(terms.prelease_grace_days):
				return "每份预租在失效或验收前可以改期一次。"
			return ""
		"cash", "loan":
			if project.design.is_empty() or day < int(project.review_on) or int(project.started_on) > 0:
				return "设计通过审查后才能开工。"
			var advance := park_build_cost(phase, city)
			if action == "loan":
				var credit_issue := construction_underwriting_issue()
				if not credit_issue.is_empty():
					return credit_issue
				advance -= park_construction_credit(phase, city)
			return "可用现金不足以支付首期投入。" if spendable_cash() < advance else ""
		"accept":
			if int(project.started_on) == 0 or day < int(project.test_on) or int(project.opened_on) > 0:
				return "土建、设备、接电与联调完成后可以验收。"
			return ""
	return "当前无法执行这项园区操作。"


func park_grid_fee(phase: int, city: String) -> int:
	var parcel := parks[city].site()
	return int(parcel.get("grid" if phase == 0 else "upgrade", 0))


func park_build_cost(phase: int, city: String) -> int:
	var park := parks[city]
	var design := String(park.phases[phase].design)
	return park.build_cost(phase, design) if not design.is_empty() else 0


func park_construction_credit(phase: int, city := "chengdu") -> int:
	return floori(park_build_cost(phase, city) * float(CompanyRules.lending.construction.financed_percent) / 100.0)


func take_park_action(action: String, phase: int, choice := "", city := "chengdu") -> String:
	var issue := park_action_issue(action, phase, choice, city)
	if not issue.is_empty():
		return issue
	var park := parks[city]
	var terms := CompanyRules.park_construction
	var project := park.phases[phase]
	match action:
		"reserve":
			var parcel: Dictionary = park.profile.sites[choice]
			park.reserved_id = choice
			park.reserved_until = day + int(parcel.hold_days)
			park.reservation_paid = int(parcel.deposit)
			cash -= park.reservation_paid
		"buy":
			cash -= park_land_cost(choice, city)
			park.site_id = choice
			park.land_paid = int(park.profile.sites[choice].land)
			park.clear_reservation()
		"release":
			park.clear_reservation()
		"grid":
			var parcel := park.site()
			project.grid_paid = park_grid_fee(phase, city)
			cash -= int(project.grid_paid)
			project.grid_on = day + int(parcel.grid_days if phase == 0 else parcel.upgrade_days)
		"design":
			project.design = choice
			project.review_on = day + park.review_days(choice)
		"prelease":
			project.tenant = choice
			project.preleased_on = day
		"extend":
			project.revised_on = day
		"cash", "loan":
			park.construction_dates(phase, day)
			var credit := park_construction_credit(phase, city) if action == "loan" else 0
			project.cash_spent = park_build_cost(phase, city) - credit
			cash -= int(project.cash_spent)
			if credit > 0:
				var bank: Dictionary = CompanyRules.lending.construction
				var first := roundi(credit * float(terms.opening_draw_percent) / 100.0)
				var last := roundi(credit * float(terms.acceptance_draw_percent) / 100.0)
				lending.fund_construction(park.loan_id(phase), credit, first, int(project.civil_on), 0, int(bank.annual_bps), int(bank.installments), last)
		"accept":
			project.opened_on = day
			lending.release_construction_balance(park.loan_id(phase), month() + 1)
	return ""


func provider_issue(id: String) -> String:
	if not historical_calendar or finished or month_closed or not CompanyRules.providers.has(id):
		return "请在经营日安排供应商谈判。"
	if company.providers.has(id):
		return "已经发起谈判。"
	var provider: Dictionary = CompanyRules.providers[id]
	if awareness < int(provider.awareness) or public_favor < int(provider.favor):
		return "需要知名度 %d、公众好感 %d。" % [int(provider.awareness), int(provider.favor)]
	for model_id in ModelMarket.available_ids("api", day):
		if CompanyRules.providers_by_model.get(model_id) == id:
			return ""
	return "该供应商尚未发布可用 API。"


func negotiate_provider(id: String) -> String:
	var issue := provider_issue(id)
	if not issue.is_empty():
		return issue
	company.providers[id] = day
	return ""


func provider_discount(model: int) -> int:
	var id: String = CompanyRules.providers_by_model.get(model, "")
	if company.providers.has(id) and day >= int(company.providers[id]) + int(CompanyRules.providers[id].days):
		return int(CompanyRules.providers[id].discount)
	return 0


func venue() -> Dictionary:
	return LOCATIONS[location]


func organic_traffic() -> int:
	var referrals := mini(6, floori(delivered / 2.0))
	var potential := referrals + floori(awareness / 12.0)
	return roundi(potential * (0.45 + public_favor / 100.0))


func daily_traffic() -> int:
	@warning_ignore("integer_division")
	var release_demand := int(market_conditions().weights) / 4
	return organic_traffic() + int(CAMPAIGNS[campaign].traffic) + int(PRICES[price].traffic) + (BOOST_TRAFFIC if boosting else 0) + release_demand


func market_conditions() -> Dictionary:
	if historical_calendar and market_day != day:
		current_market = ModelMarket.conditions(day)
		market_day = day
	return current_market if historical_calendar else {"api": 0, "weights": 0}


func service_open(service: int) -> bool:
	match service:
		Service.SINGLE:
			return delivered >= 2
		Service.MULTI:
			return delivered >= 4 and location > 0
		Service.TRAINING:
			return float(venue().power_mw) > TRAINING_GATE_MW
		_:
			return true


func orders() -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	if finished or awaiting_next_month():
		return offers
	if trial_offered:
		offers.append({
			"id": "%d-trial" % day, "day": day, "title": "开放算力试用", "type": Service.RENTAL,
			"work": 35, "requirement": 0, "reward": 0, "parallel": 0, "trial": true,
		})
	var types: Array[int] = [Service.RENTAL, Service.RENTAL, Service.RENTAL]
	if service_open(Service.SINGLE):
		types.assign([Service.SINGLE, Service.RENTAL, Service.SINGLE])
	if service_open(Service.MULTI):
		types.assign([Service.SINGLE, Service.MULTI, Service.RENTAL])
	if service_open(Service.TRAINING):
		types.assign([Service.TRAINING, Service.SINGLE, Service.MULTI])
	var count := mini(ceili(daily_traffic() / 2.0), 6)
	for index in range(count):
		var kind := types[index % types.size()]
		var catalog: Array = CONTRACTS[kind]
		offers.append(quote_order(kind, (day + index - 1) % catalog.size(), index))
	if chapter() > 1 and not customers.is_empty():
		var offered: Array[String] = []
		for order in offers:
			offered.append(order.get("customer", ""))
		var regulars := customers.keys()
		regulars.sort()
		for offset in range(regulars.size()):
			var key: String = regulars[(day - 1 + offset) % regulars.size()]
			var identity := key.split(":")
			var kind := int(identity[0])
			if service_open(kind) and not offered.has(key):
				offers.append(quote_order(kind, int(identity[1]), count))
				break
	return offers


func quote_order(service: int, contract_index: int, offer_index: int) -> Dictionary:
	var customer := "%d:%d" % [service, contract_index]
	var contract: Array = CONTRACTS[service][contract_index]
	var market := market_conditions()
	var work := int(contract[1])
	var market_rate := 100
	match service:
		Service.RENTAL:
			market_rate += int(market.weights)
		Service.TRAINING:
			market_rate += int(market.weights)
			work += int(market.weights) * 2
		_:
			market_rate -= int(market.api)
			work += int(market.api)
	return {
		"id": "%d-%d-%d" % [day, service, offer_index], "day": day,
		"title": contract[0], "type": service, "work": work, "requirement": contract[2],
		"reward": roundi(int(contract[3]) * (100 - int(PRICES[price].discount)) * market_rate / 10_000.0),
		"parallel": contract[4] if contract.size() > 4 else 0,
		"customer": customer, "returning": chapter() > 1 and customers.has(customer),
	}


func market_locked() -> bool:
	if not api_orders.is_empty():
		return true
	for job in jobs:
		if not job.is_empty() and int(job.order.day) == day:
			return true
	return false


func set_campaign(index: int) -> String:
	if market_locked():
		return "今天已有新订单派发，撤单或进入下一天后可更改推广。"
	campaign = index
	return ""


func set_price(index: int) -> String:
	if market_locked():
		return "今天已有新订单派发，撤单或进入下一天后可改价。"
	price = index
	return ""


func set_boosting(enabled: bool) -> String:
	if market_locked():
		return "请在派单前调整水军投放。"
	boosting = enabled
	return ""


func set_trial(enabled: bool) -> String:
	if market_locked():
		return "请在派单前调整免费试用安排。"
	trial_offered = enabled
	return ""


func marketing_forecast(trials_completed: int) -> Dictionary:
	var ad: Dictionary = CAMPAIGNS[campaign]
	var pricing: Dictionary = PRICES[price]
	var exposure := int(ad.awareness) + int(pricing.awareness) + (6 if boosting else 0) + trials_completed * 8
	var pressure := mini(20, maxi(0, ad_pressure - 3) + int(ad.pressure) + (4 if boosting else 0))
	var favor := int(pricing.favor) if daily_traffic() > 0 else 0
	favor += trials_completed * 8 - (8 if boosting else 0) - maxi(0, pressure - 8) * 2
	return {"awareness": mini(100, awareness + exposure), "favor": clampi(public_favor + favor, 0, 100), "pressure": pressure}


func location_issue(index: int) -> String:
	if finished or index < Site.SHARED or index > Site.FULL:
		return "当前无法签署这份机房协议。"
	if month() == 1 and not awaiting_next_month():
		return "第一个月结算后，可以选择搬入托管机房。"
	var offer: Dictionary = LOCATIONS[index]
	if index <= location:
		return "只能签署更大规模的机房协议。"
	if index == Site.FULL and location < Site.PARK:
		return "请先进入园区机房，再签整机房长租协议。"
	if delivered < int(offer.deals):
		return "交付 %d 单后，机房才会开放这份协议。" % int(offer.deals)
	if spendable_cash() < int(offer.signing_fee):
		return "现金不足以支付签约费。"
	return ""


func sign_location(index: int) -> String:
	if awaiting_next_month():
		return "请在月末选择下个月的场地。"
	var issue := location_issue(index)
	if not issue.is_empty():
		return issue
	move_to(index)
	return ""


func move_to(index: int) -> void:
	cash -= int(LOCATIONS[index].signing_fee)
	location = index
	quiet = false


func project_power_mw() -> float:
	return maxf(float(venue().power_mw), BUILD_POWER_MW if grid_reserved else 0.0)


func reserve_grid() -> String:
	if finished or location < Site.PARK or delivered < EXPANSION_DEALS:
		return "进入园区并累计交付 %d 单后可以预订接入容量。" % EXPANSION_DEALS
	if project_power_mw() >= BUILD_POWER_MW:
		return "已具备 16 GW 建设容量。"
	if spendable_cash() < GRID_FEE:
		return "现金不足以支付接入费。"
	cash -= GRID_FEE
	grid_reserved = true
	return ""


func start_construction() -> String:
	if finished or location == Site.OWNED or construction_days > 0:
		return "当前无法启动新的机房建设。"
	if project_power_mw() < BUILD_POWER_MW:
		return "自建机房需要至少 16 GW 的已签约接入容量。"
	if spendable_cash() < BUILD_COST:
		return "现金不足以支付建造费。"
	cash -= BUILD_COST
	construction_days = BUILD_DAYS
	return ""


func tenant_contract() -> Dictionary:
	return {} if tenant_index < 0 else TENANCIES[tenant_index]


func throughput_factor(leased_gw: int = -1) -> float:
	if location == Site.OWNED:
		if leased_gw < 0:
			leased_gw = int(tenant_contract().get("power_gw", 0))
		return 1.5 - leased_gw * 0.04
	if location == Site.FULL:
		return 1.35
	return 0.75 if quiet else 1.0


func sign_tenant(index: int) -> String:
	if finished or location != Site.OWNED:
		return "自建机房投运后才能出租分区。"
	if tenant_index >= 0:
		return "现有租约结束后才能签下一份。"
	if market_locked():
		return "请在今天派单前签署租约，避免变更已承诺的吞吐。"
	var offer: Dictionary = TENANCIES[index]
	tenant_index = index
	tenant_days = int(offer.days)
	return ""


func last_closed_period() -> int:
	return month() if month_closed else month() - 1


func working_credit_limit() -> int:
	var terms: Dictionary = CompanyRules.lending.working
	var latest := last_closed_period()
	var periods := mini(int(terms.review_months), latest)
	var revenue := 0
	var profit := 0
	for period in range(latest - periods + 1, latest + 1):
		var bill := monthly_bill(period)
		revenue += int(bill.revenue)
		profit += int(bill.net)
	var performance := (revenue * int(terms.revenue_percent) + maxi(0, profit) * int(terms.profit_percent)) / (100.0 * maxi(1, periods))
	var limit := mini(int(terms.maximum_limit), int(terms.opening_limit) + floori(performance))
	var factored := 0 if month_closed else current_receivable_advance()
	return maxi(0, limit - factored - legacy_principal_due() - lending.construction_due(month()))


func borrow_issue(amount: int) -> String:
	if finished or month_closed or amount <= 0:
		return "当前无法借款。"
	if historical_calendar:
		return "超出当前流动资金授信额度。" if amount + lending.working_balance() > working_credit_limit() else ""
	if debt + amount > CREDIT_LIMIT:
		return "贷款余额将超过授信上限。"
	return ""


func borrow(amount: int) -> String:
	var issue := borrow_issue(amount)
	if not issue.is_empty():
		return issue
	if historical_calendar:
		var terms: Dictionary = CompanyRules.lending.working
		lending.draw_working(amount, int(terms.annual_bps), month() + int(terms.repayment_months) - 1)
		return ""
	cash += amount
	debt += amount
	return ""


func repay(amount: int) -> String:
	amount = mini(amount, debt)
	if finished or month_closed or amount <= 0:
		return "当前无法还款。"
	if spendable_cash() < amount:
		return "现金不足以还款。"
	cash -= amount
	debt -= amount
	return ""


func repay_working_loan(amount: int) -> String:
	if finished or month_closed or amount <= 0 or amount > lending.working_balance():
		return "当前无法偿还这笔周转贷。"
	if spendable_cash() < maxi(0, amount - lending.operating_funds):
		return "可用现金不足以还款。"
	cash -= lending.repay_working(amount)
	return ""


func park_loan_scope(id: String) -> Dictionary:
	var parts := id.rsplit("_park_", true, 1)
	if parts.size() != 2 or not parks.has(parts[0]):
		return {}
	var phase := int(parts[1]) - 1
	if not parts[1].is_valid_int() or phase < 0 or phase >= parks[parts[0]].phases.size():
		return {}
	return {"city": parts[0], "phase": phase}


func repay_construction_loan(id: String, amount: int) -> String:
	var loan: Dictionary = lending.projects.get(id, {})
	var scope := park_loan_scope(id)
	var opened_on := int(company.centers.get(id, 0)) if scope.is_empty() else int(parks[scope.city].phases[scope.phase].opened_on)
	if finished or month_closed or loan.is_empty() or opened_on == 0 or day < opened_on or amount <= 0 or amount > int(loan.balance):
		return "投运后可提前偿还建设贷。"
	if spendable_cash() < amount:
		return "可用现金不足以还款。"
	cash -= amount
	loan.balance -= amount
	return ""


func outstanding_debt() -> int:
	return debt + lending.working_balance() + lending.construction_balance()


func total_daily_interest() -> int:
	return ceili(debt * INTEREST_RATE) + lending.daily_interest(lending.working) + lending.daily_interest(lending.projects.values())


func legacy_principal_due() -> int:
	return ceili(debt * MONTHLY_PRINCIPAL_RATE) if historical_calendar else 0


func principal_due(period := 0) -> int:
	if period == 0:
		period = month()
	return legacy_principal_due() + lending.working_due(period) + lending.construction_due(period)


func settle_principal() -> Dictionary:
	var period := month()
	var working_due := lending.working_due(period)
	var project_due := lending.construction_due(period)
	var legacy_due := legacy_principal_due()
	var due := working_due + project_due + legacy_due
	if due == 0:
		return {}
	var working_paid := mini(working_due, lending.operating_funds + maxi(0, spendable_cash()))
	var working_cash := lending.repay_working(working_paid)
	cash -= working_cash
	var legacy_paid := mini(legacy_due, maxi(0, spendable_cash()))
	cash -= legacy_paid
	debt -= legacy_paid
	var project_paid := lending.repay_due_construction(period, maxi(0, spendable_cash()))
	cash -= project_paid
	var result := {"due": due, "paid": working_paid + legacy_paid + project_paid}
	if working_due > 0 or project_due > 0:
		result["working"] = {"due": working_due, "paid": working_paid, "from_account": working_paid - working_cash}
		result["construction"] = {"due": project_due, "paid": project_paid}
		result["legacy"] = {"due": legacy_due, "paid": legacy_paid}
	return result


func settled_loan_payment(period: int) -> Dictionary:
	var last_day := first_day_of_month(period + 1) - 1
	return history[last_day - 1].get("loan_payment", {}) if last_day <= history.size() else {}


func set_quiet(enabled: bool) -> String:
	if location > 0:
		return "静音限功率只适用于家中机房。"
	if market_locked():
		return "今天已有新订单派发，撤单或进入下一天后可切换静音。"
	quiet = enabled
	return ""


func active_slots() -> int:
	return leased.count(true) + owned.count(true)


func long_contract_active() -> bool:
	return long_contract_signed_day > 0 and not finished and not month_closed and day >= long_contract_signed_day and day < long_contract_signed_day + LONG_CONTRACT_DAYS


func reserved_for_long_contract(slot: int) -> bool:
	return slot == long_contract_slot and long_contract_active()


func long_contract_offer_issue() -> String:
	if not contract_offered_in(month()):
		return "长约在第三章开放。"
	if contract_signed_this_month():
		return "本月的长约已签署。"
	if day > contract_last_sign_day():
		return "本月剩余天数不足，无法履行整份长约。"
	if finished or month_closed:
		return "本轮经营已结束。"
	return ""


func long_contract_slot_issue(slot: int) -> String:
	var issue := long_contract_offer_issue()
	if not issue.is_empty():
		return issue
	if slot < 0 or slot >= HARDWARE.size() or not device_active(slot):
		return "请先租用或购买一张显卡。"
	if not jobs[slot].is_empty():
		return "请等这台设备的任务交付后再签约。"
	if capacity(slot) < contract_work():
		return "这张卡的吞吐不足以履行长约。"
	return ""


func sign_long_contract(slot: int) -> String:
	var issue := long_contract_slot_issue(slot)
	if not issue.is_empty():
		return issue
	long_contract_slot = slot
	long_contract_signed_day = day
	contract_backup = -1
	return ""


func contract_offered_in(period: int) -> bool:
	return period >= LONG_CONTRACT_MONTH if historical_calendar else period == LONG_CONTRACT_MONTH


func contract_signed_this_month() -> bool:
	return long_contract_signed_day > 0 and month() == month_of_day(long_contract_signed_day)


func contract_last_sign_day(period := 0) -> int:
	if period == 0:
		period = month() if historical_calendar else LONG_CONTRACT_MONTH
	return first_day_of_month(period + 1) - LONG_CONTRACT_DAYS


func contract_work() -> int:
	var market := market_conditions()
	return LONG_CONTRACT_WORK + 3 * int(market.api) + 2 * int(market.weights)


func contract_outlook() -> Dictionary:
	var shortage := 0
	if long_contract_active() and historical_calendar:
		shortage = maxi(0, contract_work() - capacity(long_contract_slot))
	var covered := shortage > 0 and contract_backup >= 0
	return {"shortage": shortage, "covered": covered, "cost": shortage * contract_api_unit_cost(contract_backup) if covered else 0}


func contract_api_unit_cost(model: int) -> int:
	var base := 125 + 35 * int(ModelMarket.models[model].api.tier)
	return roundi(base * (100 - provider_discount(model)) / 100.0)


func set_contract_backup(model: int) -> String:
	if not historical_calendar or not long_contract_active() or month_closed:
		return "这份长约当前无法更改备用 API。"
	if model != -1 and not ModelMarket.available(model, "api", day):
		return "备用 API 还未上线。"
	contract_backup = model
	return ""


func open_models() -> Array[int]:
	if not historical_calendar:
		return [0, 1, 2]
	var start := ModelMarket.quarter_start(day)
	if deployment_quarter != start:
		var largest_vram := 0
		for card in HARDWARE:
			largest_vram = maxi(largest_vram, int(card.vram))
		deployment_models = ModelMarket.deployment_batch(start, largest_vram)
		deployment_quarter = start
	return deployment_models


func can_install_model(id: int) -> bool:
	return open_models().has(id)


func weights_released(id: int) -> bool:
	if historical_calendar:
		return ModelMarket.available(id, "weights", day)
	return id >= 0 and id < MODELS.size()


func model_data(id: int) -> Dictionary:
	if historical_calendar:
		return ModelMarket.models.get(id, {})
	return MODELS[id] if id >= 0 and id < MODELS.size() else {}


func api_assigned(order_id: String) -> bool:
	return api_orders.any(func(entry: Dictionary) -> bool: return entry.order.id == order_id)


func eligible_for_api(order: Dictionary) -> bool:
	return historical_calendar and order.get("type") in [Service.SINGLE, Service.MULTI]


func api_order_issue(order: Dictionary, model: int) -> String:
	if finished or month_closed or not eligible_for_api(order) or order.get("day") != day:
		return "只有当天的模型调用订单可以交给 API。"
	if assigned_slot(order.id) >= 0 or api_assigned(order.id):
		return "这张订单已经派发。"
	if api_orders.size() >= DAILY_API_LIMIT:
		return "今天的 API 派单额度已用完。"
	if not ModelMarket.available(model, "api", day):
		return "此模型 API 还未上线。"
	if int(ModelMarket.models[model].api.tier) < int(order.requirement):
		return "这项 API 的质量等级低于订单要求。"
	return ""


func assign_api(order: Dictionary, model: int) -> String:
	var issue := api_order_issue(order, model)
	if not issue.is_empty():
		return issue
	if not orders().has(order):
		return "订单报价已变更，请重新选择。"
	api_orders.append({"order": order.duplicate(true), "model": model})
	return ""


func unassign_api(order_id: String) -> String:
	for index in range(api_orders.size()):
		if api_orders[index].order.id == order_id:
			api_orders.remove_at(index)
			return ""
	return "这张订单没有交给 API。"


func api_cost(order: Dictionary, model: int) -> int:
	var cost := int(order.work) * (30 + 18 * int(ModelMarket.models[model].api.tier))
	return roundi(cost * (100 - provider_discount(model)) / 100.0)


func valid_api_orders() -> bool:
	if api_orders.is_empty():
		return true
	if not historical_calendar or month_closed or finished or api_orders.size() > DAILY_API_LIMIT:
		return false
	var seen := {}
	for entry in api_orders:
		var model: Variant = entry.get("model")
		var order: Variant = entry.get("order")
		if not model is int or not order is Dictionary or not ModelMarket.available(model, "api", day):
			return false
		if not orders().has(order) or not eligible_for_api(order):
			return false
		if seen.has(order.id) or assigned_slot(order.id) >= 0 or int(ModelMarket.models[model].api.tier) < int(order.requirement):
			return false
		seen[order.id] = true
	return true


func rack_limit() -> int:
	return HOME_RACK_LIMIT if location == Site.HOME else HOSTED_RACK_LIMIT


func rack_purchase_issue() -> String:
	if finished:
		return "本轮经营已结束。"
	if racks.size() >= rack_limit():
		return "家中最多放 %d 台机柜，搬入机房后可扩容。" % HOME_RACK_LIMIT if location == Site.HOME else "当前机房的机柜位已满。"
	if spendable_cash() < RACK_PRICE:
		return "现金不足以购买机柜。"
	return ""


func purchase_rack() -> String:
	var issue := rack_purchase_issue()
	if not issue.is_empty():
		return issue
	cash -= RACK_PRICE
	racks.append(-1)
	return ""


func device_rack_issue() -> String:
	if racks.has(-1):
		return ""
	if racks.size() < rack_limit():
		return "请先购买一台空机柜。"
	return "机柜已满。请先腾出一个机柜，或搬到更大的场地。" if location == Site.HOME else "机柜已满。请先腾出一个机柜。"


func device_active(slot: int) -> bool:
	return leased[slot] or owned[slot]


func rent_total() -> int:
	var rent := 0
	for slot in range(leased.size()):
		if leased[slot]:
			rent += int(HARDWARE[slot].rent)
	return rent


func lease(slot: int) -> String:
	if finished or int(HARDWARE[slot].rent) == 0:
		return "此设备当前只开放购买。"
	if device_active(slot):
		return "这台设备已在机架中。"
	var issue := device_rack_issue()
	if not issue.is_empty():
		return issue
	racks[racks.find(-1)] = slot
	leased[slot] = true
	return ""


func release(slot: int) -> String:
	if not leased[slot]:
		return "这台设备没有待退租的合同。"
	if reserved_for_long_contract(slot):
		return "长约履行期间无法退租这台设备。"
	if not jobs[slot].is_empty():
		return "设备有已派发的任务，请先完成任务或取消派单。"
	leased[slot] = false
	installed[slot] = -1
	racks[racks.find(slot)] = -1
	return ""


func stock_available(slot: int) -> bool:
	return HardwareMarket.stock_on(day).has(HARDWARE[slot].key) if historical_calendar else slot < CLASSIC_CARD_COUNT


func used_available(slot: int) -> bool:
	return historical_calendar and HardwareMarket.used_available(HARDWARE[slot].key, day)


func used_offers(slot: int) -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	if not used_available(slot):
		return offers
	var card: Dictionary = HARDWARE[slot]
	var base := purchase_price(slot, true)
	for grade in HardwareMarket.used_pricing.grades:
		var profile: Dictionary = HardwareMarket.used_pricing.grades[grade]
		var stock := HardwareMarket.used_supply(card.key, grade, day)
		offers.append({
			"grade": grade, "name": profile.name, "condition": int(profile.condition),
			"price": HardwareMarket.graded_price(base, grade),
			"stock": stock, "remaining": maxi(0, stock - used_hardware.purchases_this_week(card.key, grade, day)),
			"maintenance": HardwareMarket.maintenance_cost(int(card.maintenance), int(profile.condition)),
		})
	return offers


func used_quote_change(slot: int) -> int:
	var before := ModelMarket.quarter_start(day) - 1
	var card: Dictionary = HARDWARE[slot]
	if not historical_calendar or before < 1 or not HardwareMarket.used_available(card.key, before):
		return 0
	var prior := HardwareMarket.graded_price(HardwareMarket.used_price(card.key, card.price, before), HardwareMarket.STANDARD_GRADE)
	return purchase_price(slot, true) - prior


func purchase_price(slot: int, used := false, grade := HardwareMarket.STANDARD_GRADE) -> int:
	var card: Dictionary = HARDWARE[slot]
	if used and historical_calendar:
		return HardwareMarket.graded_price(HardwareMarket.used_price(card.key, card.price, day), grade)
	return int(card.price)


func purchase_site(slot: int) -> int:
	var card: Dictionary = HARDWARE[slot]
	var site: String = card.get("historical_sale_site", card.sale_site) if historical_calendar else card.sale_site
	return Site[site.to_upper()]


func purchase_issue(slot: int, used := false, grade := HardwareMarket.STANDARD_GRADE) -> String:
	if slot < 0 or slot >= HARDWARE.size() or finished or month_closed or owned[slot]:
		return "这台设备当前无法买入。"
	if reserved_for_long_contract(slot):
		return "长约履行期间无法买断这台设备。"
	if used:
		if not used_available(slot):
			return "二手市场当前没有这款卡。"
		var key := String(HARDWARE[slot].key)
		var stock := HardwareMarket.used_supply(key, grade, day)
		if stock == 0:
			return "这个成色档本周没有供货。"
		if used_hardware.purchases_this_week(key, grade, day) >= stock:
			return "这个成色档本周已售罄。"
	elif not stock_available(slot):
		return "这款卡不在本季现货目录。"
	var site := purchase_site(slot)
	if location < site:
		return "迁入%s后可以采购。" % LOCATIONS[site].name
	if not jobs[slot].is_empty():
		return "设备有已派发的任务，空闲时可以买断。"
	if spendable_cash() < purchase_price(slot, used, grade):
		return "现金不足以购买设备。"
	return "" if leased[slot] else device_rack_issue()


func purchase(slot: int, used := false, grade := HardwareMarket.STANDARD_GRADE) -> String:
	var issue := purchase_issue(slot, used, grade)
	if not issue.is_empty():
		return issue
	cash -= purchase_price(slot, used, grade)
	if not leased[slot]:
		racks[racks.find(-1)] = slot
	leased[slot] = false
	owned[slot] = true
	bought_on[slot] = day
	if used:
		used_hardware.purchase(slot, HARDWARE[slot].key, grade, day)
	return ""


func device_maintenance(slot: int) -> int:
	var base := int(HARDWARE[slot].maintenance)
	return HardwareMarket.maintenance_cost(base, used_hardware.condition(slot)) if historical_calendar else base


func equipment_service_cost(slot: int) -> int:
	var terms := HardwareMarket.used_pricing
	var restored := maxi(0, int(terms.service_condition) - used_hardware.condition(slot))
	return ceili(int(HARDWARE[slot].price) * restored * float(terms.service_price_percent) / (100.0 * HardwareMarket.FULL_CONDITION))


func equipment_service_issue(slot: int) -> String:
	if not historical_calendar or finished or month_closed or slot < 0 or slot >= HARDWARE.size() or not owned[slot]:
		return "可在经营日整备自有设备。"
	if used_hardware.condition(slot) >= int(HardwareMarket.used_pricing.maintenance_threshold):
		return "设备状态良好。"
	if reserved_for_long_contract(slot) or not jobs[slot].is_empty():
		return "请先完成设备正在处理的订单或长约。"
	if spendable_cash() < equipment_service_cost(slot):
		return "可用现金不足以支付整备费。"
	return ""


func service_equipment(slot: int) -> String:
	var issue := equipment_service_issue(slot)
	if not issue.is_empty():
		return issue
	cash -= equipment_service_cost(slot)
	used_hardware.conditions[slot] = int(HardwareMarket.used_pricing.service_condition)
	return ""


func resale_value(slot: int) -> int:
	if not owned[slot]:
		return 0
	if historical_calendar:
		return HardwareMarket.resale_price(purchase_price(slot, true), day - bought_on[slot], used_hardware.condition(slot))
	return floori(int(HARDWARE[slot].price) * maxi(45, 76 - (day - bought_on[slot])) / 100.0)


func equipment_value() -> int:
	var value := 0
	for slot in range(owned.size()):
		value += resale_value(slot)
	return value


func sell(slot: int) -> String:
	if slot < 0 or slot >= HARDWARE.size() or finished or month_closed or not owned[slot]:
		return "只能出售自有设备。"
	if reserved_for_long_contract(slot):
		return "长约履行期间无法出售这台设备。"
	if not jobs[slot].is_empty():
		return "请在任务交付后再卖出这台设备。"
	cash += resale_value(slot)
	used_hardware.conditions.erase(slot)
	owned[slot] = false
	bought_on[slot] = 0
	installed[slot] = -1
	racks[racks.find(slot)] = -1
	return ""


func set_model(slot: int, model: int) -> String:
	if not service_open(Service.SINGLE):
		return "交付 2 单算力租赁后开放模型部署。"
	if not device_active(slot):
		return "请先租用或购买这台设备。"
	if reserved_for_long_contract(slot):
		return "长约履行期间锁定设备配置。"
	if not jobs[slot].is_empty():
		return "任务进行期间锁定模型。"
	if not weights_released(model):
		return "模型权重尚未开放。"
	if not can_install_model(model):
		return "本季度不开放新增部署。"
	if int(model_data(model).vram) > int(HARDWARE[slot].vram):
		return "这台设备的显存不足以部署该模型。"
	installed[slot] = model
	return ""


func capacity(slot: int, service: int = Service.RENTAL, factor: float = -1.0, selected_model: int = CURRENT_MODEL) -> int:
	if not device_active(slot):
		return 0
	var multiplier := 5
	if service != Service.RENTAL:
		var model := installed[slot] if selected_model == CURRENT_MODEL else selected_model
		if model < 0:
			return 0
		multiplier = int(model_data(model).get("speed", 0))
	return floori(int(HARDWARE[slot].speed) * multiplier * (throughput_factor() if factor < 0.0 else factor))


func concurrency(slot: int, selected_model: int = CURRENT_MODEL) -> int:
	var model := installed[slot] if selected_model == CURRENT_MODEL else selected_model
	if not device_active(slot) or model < 0:
		return 0
	var limit := float(HARDWARE[slot].parallel) / int(model_data(model).get("parallel_cost", 1))
	return floori(limit * throughput_factor())


func assigned_slot(order_id: String) -> int:
	for slot in range(jobs.size()):
		if not jobs[slot].is_empty() and jobs[slot].order.id == order_id:
			return slot
	return -1


func assignment_issue(slot: int, order: Dictionary, selected_model: int = CURRENT_MODEL) -> String:
	if order.is_empty():
		return "请先从左侧选择一张订单。"
	if not device_active(slot):
		return "请先租用或购买这台设备。"
	if reserved_for_long_contract(slot):
		return "这张卡已分配给长约客户。"
	if not jobs[slot].is_empty():
		return "这台设备已经有任务。"
	if assigned_slot(order.id) >= 0 or api_assigned(order.id):
		return "这张订单已经派发。"
	var service := int(order.type)
	var model := installed[slot] if selected_model == CURRENT_MODEL else selected_model
	if not service_open(service):
		return "这项业务暂未开放。"
	if service != Service.RENTAL and model < 0:
		return "请先在配置里部署模型。"
	if service != Service.RENTAL and not weights_released(model):
		return "模型权重尚未开放。"
	if service != Service.RENTAL and model != installed[slot] and not can_install_model(model):
		return "本季度不开放新增部署。"
	var profile := model_data(model)
	if service != Service.RENTAL and int(profile.vram) > int(HARDWARE[slot].vram):
		return "这台设备的显存不足以部署该模型。"
	var throughput := capacity(slot, service, -1.0, model)
	if service == Service.TRAINING:
		if historical_calendar and int(profile.quality) < int(order.requirement) + 1:
			return "当前模型的质量低于微调订单要求。"
		if not historical_calendar and model != int(order.requirement):
			return "此单指定 %s，请在配卡时选择该模型。" % MODELS[order.requirement].name
		if int(profile.vram) + TRAINING_VRAM > int(HARDWARE[slot].vram):
			return "微调还需 %d GB 显存，这台设备的显存不足。" % TRAINING_VRAM
	else:
		if service != Service.RENTAL and int(profile.quality) < int(order.requirement):
			return "当前模型的质量低于订单要求。"
		if int(order.work) > throughput:
			return "这台设备的日吞吐不足，请换更快的卡或调整配置。"
		if int(order.parallel) > concurrency(slot, model):
			return "当前配置的峰值并发不足，请换卡或选用更轻量的模型。"
	return ""


func assign(slot: int, order: Dictionary, selected_model: int = CURRENT_MODEL) -> String:
	var issue := assignment_issue(slot, order, selected_model)
	if not issue.is_empty():
		return issue
	if int(order.type) != Service.RENTAL and selected_model != CURRENT_MODEL:
		installed[slot] = selected_model
	jobs[slot] = {"order": order, "remaining": order.work, "started": false}
	return ""


func unassign(slot: int) -> String:
	if bool(jobs[slot].get("started", false)):
		return "这个微调任务已开始，设备会保留到交付。"
	jobs[slot] = {}
	return ""


func set_crew(level: int) -> String:
	if finished or level == crew:
		return "当前无法变更这项雇佣。"
	var replacement: Dictionary = CREWS[level]
	if delivered < int(replacement.deals):
		return "累计交付 %d 单后开放雇佣。" % replacement.deals
	var wages := maxi(crew_wages, int(replacement.wage))
	if spendable_cash() < int(replacement.hire):
		return "现金不足以支付入职费。"
	cash -= int(replacement.hire)
	crew = level
	crew_wages = wages
	auto_dispatch = level > 0
	return ""


func crew_orders_left() -> int:
	return maxi(0, int(CREWS[crew].limit) - crew_dispatched)


func dispatch_by_crew() -> int:
	var sent := 0
	if finished or crew == 0:
		return sent
	var offers := orders()
	for attempt in range(crew_orders_left()):
		var plan := next_crew_assignment(offers)
		if plan.is_empty():
			break
		var issue := assign(int(plan.slot), plan.order, int(plan.model))
		if not issue.is_empty():
			break
		sent += 1
		crew_dispatched += 1
	return sent


func next_crew_assignment(offers: Array[Dictionary]) -> Dictionary:
	var plan := {}
	var best_daily := -1.0
	var best_capacity := 0
	var needs_cash := last_of_month() and month_end_cash_forecast(monthly_bill(), forecast()) <= 0
	var local_models := open_models()
	for slot in range(jobs.size()):
		if not device_active(slot) or not jobs[slot].is_empty():
			continue
		if location == Site.HOME and neighbors + int(utilities(slot).goodwill) <= EVICTION_THRESHOLD:
			continue
		var slot_models := local_models
		var deployed := installed[slot]
		if deployed >= 0 and not slot_models.has(deployed):
			slot_models = local_models.duplicate()
			slot_models.push_front(deployed)
		for order in offers:
			var service := int(order.type)
			if service == Service.TRAINING and not CREWS[crew].training:
				continue
			var candidates := [CURRENT_MODEL] if service == Service.RENTAL else slot_models
			for model in candidates:
				if not assignment_issue(slot, order, model).is_empty():
					continue
				var throughput := capacity(slot, service, -1.0, model)
				var days := ceili(float(order.work) / throughput)
				if needs_cash and (days > 1 or int(order.reward) == 0):
					continue
				var daily := 5_000.0 if order.get("trial", false) else float(order.reward) / days
				if daily < best_daily or (is_equal_approx(daily, best_daily) and throughput >= best_capacity):
					continue
				plan = {"slot": slot, "order": order, "model": model}
				best_daily = daily
				best_capacity = throughput
	return plan


func device_utilization(slot: int) -> float:
	if not device_active(slot):
		return 0.0
	if reserved_for_long_contract(slot):
		return minf(float(contract_work()) / capacity(slot), 1.0)
	var job := jobs[slot]
	if job.is_empty():
		return 0.0
	return minf(float(job.remaining) / capacity(slot, int(job.order.type)), 1.0)


func utilities(assume_busy_slot: int = -1) -> Dictionary:
	var kwh := 0.0
	var sound := pow(10.0, 32.0 / 10.0)
	for slot in range(leased.size()):
		if not device_active(slot):
			continue
		var hardware: Dictionary = HARDWARE[slot]
		var job := jobs[slot]
		var reserved := reserved_for_long_contract(slot)
		var active_hours := 24.0 * device_utilization(slot)
		kwh += float(hardware.idle_kw) * (24.0 - active_hours) + float(hardware.load_kw) * active_hours
		var db := float(hardware.idle_db) if not reserved and job.is_empty() and slot != assume_busy_slot else float(hardware.load_db)
		sound += pow(10.0, (db - (8.0 if quiet else 0.0)) / 10.0)
	kwh *= float(venue().scale) * (0.82 if quiet else 1.0)
	kwh += int(tenant_contract().get("power_gw", 0)) * 300
	var noise := roundi(10.0 * log(sound) / log(10.0))
	var goodwill := 0
	if location == 0:
		if noise <= 48:
			goodwill = mini(4, 100 - neighbors)
		elif noise > 52:
			goodwill = -mini(30, (noise - 52) * 2)
	return {"energy": roundi(kwh * float(venue().tariff)), "kwh": roundi(kwh), "noise": noise, "goodwill": goodwill}


func forecast() -> Dictionary:
	var revenue := 0
	var completed := 0
	var training := 0
	var trials := 0
	var facility_income := 0
	var center_income := 0
	var risk := contract_outlook()
	var missed := int(risk.shortage) > 0 and not bool(risk.covered)
	var long_contract_income := LONG_CONTRACT_RATE if long_contract_active() and not missed else 0
	var client_revenue := {}
	var costs := {"hardware": 0, "energy": 0, "site": 0, "ads": 0, "boost": 0, "interest": 0, "overhead": 0, "maintenance": 0, "wages": 0, "review_fee": 0, "api_cost": int(risk.cost), "contract_penalty": LONG_CONTRACT_PENALTY if missed else 0}
	var working_interest := 0
	var construction_interest := 0
	for field in COMPANY_BILL_FIELDS:
		if field != "center_income":
			costs[field] = 0
	var use := utilities()
	if not finished and not awaiting_next_month():
		facility_income = int(tenant_contract().get("daily", 0))
		if facility_income > 0:
			client_revenue[tenant_contract().name] = facility_income
		if long_contract_income > 0:
			client_revenue[LONG_CONTRACT_CLIENT] = long_contract_income
		for entry in api_orders:
			var order: Dictionary = entry.order
			revenue += int(order.reward)
			completed += 1
			costs.api_cost += api_cost(order, int(entry.model))
			client_revenue[order.title] = int(client_revenue.get(order.title, 0)) + int(order.reward)
		for slot in range(jobs.size()):
			var job := jobs[slot]
			if not job.is_empty() and int(job.remaining) <= capacity(slot, int(job.order.type)):
				if job.order.get("trial", false):
					trials += 1
				else:
					revenue += int(job.order.reward)
					var client: String = job.order.title
					client_revenue[client] = int(client_revenue.get(client, 0)) + int(job.order.reward)
					completed += 1
					if int(job.order.type) == Service.TRAINING:
						training += 1
		costs.hardware = rent_total()
		for slot in range(owned.size()):
			if owned[slot]:
				costs.maintenance += device_maintenance(slot)
		costs.wages = crew_wages
		costs.energy = use.energy
		costs.site = venue().rent
		costs.ads = CAMPAIGNS[campaign].cost
		costs.boost = BOOST_COST if boosting else 0
		working_interest = lending.daily_interest(lending.working)
		construction_interest = lending.daily_interest(lending.projects.values())
		costs.interest = ceili(debt * INTEREST_RATE) + working_interest + construction_interest
		costs.overhead = OPERATING_COST
		if day == review_started_on:
			costs.review_fee = REVIEW_FEE
		if company.accountant:
			costs.accountant_wages = int(CompanyRules.accounting.daily)
		if company.factored_on == day:
			costs.factoring_fee = ceili(company.factored_amount * float(CompanyRules.accounting.factoring_fee_percent) / 100.0)
		for id in company.providers:
			if company.providers[id] == day:
				costs.partner_fee += int(CompanyRules.providers[id].fee)
		for id in company.centers:
			var opening := int(company.centers[id])
			if opening > 0 and day >= opening:
				var center: Dictionary = CompanyRules.centers[id]
				costs.center_cost += int(center.daily)
				center_income += int(center.income)
				client_revenue[center.name + " · 批发客户"] = int(center.income)
		for park in parks.values():
			if park.site_id.is_empty():
				continue
			for phase in range(park.phases.size()):
				var activity: Dictionary = park.operations(phase, day)
				center_income += int(activity.prelease) + int(activity.spot)
				costs.center_cost += int(activity.cost)
				costs.park_prelease_penalty += int(activity.penalty)
				if int(activity.prelease) > 0:
					var tenant: Dictionary = park.tenant_offer(park.phases[phase].tenant)
					client_revenue[tenant.name] = int(client_revenue.get(tenant.name, 0)) + int(activity.prelease)
				if int(activity.spot) > 0:
					var client: String = park.project_label(phase) + "算力批发"
					if park.city_id == "chengdu":
						client = "成都算力园区 · %s期批发" % ("一" if phase == 0 else "二")
					client_revenue[client] = int(activity.spot)
	var total := 0
	for cost in costs.values():
		total += int(cost)
	return {
		"revenue": revenue + facility_income + long_contract_income + center_income, "facility_income": facility_income,
		"long_contract_income": long_contract_income, "costs": total, "client_revenue": client_revenue,
		"net": revenue + facility_income + long_contract_income + center_income - total, "completed": completed, "trials": trials,
		"training": training, "hardware": costs.hardware, "energy": costs.energy,
		"site": costs.site, "ads": costs.ads, "interest": costs.interest,
		"boost": costs.boost, "overhead": costs.overhead, "marketing": marketing_forecast(trials),
		"working_interest": working_interest, "construction_interest": construction_interest,
		"maintenance": costs.maintenance, "wages": costs.wages, "review_fee": costs.review_fee,
		"api_cost": costs.api_cost, "contract_penalty": costs.contract_penalty,
		"center_income": center_income, "center_cost": costs.center_cost, "accountant_wages": costs.accountant_wages,
		"factoring_fee": costs.factoring_fee, "partner_fee": costs.partner_fee,
		"park_prelease_penalty": costs.park_prelease_penalty,
		"noise": use.noise, "goodwill": use.goodwill, "kwh": use.kwh,
	}


func monthly_bill(month := 0) -> Dictionary:
	var bill := {}
	for field in BILL_FIELDS:
		bill[field] = 0
	if month == 0:
		month = self.month()
	var first_day := first_day_of_month(month)
	var last_day := first_day_of_month(month + 1) - 1
	for report in history:
		if int(report.day) < first_day or int(report.day) > last_day:
			continue
		for item in bill:
			bill[item] += int(report.get(item, 0))
	return bill


func month_end_cash_forecast(bill: Dictionary, today: Dictionary) -> int:
	var fixed_cost := int(today.overhead) + int(today.site) + int(today.hardware) + int(today.maintenance) + int(today.interest) + int(CREWS[crew].wage)
	fixed_cost += int(today.accountant_wages) + int(today.center_cost) - int(today.center_income)
	var days_remaining := days_in_month() - day_of_month()
	var deposit: Dictionary = treasury.funds.deposit
	var returned := 0
	if not deposit.is_empty() and int(deposit.matures_on) <= day + days_remaining:
		returned = int(deposit.principal) + int(deposit.interest)
	var eligible_fixed := fixed_cost - int(today.interest) + int(today.center_income)
	var eligible := eligible_working_expenses(bill) + eligible_working_expenses(today) + eligible_fixed * days_remaining
	var covered := mini(lending.operating_funds, eligible)
	var returned_principal := mini(lending.working_due(month()), lending.operating_funds - covered)
	return spendable_cash() + returned + int(bill.net) + int(today.net) - days_remaining * fixed_cost - principal_due() - current_receivable_advance() + covered + returned_principal


func eligible_working_expenses(bill: Dictionary) -> int:
	var result := 0
	for field in ["hardware", "maintenance", "energy", "site", "overhead", "wages", "accountant_wages", "ads", "api_cost", "center_cost"]:
		result += int(bill[field])
	return result


func settle() -> Dictionary:
	if finished or awaiting_next_month():
		return {}
	if auto_dispatch:
		dispatch_by_crew()
	var report := forecast()
	if historical_calendar:
		for slot in racks:
			if slot >= 0 and owned[slot]:
				used_hardware.wear(slot, device_utilization(slot))
	report["day"] = day
	report["location"] = location
	report["crew_orders"] = crew_dispatched
	var results: Array[Dictionary] = []
	for entry in api_orders:
		var order: Dictionary = entry.order
		results.append({"title": order.title, "text": "已交付", "paid": last_of_month()})
		customers[order.customer] = int(customers.get(order.customer, 0)) + 1
	api_orders.clear()
	for slot in range(jobs.size()):
		var job := jobs[slot]
		if job.is_empty():
			continue
		job.remaining = maxi(0, int(job.remaining) - capacity(slot, int(job.order.type)))
		if int(job.remaining) == 0:
			var trial: bool = job.order.get("trial", false)
			results.append({"title": job.order.title, "text": "试用完成" if trial else "已交付", "paid": not trial and last_of_month()})
			var customer: String = job.order.get("customer", "")
			if not trial and not customer.is_empty():
				customers[customer] = int(customers.get(customer, 0)) + 1
			jobs[slot] = {}
		else:
			job.started = true
			var percent := roundi(100.0 * (int(job.order.work) - int(job.remaining)) / int(job.order.work))
			results.append({"title": job.order.title, "text": "微调 %d%%" % percent, "paid": false})
	report["results"] = results
	tenant_total += int(report.facility_income)
	if tenant_days > 0:
		tenant_days -= 1
		if tenant_days == 0:
			tenant_index = -1
	delivered += int(report.completed)
	trained += int(report.training)
	awareness = int(report.marketing.awareness)
	public_favor = int(report.marketing.favor)
	ad_pressure = int(report.marketing.pressure)
	neighbors = clampi(neighbors + int(report.goodwill), 0, 100)
	history.append(report)
	var payment := {}
	if last_of_month():
		var bill := monthly_bill()
		if historical_calendar:
			treasury.register_earnings(int(bill.net) + int(treasury_flows(month()).deposit_interest))
		var receivable_advance := current_receivable_advance()
		var covered := mini(lending.operating_funds, eligible_working_expenses(bill))
		lending.operating_funds -= covered
		cash += int(bill.net) - receivable_advance + covered
		if covered > 0:
			report["working_expenses_paid"] = covered
		if receivable_advance > 0:
			report["receivable_advance"] = receivable_advance
		payment = settle_principal()
		if not payment.is_empty():
			report["loan_payment"] = payment
		month_closed = true
		report["month_bill"] = bill
	campaign = 0
	boosting = false
	trial_offered = false
	if month_closed and (spendable_cash() <= 0 or int(payment.get("paid", 0)) < int(payment.get("due", 0))):
		end_reason = "insolvent"
	elif location == 0 and neighbors <= EVICTION_THRESHOLD:
		end_reason = "evicted"
	finished = not end_reason.is_empty()
	if not finished and month_closed and company.accountant and review_ready():
		submit_financials()
	if listed():
		var quote := CompanyRules.sector_quote(day, int(company.listed_on))
		var bps := roundi(int(quote.bps) * float(CompanyRules.stock.nvda_weight))
		if month_closed:
			var bill: Dictionary = report.month_bill
			var limit := int(CompanyRules.stock.earnings_limit_bps)
			bps += clampi(roundi(limit * int(bill.net) / float(maxi(1, int(bill.revenue)))), -limit, limit)
		move_share_price(bps)
		report["share_close"] = company.close
		report["sector_quote"] = quote
	if not finished and not month_closed:
		advance_day()
	return report


func advance_day() -> void:
	day += 1
	advance_treasury()
	lending.draw_on_progress(day)
	crew_wages = int(CREWS[crew].wage)
	crew_dispatched = 0
	if construction_days > 0:
		construction_days -= 1
		if construction_days == 0:
			location = Site.OWNED
			history.back()["facility_opened"] = true
