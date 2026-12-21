extends RefCounted

const STARTING_CASH := 200_000
const TARGET_CASH := 450_000
const MAX_DAY := 16
const TRAINING_VRAM := 16
const TRAINING_GATE_MW := 1_000
const EVICTION_THRESHOLD := 20
const CREDIT_LIMIT := 300_000
const INTEREST_RATE := 0.006

enum Service { SINGLE, MULTI, TRAINING, RENTAL }

const HARDWARE := [
	{"name": "A100 80GB", "vram": 80, "speed": 20, "parallel": 12, "rent": 6_000, "idle_kw": 0.17, "load_kw": 0.42, "idle_db": 38, "load_db": 47},
	{"name": "H100", "vram": 80, "speed": 34, "parallel": 27, "rent": 8_500, "idle_kw": 0.24, "load_kw": 0.64, "idle_db": 43, "load_db": 54},
	{"name": "MI300", "vram": 192, "speed": 42, "parallel": 42, "rent": 12_000, "idle_kw": 0.33, "load_kw": 0.86, "idle_db": 49, "load_db": 61},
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
]

const CAMPAIGNS := [
	{"name": "暂停推广", "cost": 0, "traffic": 0},
	{"name": "社区投放", "cost": 2_000, "traffic": 3},
	{"name": "搜索推广", "cost": 6_000, "traffic": 6},
	{"name": "全渠道推广", "cost": 12_000, "traffic": 10},
]

