extends RefCounted

const ModelMarket = preload("res://scripts/model_market.gd")
const HardwareMarket = preload("res://scripts/hardware_market.gd")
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
const CURRENT_MODEL := -2
const BILL_FIELDS := ["revenue", "facility_income", "long_contract_income", "review_fee", "costs", "net", "hardware", "energy", "site", "ads", "interest", "boost", "overhead", "maintenance", "wages", "kwh", "api_cost", "contract_penalty"]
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

const HARDWARE := [
	{"key": "a100", "name": "A100 80GB", "vram": 80, "speed": 20, "parallel": 12, "rent": 6_000, "price": 69_000, "maintenance": 500, "sale_site": Site.SHARED, "idle_kw": 0.17, "load_kw": 0.42, "idle_db": 38, "load_db": 47},
	{"key": "h100", "name": "H100", "vram": 80, "speed": 34, "parallel": 27, "rent": 8_500, "price": 138_000, "maintenance": 950, "sale_site": Site.SHARED, "idle_kw": 0.24, "load_kw": 0.64, "idle_db": 43, "load_db": 54},
	{"key": "mi300", "name": "MI300", "vram": 192, "speed": 42, "parallel": 42, "rent": 12_000, "price": 176_000, "maintenance": 1_250, "sale_site": Site.PARK, "idle_kw": 0.33, "load_kw": 0.86, "idle_db": 49, "load_db": 61},
	{"key": "h800", "name": "H800", "vram": 80, "speed": 32, "parallel": 21, "rent": 0, "price": 108_000, "maintenance": 800, "sale_site": Site.SHARED, "idle_kw": 0.24, "load_kw": 0.60, "idle_db": 43, "load_db": 53},
	{"key": "b200", "name": "B200", "vram": 192, "speed": 55, "parallel": 53, "rent": 0, "price": 248_000, "maintenance": 1_700, "sale_site": Site.PARK, "idle_kw": 0.39, "load_kw": 1.08, "idle_db": 51, "load_db": 63},
	{"key": "b300", "name": "B300", "vram": 288, "speed": 68, "parallel": 69, "rent": 0, "price": 365_000, "maintenance": 2_400, "sale_site": Site.FULL, "idle_kw": 0.48, "load_kw": 1.38, "idle_db": 53, "load_db": 65},
	{"key": "rtx5090", "name": "RTX 5090", "vram": 32, "speed": 34, "parallel": 20, "rent": 0, "price": 49_000, "maintenance": 720, "sale_site": Site.HOME, "idle_kw": 0.18, "load_kw": 0.58, "idle_db": 41, "load_db": 56},
	{"key": "rx9070xt", "name": "RX 9070 XT", "vram": 16, "speed": 22, "parallel": 13, "rent": 0, "price": 26_000, "maintenance": 410, "sale_site": Site.HOME, "idle_kw": 0.14, "load_kw": 0.32, "idle_db": 37, "load_db": 50},
	{"key": "rtx5060ti", "name": "RTX 5060 Ti 16GB", "vram": 16, "speed": 18, "parallel": 11, "rent": 0, "price": 18_000, "maintenance": 320, "sale_site": Site.HOME, "idle_kw": 0.11, "load_kw": 0.20, "idle_db": 36, "load_db": 46},
	{"key": "r9700", "name": "Radeon AI PRO R9700", "vram": 32, "speed": 28, "parallel": 22, "rent": 0, "price": 42_000, "maintenance": 590, "sale_site": Site.HOME, "idle_kw": 0.16, "load_kw": 0.33, "idle_db": 38, "load_db": 50},
	{"key": "rtxpro6000", "name": "RTX PRO 6000 Blackwell", "vram": 96, "speed": 41, "parallel": 35, "rent": 0, "price": 134_000, "maintenance": 1_070, "sale_site": Site.SHARED, "idle_kw": 0.22, "load_kw": 0.62, "idle_db": 42, "load_db": 56},
	{"key": "mi350x", "name": "Instinct MI350X", "vram": 288, "speed": 62, "parallel": 59, "rent": 0, "price": 286_000, "maintenance": 1_950, "sale_site": Site.PARK, "idle_kw": 0.43, "load_kw": 1.00, "idle_db": 51, "load_db": 63},
	{"key": "mi355x", "name": "Instinct MI355X", "vram": 288, "speed": 73, "parallel": 74, "rent": 0, "price": 392_000, "maintenance": 2_650, "sale_site": Site.FULL, "idle_kw": 0.49, "load_kw": 1.40, "idle_db": 54, "load_db": 65},
	{"key": "rtxpro5000", "name": "RTX PRO 5000 72GB", "vram": 72, "speed": 36, "parallel": 31, "rent": 0, "price": 94_000, "maintenance": 880, "sale_site": Site.SHARED, "idle_kw": 0.18, "load_kw": 0.33, "idle_db": 39, "load_db": 51},
	{"key": "rtxpro6000server", "name": "RTX PRO 6000 Server", "vram": 96, "speed": 45, "parallel": 42, "rent": 0, "price": 164_000, "maintenance": 1_230, "sale_site": Site.SHARED, "idle_kw": 0.24, "load_kw": 0.64, "idle_db": 45, "load_db": 59},
	{"key": "arcb70", "name": "Arc Pro B70", "vram": 32, "speed": 27, "parallel": 21, "rent": 0, "price": 35_000, "maintenance": 480, "sale_site": Site.HOME, "idle_kw": 0.14, "load_kw": 0.31, "idle_db": 37, "load_db": 49},
	{"key": "mi350p", "name": "Instinct MI350P", "vram": 144, "speed": 49, "parallel": 46, "rent": 0, "price": 226_000, "maintenance": 1_480, "sale_site": Site.PARK, "idle_kw": 0.27, "load_kw": 0.68, "idle_db": 46, "load_db": 57},
]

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
var historical_calendar := true
var api_orders: Array[Dictionary] = []
var contract_backup := -1
var market_day := 0
var current_market := {"api": 0, "weights": 0}
var deployment_quarter := 0
var deployment_models: Array[int] = []