const PRICES := [
	{"name": "标准价", "discount": 0, "traffic": 0},
	{"name": "降价 15%", "discount": 15, "traffic": 2},
	{"name": "降价 30%", "discount": 30, "traffic": 4},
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
var location := 0
var campaign := 0
var price := 0
var neighbors := 100
var quiet := false
var finished := false
var end_reason := ""
var leased: Array[bool] = [false, false, false]
var installed: Array[int] = [-1, -1, -1]
var jobs: Array[Dictionary] = [{}, {}, {}]
var history: Array[Dictionary] = []


func net_worth() -> int:
	return cash - debt


func won() -> bool:
	return end_reason == "complete" and net_worth() >= TARGET_CASH and trained > 0


func venue() -> Dictionary:
	return LOCATIONS[location]


func daily_traffic() -> int:
	var referrals := mini(6, floori(delivered / 2.0))
	return referrals + int(CAMPAIGNS[campaign].traffic) + int(PRICES[price].traffic)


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
	if finished:
		return offers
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
		var source: Array = catalog[(day + index - 1) % catalog.size()]
		offers.append({
			"id": "%d-%d-%d" % [day, kind, index],
			"day": day,
			"title": source[0],
			"type": kind,
			"work": source[1],
			"requirement": source[2],
			"reward": roundi(int(source[3]) * (100 - int(PRICES[price].discount)) / 100.0),
			"parallel": source[4] if source.size() > 4 else 0,
		})
	return offers


func market_locked() -> bool:
	for job in jobs:
		if not job.is_empty() and int(job.order.day) == day:
			return true
	return false


func set_campaign(index: int) -> String:
	if market_locked():
		return "今天已有新订单派发，撤单或结算后可更改推广。"
	var forecast_today := forecast()
	if cash < int(forecast_today.costs) - int(forecast_today.ads) + int(CAMPAIGNS[index].cost):
		return "现金不足以支付推广和今天的开支。"
	campaign = index
	return ""


func set_price(index: int) -> String:
	if market_locked():
		return "今天已有新订单派发，撤单或结算后可改价。"
	price = index
	return ""


func sign_location(index: int) -> String:
	var offer: Dictionary = LOCATIONS[index]
	if index <= location:
		return "只能签署更大规模的机房协议。"
	if delivered < int(offer.deals):
		return "交付 %d 单后，机房才会开放这份协议。" % int(offer.deals)
	var costs := forecast()
	var required := int(offer.signing_fee) + int(offer.rent) + int(costs.costs) - int(costs.site)
	if cash < required:
		return "现金不足以支付签约费和今天的机房开支。"
	cash -= int(offer.signing_fee)
	location = index
	quiet = false
	return ""


func borrow(amount: int) -> String:
	if debt + amount > CREDIT_LIMIT:
		return "贷款余额将超过授信上限。"
	cash += amount
	debt += amount
	return ""


func repay(amount: int) -> String:
	amount = mini(amount, debt)
	if cash < amount + int(forecast().costs):
		return "还款后现金将不足以支付今天的开支。"
	cash -= amount
	debt -= amount
	return ""


func set_quiet(enabled: bool) -> String:
	if location > 0:
		return "静音限功率只适用于家中机房。"
	if market_locked():
		return "今天已有新订单派发，撤单或结算后可切换静音。"
	quiet = enabled
	return ""


func active_slots() -> int:
	return leased.count(true)


func rent_total() -> int:
	var rent := 0
	for slot in range(leased.size()):
		if leased[slot]:
			rent += int(HARDWARE[slot].rent)
	return rent


func lease(slot: int) -> String:
	if leased[slot]:
		return "这台设备已经租用。"
	if int(forecast().costs) + int(HARDWARE[slot].rent) > cash:
		return "现金不足以支付今天的租金和开支。"
	leased[slot] = true
	return ""


func release(slot: int) -> String:
	if not jobs[slot].is_empty():
		return "设备有已派发的任务，请先完成任务或取消派单。"
	leased[slot] = false
	installed[slot] = -1
	return ""


func set_model(slot: int, model: int) -> String:
	if not service_open(Service.SINGLE):
		return "交付 2 单算力租赁后开放模型部署。"
	if not leased[slot]:
		return "请先租用这台设备。"
	if not jobs[slot].is_empty():
		return "任务进行期间锁定模型。"
	if int(MODELS[model].vram) > int(HARDWARE[slot].vram):
		return "这台设备的显存不足以部署该模型。"
	installed[slot] = model
	return ""


func capacity(slot: int, service: int = Service.RENTAL) -> int:
	if not leased[slot]:
		return 0
	var multiplier := 5
	if service != Service.RENTAL:
		if installed[slot] < 0:
			return 0
		multiplier = int(MODELS[installed[slot]].speed)
	return floori(int(HARDWARE[slot].speed) * multiplier * (0.75 if quiet else 1.0))


func concurrency(slot: int) -> int:
	if not leased[slot] or installed[slot] < 0:
		return 0
	var limit := float(HARDWARE[slot].parallel) / int(MODELS[installed[slot]].parallel_cost)
	return floori(limit * (0.75 if quiet else 1.0))


func assigned_slot(order_id: String) -> int:
	for slot in range(jobs.size()):
		if not jobs[slot].is_empty() and jobs[slot].order.id == order_id:
			return slot
	return -1


func assignment_issue(slot: int, order: Dictionary) -> String:
	if order.is_empty():
		return "请先从左侧选择一张订单。"
	if not leased[slot]:
		return "请先租用这台设备。"
	if not jobs[slot].is_empty():
		return "这台设备已经有任务。"
	if assigned_slot(order.id) >= 0:
		return "这张订单已经派发。"
	var service := int(order.type)
	var throughput := capacity(slot, service)
	if not service_open(service):
		return "这项业务暂未开放。"
	if service != Service.RENTAL and installed[slot] < 0:
		return "请先在配置里部署模型。"
	var model := installed[slot]
	if service == Service.TRAINING:
		if model != int(order.requirement):
			return "此单指定 %s，请在配卡时选择该模型。" % MODELS[order.requirement].name
		if int(MODELS[model].vram) + TRAINING_VRAM > int(HARDWARE[slot].vram):
			return "微调还需 %d GB 显存，这台设备的显存不足。" % TRAINING_VRAM
		if int(order.work) > throughput * (MAX_DAY - day + 1):
			return "这台设备无法在经营期内完成微调。"
	else:
		if service != Service.RENTAL and int(MODELS[model].quality) < int(order.requirement):
			return "当前模型的质量低于订单要求。"
		if int(order.work) > throughput:
			return "这台设备的日吞吐不足，请换更快的卡或调整配置。"
		if int(order.parallel) > concurrency(slot):
			return "当前配置的峰值并发不足，请换卡或选用更轻量的模型。"
	return ""


func assign(slot: int, order: Dictionary) -> String:
	var issue := assignment_issue(slot, order)
	if not issue.is_empty():
		return issue
	jobs[slot] = {"order": order, "remaining": order.work, "started": false}
	return ""


func unassign(slot: int) -> String:
	if bool(jobs[slot].get("started", false)):
		return "这个微调任务已开始，设备会保留到交付。"
	jobs[slot] = {}
	return ""


func utilities() -> Dictionary:
	var kwh := 0.0
	var sound := pow(10.0, 32.0 / 10.0)
	for slot in range(leased.size()):
		if not leased[slot]:
			continue
		var hardware: Dictionary = HARDWARE[slot]
		var job := jobs[slot]
		var active_hours := 0.0
		if not job.is_empty():
			active_hours = 24.0 * minf(float(job.remaining) / capacity(slot, int(job.order.type)), 1.0)
		kwh += float(hardware.idle_kw) * (24.0 - active_hours) + float(hardware.load_kw) * active_hours
		var db := float(hardware.idle_db) if job.is_empty() else float(hardware.load_db)
		sound += pow(10.0, (db - (8.0 if quiet else 0.0)) / 10.0)
	kwh *= float(venue().scale) * (0.82 if quiet else 1.0)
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
	var costs := {"hardware": 0, "energy": 0, "site": 0, "ads": 0, "interest": 0}
	var use := utilities()
	if not finished:
		for slot in range(jobs.size()):
			var job := jobs[slot]
			if not job.is_empty() and int(job.remaining) <= capacity(slot, int(job.order.type)):
				revenue += int(job.order.reward)
				completed += 1
				if int(job.order.type) == Service.TRAINING:
					training += 1
		costs.hardware = rent_total()
		costs.energy = use.energy
		costs.site = venue().rent
		costs.ads = CAMPAIGNS[campaign].cost
		costs.interest = ceili(debt * INTEREST_RATE)
	var total := 0
	for cost in costs.values():
		total += int(cost)
	return {
		"revenue": revenue, "costs": total, "net": revenue - total, "completed": completed,
		"training": training, "hardware": costs.hardware, "energy": costs.energy,
		"site": costs.site, "ads": costs.ads, "interest": costs.interest,
		"noise": use.noise, "goodwill": use.goodwill, "kwh": use.kwh,
	}


func settle() -> Dictionary:
	if finished:
		return {}
	var report := forecast()
	report["day"] = day
	var results: Array[Dictionary] = []
	for slot in range(jobs.size()):
		var job := jobs[slot]
		if job.is_empty():
			continue
		job.remaining = maxi(0, int(job.remaining) - capacity(slot, int(job.order.type)))
		if int(job.remaining) == 0:
			results.append({"title": job.order.title, "text": "已交付", "paid": true})
			jobs[slot] = {}
		else:
			job.started = true
			var percent := roundi(100.0 * (int(job.order.work) - int(job.remaining)) / int(job.order.work))
			results.append({"title": job.order.title, "text": "微调 %d%%" % percent, "paid": false})
	report["results"] = results
	cash += int(report.net)
	delivered += int(report.completed)
	trained += int(report.training)
	neighbors = clampi(neighbors + int(report.goodwill), 0, 100)
	history.append(report)
	campaign = 0
	if location == 0 and neighbors <= EVICTION_THRESHOLD:
		end_reason = "evicted"
	elif cash < 0:
		end_reason = "insolvent"
	elif day == MAX_DAY:
		end_reason = "complete"
	finished = not end_reason.is_empty()
	if not finished:
		day += 1
	return report