func _init(use_historical_calendar := true) -> void:
	historical_calendar = use_historical_calendar
	extend_fleet()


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
	if leased.size() == CLASSIC_CARD_COUNT:
		for entries in [owned, bought_on, installed, jobs]:
			if entries.size() != CLASSIC_CARD_COUNT:
				return false
		extend_fleet()
	return valid_snapshot()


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
	if won() and (listing_offer < 0 or listing_offer >= LISTING_OFFERS.size() or month() < listing_month() or not month_closed or not review_ready() or cash <= 0):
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
			if field == "long_contract_income" and index + 1 < first_day_of_month(LONG_CONTRACT_MONTH) and not report.has(field):
				continue
			if field == "review_fee" and index + 1 < first_day_of_month(LONG_CONTRACT_MONTH + 1) and not report.has(field):
				continue
			if not historical_calendar and field in ["api_cost", "contract_penalty"] and not report.has(field):
				continue
			if not report.get(field) is int:
				return false
		if index + 1 >= first_day_of_month(LONG_CONTRACT_MONTH + 1):
			if not report.get("client_revenue") is Dictionary:
				return false
			for name in report.client_revenue:
				if not name is String or not report.client_revenue[name] is int or report.client_revenue[name] <= 0:
					return false
	if racks.size() > rack_limit() or not valid_equipment():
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
	var pending := 0 if month_closed else int(monthly_bill().net)
	return cash - debt + pending + property_value() + equipment_value() + racks.size() * RACK_PRICE


func property_value() -> int:
	return FACILITY_BOOK_VALUE if location == Site.OWNED else 0


func won() -> bool:
	return end_reason == "listed"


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
		"profit": profit, "net_cash": cash - debt, "clients": clients.size(), "deliveries": deliveries,
		"concentration": ceili(100.0 * largest / revenue) if revenue > 0 else 100, "dominant_client": dominant_client,
	}


func listing_issue(index: int) -> String:
	if index < 0 or index >= LISTING_OFFERS.size():
		return "请选择可用的发行方案。"
	if finished or month() < listing_month() or not month_closed:
		return "2026 年 12 月起可在月末申请发行。" if historical_calendar else "最终章的月末结算后可以申请发行。"
	if not review_ready():
		return "需要先完成 %d 天的上市审阅。" % REVIEW_DAYS
	var offer: Dictionary = LISTING_OFFERS[index]
	var metrics := listing_metrics()
	if int(metrics.profit) < int(offer.profit):
		return "最近两个月的经营利润不足。"
	if int(metrics.net_cash) < int(offer.cash) or 2 * debt > cash:
		return "扣除贷款后的现金不足，或贷款余额超过现金的一半。"
	if int(metrics.deliveries) < LISTING_DELIVERIES or int(metrics.clients) < LISTING_CLIENTS:
		return "近期交付量或付费客户数不足。"
	if int(metrics.concentration) > int(offer.concentration):
		return "最大客户的营收占比过高。"
	if construction_days > 0 or tenant_days > 0:
		return "请先完成在建机房和分区租约。"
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
	end_reason = "listed"
	finished = true
	return ""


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
	if cash < int(offer.signing_fee):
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
	if cash < GRID_FEE:
		return "现金不足以支付接入费。"
	cash -= GRID_FEE
	grid_reserved = true
	return ""


func start_construction() -> String:
	if finished or location == Site.OWNED or construction_days > 0:
		return "当前无法启动新的机房建设。"
	if project_power_mw() < BUILD_POWER_MW:
		return "自建机房需要至少 16 GW 的已签约接入容量。"
	if cash < BUILD_COST:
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


func borrow(amount: int) -> String:
	if debt + amount > CREDIT_LIMIT:
		return "贷款余额将超过授信上限。"
	cash += amount
	debt += amount
	return ""


func repay(amount: int) -> String:
	amount = mini(amount, debt)
	if cash < amount:
		return "现金不足以还款。"
	cash -= amount
	debt -= amount
	return ""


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
	return 125 + 35 * int(ModelMarket.models[model].api.tier)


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
	return int(order.work) * (30 + 18 * int(ModelMarket.models[model].api.tier))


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
	if cash < RACK_PRICE:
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


func used_quote_change(slot: int) -> int:
	var before := ModelMarket.quarter_start(day) - 1
	var card: Dictionary = HARDWARE[slot]
	if not historical_calendar or before < 1 or not HardwareMarket.used_available(card.key, before):
		return 0
	return purchase_price(slot, true) - HardwareMarket.used_price(card.key, card.price, before)


func purchase_price(slot: int, used := false) -> int:
	var card: Dictionary = HARDWARE[slot]
	return HardwareMarket.used_price(card.key, card.price, day) if used and historical_calendar else int(card.price)


func purchase_site(slot: int) -> int:
	if historical_calendar and HARDWARE[slot].key == "a100":
		return Site.HOME
	return int(HARDWARE[slot].sale_site)


func purchase_issue(slot: int, used := false) -> String:
	if slot < 0 or slot >= HARDWARE.size() or finished or month_closed or owned[slot]:
		return "这台设备当前无法买入。"
	if reserved_for_long_contract(slot):
		return "长约履行期间无法买断这台设备。"
	if used and not used_available(slot):
		return "二手市场当前没有这款卡。"
	if not used and not stock_available(slot):
		return "这款卡不在本季现货目录。"
	var site := purchase_site(slot)
	if location < site:
		return "迁入%s后可以采购。" % LOCATIONS[site].name
	if not jobs[slot].is_empty():
		return "设备有已派发的任务，空闲时可以买断。"
	if cash < purchase_price(slot, used):
		return "现金不足以购买设备。"
	return "" if leased[slot] else device_rack_issue()


func purchase(slot: int, used := false) -> String:
	var issue := purchase_issue(slot, used)
	if not issue.is_empty():
		return issue
	cash -= purchase_price(slot, used)
	if not leased[slot]:
		racks[racks.find(-1)] = slot
	leased[slot] = false
	owned[slot] = true
	bought_on[slot] = day
	return ""


func resale_value(slot: int) -> int:
	if not owned[slot]:
		return 0
	if historical_calendar:
		var condition := maxf(54.0, 88.0 - maxi(0, day - bought_on[slot]) / 3.0)
		return floori(purchase_price(slot, true) * condition / 100.0)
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
	if cash < int(replacement.hire):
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
	var needs_cash := last_of_month() and cash + int(monthly_bill().net) + int(forecast().net) <= 0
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
	var risk := contract_outlook()
	var missed := int(risk.shortage) > 0 and not bool(risk.covered)
	var long_contract_income := LONG_CONTRACT_RATE if long_contract_active() and not missed else 0
	var client_revenue := {}
	var costs := {"hardware": 0, "energy": 0, "site": 0, "ads": 0, "boost": 0, "interest": 0, "overhead": 0, "maintenance": 0, "wages": 0, "review_fee": 0, "api_cost": int(risk.cost), "contract_penalty": LONG_CONTRACT_PENALTY if missed else 0}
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
				costs.maintenance += int(HARDWARE[slot].maintenance)
		costs.wages = crew_wages
		costs.energy = use.energy
		costs.site = venue().rent
		costs.ads = CAMPAIGNS[campaign].cost
		costs.boost = BOOST_COST if boosting else 0
		costs.interest = ceili(debt * INTEREST_RATE)
		costs.overhead = OPERATING_COST
		if day == review_started_on:
			costs.review_fee = REVIEW_FEE
	var total := 0
	for cost in costs.values():
		total += int(cost)
	return {
		"revenue": revenue + facility_income + long_contract_income, "facility_income": facility_income,
		"long_contract_income": long_contract_income, "costs": total, "client_revenue": client_revenue,
		"net": revenue + facility_income + long_contract_income - total, "completed": completed, "trials": trials,
		"training": training, "hardware": costs.hardware, "energy": costs.energy,
		"site": costs.site, "ads": costs.ads, "interest": costs.interest,
		"boost": costs.boost, "overhead": costs.overhead, "marketing": marketing_forecast(trials),
		"maintenance": costs.maintenance, "wages": costs.wages, "review_fee": costs.review_fee,
		"api_cost": costs.api_cost, "contract_penalty": costs.contract_penalty,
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


func settle() -> Dictionary:
	if finished or awaiting_next_month():
		return {}
	if auto_dispatch:
		dispatch_by_crew()
	var report := forecast()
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
	if last_of_month():
		var bill := monthly_bill()
		cash += int(bill.net)
		month_closed = true
		report["month_bill"] = bill
	campaign = 0
	boosting = false
	trial_offered = false
	if month_closed and cash <= 0:
		end_reason = "insolvent"
	elif location == 0 and neighbors <= EVICTION_THRESHOLD:
		end_reason = "evicted"
	finished = not end_reason.is_empty()
	if not finished and not month_closed:
		advance_day()
	return report


func advance_day() -> void:
	day += 1
	crew_wages = int(CREWS[crew].wage)
	crew_dispatched = 0
	if construction_days > 0:
		construction_days -= 1
		if construction_days == 0:
			location = Site.OWNED
			history.back()["facility_opened"] = true
