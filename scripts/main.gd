extends Control

const Business = preload("res://scripts/business.gd")
const HardwareMarket = preload("res://scripts/hardware_market.gd")
const ModelMarket = preload("res://scripts/model_market.gd")
const CompanyRules = preload("res://scripts/company_rules.gd")
const CampaignStory = preload("res://scripts/campaign_story.gd")
const DataCenterPark = preload("res://scripts/data_center_park.gd")
const YardView = preload("res://scripts/yard_view.gd")
const SaveStore = preload("res://scripts/save_store.gd")

const WHITE := Color("#fff6dc")
const INK := Color("#273d35")
const MUTED := Color("#526359")
const BORDER := Color("#b5b393")
const SOFT := Color("#f0e8cf")
const ORANGE := Color("#a7472f")
const ORANGE_SOFT := Color("#f6d9b6")
const GREEN := Color("#386747")
const GREEN_SOFT := Color("#d9e6be")
const BLUE := Color("#366178")
const BLUE_SOFT := Color("#dce9e5")
const VIOLET := Color("#655482")
const VIOLET_SOFT := Color("#e9dded")
const TYPE_NAMES := ["单人调用", "多人调用", "模型微调", "算力租赁"]
const TYPE_COLORS := [BLUE, ORANGE, VIOLET, GREEN]
const TYPE_BACKGROUNDS := [BLUE_SOFT, ORANGE_SOFT, VIOLET_SOFT, GREEN_SOFT]
const SLOT_COLORS := [BLUE, ORANGE, VIOLET]
const NAV := Color("#29463c")
const NAV_INK := Color("#f9efce")
const NAV_HOVER := Color("#466757")
const LIN_LAN := "林岚 · 工作室统筹"
const XU_ZHOU := "许舟 · 楼上邻居"
const ZHOU_HENG := "周衡 · 托管机房值班主管"
const CHAPTER_TITLES := ["第一章 · 家中起步", "第二章 · 扩大经营", "第三章 · 第一份长约", "第四章 · 自己的机房", "第五章 · 上市准备", "最终章 · 上市"]
const CHAPTER_NAMES := ["第一章", "第二章", "第三章", "第四章", "第五章", "最终章"]
const REVIEWER := "方棠 · 上市审核员"
const HARDWARE_CATEGORIES := {"": "全部", "gaming": "游戏卡", "workstation": "工作站卡", "compute": "计算卡"}

enum Tutorial { OFF, CABINET, DEVICE, ACQUISITION, ORDER, DISPATCH, ADVANCE }
enum HardwareTab { STOCK, USED, RENT, CATALOGUE }

var game := Business.new()
var selected: Dictionary = {}
var message := ""
var message_is_error := false
var screen: VBoxContainer
var modal: ColorRect
var dialog_dismissible := true
var save_failed := false
var intro_pending := false
var chapter_brief_pending := false
var tutorial_enabled := false
var yard_view: YardView
var focused_slot := 0
var normal_font: Font
var strong_font: Font
var gpu_textures: Dictionary[int, Texture2D] = {}


func _ready() -> void:
	if ResourceLoader.exists("res://assets/ui-font.otf"):
		normal_font = load("res://assets/ui-font.otf")
	else:
		var system_font := SystemFont.new()
		system_font.font_names = PackedStringArray(["Noto Sans CJK SC", "Microsoft YaHei", "PingFang SC"])
		normal_font = system_font
	var emphasized := FontVariation.new()
	emphasized.base_font = normal_font
	emphasized.variation_embolden = 0.55
	strong_font = emphasized
	render()
	show_title()


func render() -> void:
	if is_instance_valid(screen):
		remove_child(screen)
		screen.queue_free()
	screen = column(0)
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var scene := Control.new()
	scene.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen.add_child(scene)
	yard_view = YardView.new()
	scene.add_child(yard_view)
	yard_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	yard_view.rack_selected.connect(select_cabinet)
	yard_view.show_site(game, selected)
	yard_view.focus_device(focused_slot)

	var overlay := margin(20, 16, 20, 14)
	scene.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var overlay_column := column(0)
	overlay.add_child(overlay_column)
	add_hud(overlay_column)
	overlay_column.add_child(spacer(true))
	add_scene_notice(overlay_column)
	var step := tutorial_step()
	if step != Tutorial.OFF:
		add_tutorial_hint(overlay_column, step)
	ignore_mouse(overlay)

	add_toolbar(step)


func add_hud(overlay: VBoxContainer) -> void:
	var top := row(12)
	overlay.add_child(top)
	var location := hud_panel(top)
	location.add_child(glyph("brand", NAV, Color("#f6d48a"), 42))
	var place := column(1)
	location.add_child(place)
	place.add_child(words("算力工场", 23, INK, true))
	var caption: String = game.venue().name
	if game.location == Business.Site.HOME:
		caption += " · %d dBA" % game.utilities().noise
	else:
		caption += " · " + power_text(float(game.venue().power_mw))
	place.add_child(words(caption, 12, MUTED))

	top.add_child(spacer())
	var day_panel := hud_panel(top)
	var day_meter := column(4)
	day_panel.add_child(day_meter)
	var title: String = CHAPTER_TITLES[game.chapter() - 1]
	var calendar := "第 %02d 天" % game.day_of_month()
	if game.historical_calendar:
		calendar = ModelMarket.date_label(game.day)
	elif game.month() > Business.CHAPTER_COUNT:
		calendar = "第 %d 月 %02d 日" % [game.month(), game.day_of_month()]
	var day_label := words("%s  ·  %s" % [title, calendar], 17, INK, true)
	day_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	day_meter.add_child(day_label)
	var segments := row(3)
	day_meter.add_child(segments)
	for day_number in range(1, game.days_in_month() + 1):
		var tint := BORDER
		if day_number < game.day_of_month() or (game.finished or game.month_closed) and day_number == game.day_of_month():
			tint = GREEN
		elif day_number == game.day_of_month():
			tint = ORANGE
		var block := panel(tint, Color.TRANSPARENT, 1)
		block.custom_minimum_size = Vector2(5, 5)
		segments.add_child(block)

	top.add_child(spacer())
	var cash_panel := hud_panel(top)
	cash_panel.add_child(glyph("cash", GREEN, GREEN_SOFT, 42))
	var cash := column(1)
	cash.custom_minimum_size.x = 155
	cash_panel.add_child(cash)
	cash.add_child(words(money(game.cash), 23, INK, true))
	cash.add_child(words("机柜 %d / %d · %d 台在线" % [game.racks.size(), game.rack_limit(), game.active_slots()], 12, MUTED))


func hud_panel(parent: HBoxContainer) -> HBoxContainer:
	var surface := panel(WHITE, Color("#817d5c"), 4)
	var skin := surface_style(WHITE, Color("#817d5c"), 4)
	skin.shadow_color = Color("#34463899")
	skin.shadow_size = 3
	skin.shadow_offset = Vector2(0, 3)
	surface.add_theme_stylebox_override("panel", skin)
	surface.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	parent.add_child(surface)
	var inset := margin(9, 7, 12, 7)
	surface.add_child(inset)
	var contents := row(9)
	inset.add_child(contents)
	return contents


func add_scene_notice(overlay: VBoxContainer) -> void:
	var text := message
	var ink := ORANGE if message_is_error else INK
	if save_failed:
		text = "自动存档失败，请检查存储权限。当前进度仍可继续。"
		ink = ORANGE
	elif game.bankrupt():
		text = "公司已破产"
		ink = ORANGE
	elif not game.finished and not game.awaiting_next_month():
		var forecast := game.forecast()
		if game.location == Business.Site.HOME and game.neighbors + int(forecast.goodwill) <= Business.EVICTION_THRESHOLD:
			text = "今天运营结束后将触发驱逐。请减轻噪音或搬入机房。"
			ink = ORANGE
		elif bankruptcy_warning(forecast):
			text = "破产风险 · 预计月末现金不足，打开「账本」查看。"
			ink = ORANGE
		elif int(forecast.contract_penalty) > 0:
			text = "长约预计无法交付。可在「长约」设置备用 API。"
			ink = ORANGE
		elif text.is_empty() and game.racks.is_empty() and not tutorial_enabled:
			text = "点地面的 + 或底栏的机柜，购买第一台机柜"
		elif text.is_empty() and game.auto_dispatch and game.crew_orders_left() > 0:
			text = "运维将在今天结束前补派最多 %d 单" % game.crew_orders_left()
	if text.is_empty():
		return
	var notice := panel(WHITE, Color("#817d5c"), 4)
	notice.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	overlay.add_child(notice)
	var inset := margin(15, 7, 15, 7)
	notice.add_child(inset)
	inset.add_child(words(text, 14, ink, true))


func bankruptcy_warning(forecast: Dictionary) -> bool:
	return game.days_in_month() - game.day_of_month() < 5 and game.month_end_cash_forecast(game.monthly_bill(), forecast) <= 0


func tutorial_step() -> Tutorial:
	if not tutorial_enabled or intro_pending or game.finished or game.awaiting_next_month() or game.delivered > 0:
		return Tutorial.OFF
	if game.racks.is_empty():
		return Tutorial.CABINET
	if game.active_slots() == 0:
		return Tutorial.DEVICE
	for job in game.jobs:
		if not job.is_empty():
			return Tutorial.ADVANCE
	if not selected.is_empty() and not selected.get("trial", false):
		for slot in range(Business.HARDWARE.size()):
			if game.assignment_issue(slot, selected).is_empty():
				return Tutorial.DISPATCH
	for offer in game.orders():
		if not offer.get("trial", false):
			return Tutorial.ORDER
	return Tutorial.ACQUISITION


func add_tutorial_hint(overlay: VBoxContainer, step: Tutorial) -> void:
	var hints := [
		"", "点底栏的「机柜」，买下第一台机柜。",
		"打开「设备」里的显卡市场，选 A100 80GB，再点「先租用」。",
		"打开「获客」，选择「社区投放」让订单上架。",
		"打开「订单」，选一张设备能处理的算力租赁单。",
		"点亮起的机柜，再点「派单」。",
		"点「结束第 %d 天」，让机柜处理订单。" % game.day_of_month(),
	]
	var notice := panel(GREEN_SOFT, GREEN, 4)
	notice.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	overlay.add_child(notice)
	var inset := margin(12, 6, 13, 6)
	notice.add_child(inset)
	var line := row(9)
	inset.add_child(line)
	line.add_child(chip("新手引导 %d / 6" % step, NAV_INK, GREEN))
	line.add_child(words(hints[step], 14, INK, true))


func add_toolbar(step: Tutorial) -> void:
	var bar := panel(NAV, NAV_HOVER, 0)
	screen.add_child(bar)
	var inset := margin(20, 10, 20, 12)
	bar.add_child(inset)
	var buttons := row(9)
	inset.add_child(buttons)
	var orders := str(game.orders().size())
	var locked := game.finished or game.awaiting_next_month()
	add_toolbar_button(buttons, "订单 %s" % orders, "mail", show_orders, locked, step == Tutorial.ORDER)
	add_toolbar_button(buttons, "机柜", "rack", show_rack_shop, locked, step == Tutorial.CABINET)
	add_toolbar_button(buttons, "设备", "device", show_devices, game.awaiting_next_month(), step == Tutorial.DEVICE)
	add_toolbar_button(buttons, "获客", "trend", show_acquisition, locked, step == Tutorial.ACQUISITION)
	add_toolbar_button(buttons, "场地", "site", show_locations, locked)
	if game.contract_offered_in(game.month()):
		add_toolbar_button(buttons, "长约", "contract", show_long_contract)
	if game.chapter() >= Business.REVIEW_CHAPTER:
		add_toolbar_button(buttons, "股价" if game.listed() else "上市", "trend", show_listing)
	if game.historical_calendar:
		var arrivals := ModelMarket.recent(game.day, 1).size()
		add_toolbar_button(buttons, "模型 %d" % arrivals if arrivals > 0 else "模型", "trend", show_model_market)
	add_toolbar_button(buttons, "账本", "contract", show_ledger)
	add_toolbar_button(buttons, "菜单", "menu", show_menu)
	var next_label := "结束第 %d 天  →" % game.day_of_month()
	var next_action: Callable = close_day
	if game.finished:
		next_label = "查看破产结局  →" if game.bankrupt() else "查看本轮结果  →"
		next_action = show_results
	elif game.awaiting_next_month():
		if game.listed():
			next_label = "月末财务披露  →"
		elif game.month() >= game.listing_month():
			next_label = "月末发行审查  →"
		elif game.chapter_for_month(game.month() + 1) > game.chapter():
			next_label = "进入%s  →" % CHAPTER_NAMES[game.chapter()]
		else:
			next_label = "进入下个月  →"
		next_action = show_chapter_end
	elif game.last_of_month():
		next_label = "月末结算  →"
	var advance := action(next_label, "guide" if step == Tutorial.ADVANCE else "advance")
	advance.custom_minimum_size = Vector2(212, 58)
	advance.add_theme_font_size_override("font_size", 18)
	advance.pressed.connect(next_action)
	buttons.add_child(advance)


func add_toolbar_button(parent: HBoxContainer, title: String, symbol: String, callback: Callable, disabled := false, guided := false) -> void:
	var button := action("", "guide" if guided else "nav")
	button.custom_minimum_size.y = 58
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.accessibility_name = title
	button.disabled = disabled
	button.pressed.connect(callback)
	parent.add_child(button)
	var contents := row(7)
	contents.alignment = BoxContainer.ALIGNMENT_CENTER
	button.add_child(contents)
	contents.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ink := INK if guided else Color("#a4b6a7") if disabled else NAV_INK
	var icon_ink := Color("#f4d690") if not guided and not disabled else ink
	contents.add_child(glyph(symbol, icon_ink, Color.TRANSPARENT, 35))
	contents.add_child(words(title, 16, ink, true))
	ignore_mouse(contents)


func show_orders() -> void:
	var content := open_dialog("订单市场", 492)
	var available := game.orders()
	var order_scroll := ScrollContainer.new()
	order_scroll.custom_minimum_size.y = 164 if available.is_empty() else mini(402, available.size() * 129)
	order_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(order_scroll)
	var offers := column(10)
	offers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	order_scroll.add_child(offers)
	if game.finished:
		offers.add_child(words("本轮订单市场已关闭。", 14, MUTED))
	elif available.is_empty():
		var empty := panel(SOFT, BORDER, 10)
		offers.add_child(empty)
		var inset := margin(12, 13, 12, 13)
		empty.add_child(inset)
		var instructions := column(9)
		inset.add_child(instructions)
		instructions.add_child(glyph("mail", GREEN, GREEN_SOFT, 52))
		instructions.add_child(words("今天还没有客流", 16, INK, true))
		instructions.add_child(paragraph("投放广告、降价或开放免费试用。", 12))
		var marketing := action("选择获客策略", "primary")
		marketing.pressed.connect(show_acquisition)
		instructions.add_child(marketing)
	for order in available:
		add_order(offers, order)
	if not game.finished:
		var hint := "交付 %d 单 · " % game.delivered
		if not game.service_open(Business.Service.SINGLE):
			hint += "累计 2 单后开放模型调用"
		elif not game.service_open(Business.Service.MULTI):
			hint += "累计 4 单并入住机房后开放并发服务"
		elif not game.service_open(Business.Service.TRAINING):
			hint += "签约容量超过 1 GW 后开放微调"
		else:
			hint += "已完成 %d 个微调项目" % game.trained
		content.add_child(paragraph(hint, 11))


func add_order(parent: VBoxContainer, order: Dictionary) -> void:
	var kind := int(order.type)
	var trial: bool = order.get("trial", false)
	var api_assigned := game.api_assigned(order.id)
	var assigned := game.assigned_slot(order.id) >= 0 or api_assigned
	var active: bool = not selected.is_empty() and selected.id == order.id
	var card := action("", "plain")
	card.custom_minimum_size.y = 119
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var background := Color("#fff4eb") if active else Color("#fbfaf6")
	card.add_theme_stylebox_override("normal", surface_style(background, ORANGE if active else BORDER, 10))
	card.add_theme_stylebox_override("hover", surface_style(Color("#fff5ed"), ORANGE, 10))
	card.add_theme_stylebox_override("pressed", surface_style(ORANGE_SOFT, ORANGE, 10))
	var order_type: String = "免费试用" if trial else TYPE_NAMES[kind]
	card.accessibility_name = "%s，%s，%s" % [order.title, order_type, money(order.reward)]
	card.pressed.connect(pick_order.bind(order))
	parent.add_child(card)
	var spacing := margin(12, 12, 12, 12)
	card.add_child(spacing)
	spacing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var details := column(4)
	spacing.add_child(details)
	var tags := row(5)
	details.add_child(tags)
	tags.add_child(chip(order_type, TYPE_COLORS[kind], TYPE_BACKGROUNDS[kind]))
	if order.get("returning", false):
		tags.add_child(chip("老客户", GREEN, GREEN_SOFT))
	tags.add_child(spacer())
	tags.add_child(words("不收费" if trial else money(order.reward), 15, GREEN, true))
	details.add_child(words(order.title, 17, INK, true))
	var metadata := row(4)
	details.add_child(metadata)
	var criteria := "负载 %d  ·  质量 ≥ %d" % [order.work, order.requirement]
	if trial:
		criteria = "占用设备一天  ·  完成后积累口碑"
	elif kind == 2:
		criteria = "质量 ≥ %d  ·  %d 单位" % [int(order.requirement) + 1, order.work] if game.historical_calendar else "%s  ·  %d 单位" % [Business.MODELS[order.requirement].name, order.work]
	elif kind == 1:
		criteria += "  ·  并发 %d" % order.parallel
	elif kind == Business.Service.RENTAL:
		criteria = "独占设备一天  ·  最低吞吐 %d" % order.work
	metadata.add_child(words(criteria, 12, MUTED))
	if assigned:
		metadata.add_child(spacer())
		metadata.add_child(words("API 已排队" if api_assigned else "已派单", 11, GREEN, true))
	ignore_mouse(spacing)
	if game.eligible_for_api(order) and (api_assigned or not assigned and not ModelMarket.available_ids("api", game.day).is_empty()):
		var route_api := action("撤销 API 派单" if api_assigned else "使用 API 接单", "default")
		if api_assigned:
			route_api.pressed.connect(cancel_api_order.bind(order.id))
		else:
			route_api.pressed.connect(show_api_choices.bind(order))
		parent.add_child(route_api)


func add_scroll_list(parent: VBoxContainer, height: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = height
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var entries := column(5)
	entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(entries)
	return entries


func show_model_market() -> void:
	var content := open_dialog("模型发布时间轴", 598)
	var market := game.market_conditions()
	ledger_pair(content, "经营日期", ModelMarket.date_label(game.day), INK, true)
	ledger_pair(content, "调用订单报价 / 裸卡与微调报价", "−%d%% / +%d%%" % [market.api, market.weights], VIOLET)
	content.add_child(paragraph("API 在上线当天可用于接单。机柜部署采用季度目录，季度内开放的权重可入选下一批。"))
	var batch := action("本季可部署模型 · %d 款" % game.open_models().size(), "default")
	batch.pressed.connect(show_deployment_batch)
	content.add_child(batch)
	var partners := action("闭源 API 供应商", "default")
	partners.pressed.connect(show_api_providers)
	content.add_child(partners)
	var events := ModelMarket.recent(game.day, game.day)
	if events.is_empty():
		content.add_child(paragraph("本轮还没有新的发布记录。"))
	else:
		var entries := add_scroll_list(content, minf(270, events.size() * 26.0 + 8))
		for event in events:
			var channel := "API 上线" if event.channel == "api" else "权重开放"
			var name := paragraph("%s  ·  %s  ·  %s" % [event.date, channel, event.name], 13, GREEN if int(event.day) == game.day else INK)
			name.mouse_filter = Control.MOUSE_FILTER_PASS
			name.tooltip_text = event.source
			entries.add_child(name)
	if not ModelMarket.cutoff.is_empty() and game.day > ModelMarket.day_from_date(ModelMarket.cutoff):
		content.add_child(paragraph("已超过资料最后核对日 %s。已有 API 和季度目录仍可使用。" % ModelMarket.cutoff))
	if not game.finished and not game.month_closed:
		var advance := action("按当前运维计划推进最多 7 天", "default")
		advance.disabled = not game.auto_dispatch
		advance.pressed.connect(advance_operating_week)
		content.add_child(advance)
		content.add_child(paragraph("开启运维自动派单后可批量推进。遇到新发布、月结、长约交付风险或破产预警时暂停。", 12))


func show_deployment_batch() -> void:
	var content := open_dialog("本季可部署模型", 530)
	var next := ModelMarket.date_label(ModelMarket.quarter_start(game.day, 1))
	ledger_pair(content, "下次轮换", next, INK, true)
	content.add_child(paragraph("每季首日按已开放权重更新目录，优先补入近期模型。机柜里已经部署的模型可以继续使用。"))
	var models := game.open_models()
	var entries := add_scroll_list(content, minf(340, models.size() * 31.0 + 8))
	for id in models:
		var model := game.model_data(id)
		ledger_pair(entries, model.name, "%d GB · 质量 %d" % [model.vram, model.quality], INK)
	var history_button := action("返回发布时间轴", "default")
	history_button.pressed.connect(show_model_market)
	content.add_child(history_button)


func advance_operating_week() -> void:
	close_dialog()
	if not game.auto_dispatch:
		return
	var had_deliveries := game.delivered > 0
	var steps := 0
	var report := {}
	for index in range(7):
		var forecast := game.forecast()
		if int(forecast.contract_penalty) > 0 or bankruptcy_warning(forecast):
			break
		var next := game.settle()
		if next.is_empty():
			break
		report = next
		steps += 1
		if game.finished or game.month_closed or bool(report.get("facility_opened", false)) or not ModelMarket.recent(game.day, 1).is_empty() or not treasury_arrival_notice().is_empty() or not park_milestone_notice().is_empty():
			break
	if steps > 0:
		show_settlement(report, had_deliveries, steps)
	else:
		render()


func show_api_choices(order: Dictionary, backup := false) -> void:
	var content := open_dialog("长约备用 API" if backup else "选择订单 API", 530)
	if backup:
		content.add_child(paragraph("只有显卡当天算力不足时才调用备用 API，补足的算力按用量计费。"))
	else:
		content.add_child(paragraph("%s · 报价 %s · 负载 %d。API 交付无需占用显卡。" % [order.title, money(order.reward), order.work]))
		ledger_pair(content, "今日 API 派单", "%d / %d" % [game.api_orders.size(), Business.DAILY_API_LIMIT], INK)
	var choices := add_scroll_list(content, 294)
	for id in ModelMarket.available_ids("api", game.day):
		var model := game.model_data(id)
		var label := "%s · 质量 %d" % [model.name, model.api.tier]
		if backup:
			label += " · %s / 单位" % money(game.contract_api_unit_cost(id))
		else:
			label += " · 费用 %s" % money(game.api_cost(order, id))
		var discount := game.provider_discount(id)
		if discount > 0:
			label += " · 协议价（减 %d%%）" % discount
		var button := dialog_choice(choices, label, id == game.contract_backup and backup)
		if backup:
			button.pressed.connect(apply_contract_backup.bind(id))
		else:
			var issue := game.api_order_issue(order, id)
			button.disabled = not issue.is_empty()
			button.tooltip_text = issue
			button.pressed.connect(apply_api_order.bind(order, id))
	if backup and game.contract_backup >= 0:
		var clear := action("关闭备用 API", "default")
		clear.pressed.connect(apply_contract_backup.bind(-1))
		content.add_child(clear)


func apply_api_order(order: Dictionary, model: int) -> void:
	var issue := game.assign_api(order, model)
	close_dialog()
	update_status(issue, "已交给 %s API，日末交付。" % game.model_data(model).name)
	if issue.is_empty():
		show_orders()


func cancel_api_order(order_id: String) -> void:
	update_status(game.unassign_api(order_id), "已撤销 API 派单。")
	show_orders()


func apply_contract_backup(model: int) -> void:
	update_status(game.set_contract_backup(model), "长约备用 API 已更新。")
	show_long_contract()


func show_devices() -> void:
	var content := open_dialog("设备", 650)
	if game.active_slots() == 0:
		content.add_child(paragraph("租用或购买显卡后，可以在这里管理设备。"))
	for slot in range(Business.HARDWARE.size()):
		if game.device_active(slot):
			add_hardware_row(content, slot)
	if not game.finished:
		var market := action("显卡市场", "primary")
		market.pressed.connect(show_hardware_market)
		content.add_child(market)


func show_device(slot: int) -> void:
	focused_slot = slot
	yard_view.focus_device(slot)
	var content := open_dialog("机柜设备", 650)
	add_hardware_row(content, slot)
	if not selected.is_empty():
		var issue := game.assignment_issue(slot, selected)
		if issue.is_empty():
			content.add_child(paragraph("待派订单 · %s" % selected.title))
		elif game.assigned_slot(selected.id) < 0:
			content.add_child(paragraph(issue, 12, ORANGE))


func select_cabinet(rack: int) -> void:
	if game.awaiting_next_month():
		show_chapter_end()
		return
	if rack < game.racks.size() and game.racks[rack] >= 0:
		show_device(game.racks[rack])
	elif not game.finished:
		if rack >= game.racks.size():
			show_rack_shop()
		else:
			show_hardware_market()


func show_rack_shop() -> void:
	var content := open_dialog("购买机柜", 438)
	content.add_child(paragraph("每台机柜可放一张计算卡，退租或卖卡后可继续使用。"))
	ledger_pair(content, "机柜数量", "%d / %d" % [game.racks.size(), game.rack_limit()], INK)
	ledger_pair(content, "机柜价格", money(Business.RACK_PRICE), INK, true)
	var issue := game.rack_purchase_issue()
	if not issue.is_empty():
		content.add_child(paragraph(issue, 12, ORANGE))
	var buy := action("确认购买", "primary")
	buy.disabled = not issue.is_empty()
	buy.pressed.connect(buy_cabinet)
	content.add_child(buy)


func buy_cabinet() -> void:
	var issue := game.purchase_rack()
	close_dialog()
	update_status(issue, "已购买机柜，可租用或采购计算卡。")


func add_hardware_row(parent: VBoxContainer, slot: int) -> void:
	var hardware: Dictionary = Business.HARDWARE[slot]
	var online := game.device_active(slot)
	var model := game.installed[slot]
	var job := game.jobs[slot]
	var stripe: Color = SLOT_COLORS[slot % SLOT_COLORS.size()]
	var shell := panel(SOFT, BORDER, 4)
	shell.custom_minimum_size.y = 67
	parent.add_child(shell)
	var inset := margin(9, 5, 9, 5)
	shell.add_child(inset)
	var details := row(9)
	inset.add_child(details)
	details.add_child(gpu_preview(slot, Vector2(80, 52)))
	var identity := column(2)
	identity.custom_minimum_size.x = 116
	identity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.add_child(identity)
	identity.add_child(words(hardware.name, 14, INK, true))
	var contract := "%s / 天" % money(hardware.rent) if int(hardware.rent) > 0 else "购价 %s" % money(hardware.price)
	if game.owned[slot]:
		contract = "自有 · 维护 %s / 天" % money(game.device_maintenance(slot))
		if game.historical_calendar:
			contract = "成色 %.1f%% · 维护 %s / 天" % [game.used_hardware.condition(slot) / 10.0, money(game.device_maintenance(slot))]
	identity.add_child(words("%d GB · %s" % [hardware.vram, contract], 10, MUTED))

	var state := column(2)
	state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	state.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.add_child(state)
	if game.reserved_for_long_contract(slot):
		state.add_child(words("长约专用", 12, VIOLET, true))
		state.add_child(words("%s · 利用率 %d%%" % [Business.LONG_CONTRACT_CLIENT, roundi(100.0 * game.device_utilization(slot))], 11, MUTED))
		var details_button := action("查看长约", "default")
		details_button.pressed.connect(show_long_contract)
		details.add_child(details_button)
		return
	if online:
		var label: String = game.model_data(model).name if model >= 0 else "算力租赁 · 裸卡"
		state.add_child(words(label, 12, stripe, true))
		if job.is_empty():
			if model >= 0:
				var used := int(game.model_data(model).vram)
				state.add_child(words("显存 %d / %d GB · 模型吞吐 %d · 并发 %d" % [
					used, hardware.vram, game.capacity(slot, Business.Service.SINGLE), game.concurrency(slot)
				], 10, MUTED))
			else:
				state.add_child(words("裸卡吞吐 %d · 可出租算力" % game.capacity(slot), 10, MUTED))
		else:
			var total := int(job.order.work)
			var completed := total - int(job.remaining)
			var days_left := ceili(float(job.remaining) / game.capacity(slot, int(job.order.type)))
			var progress := ProgressBar.new()
			progress.show_percentage = false
			progress.custom_minimum_size.y = 3
			progress.max_value = total
			progress.value = completed
			progress.add_theme_stylebox_override("background", surface_style(BORDER, Color.TRANSPARENT, 2))
			progress.add_theme_stylebox_override("fill", surface_style(stripe, Color.TRANSPARENT, 2))
			state.add_child(progress)
			var text := "已排队 · 预计 %d 天" % days_left
			if bool(job.started):
				text = "微调 %d%% · 剩 %d 天" % [roundi(100.0 * completed / total), days_left]
			state.add_child(words("%s · 利用率 %d%% · %s" % [text, roundi(100.0 * game.device_utilization(slot)), job.order.title], 10, MUTED))
	else:
		var availability := "待租用" if int(hardware.rent) > 0 else "限购买"
		if int(hardware.rent) == 0 and game.location < game.purchase_site(slot):
			availability = "%s解锁" % Business.LOCATIONS[game.purchase_site(slot)].name
		state.add_child(words("%s · 满载 %d dBA" % [availability, hardware.load_db], 11, MUTED))
	if game.finished:
		return
	if not online:
		var for_rent := int(hardware.rent) > 0
		var rack_issue := game.device_rack_issue()
		var need_rack := not rack_issue.is_empty()
		var buy_rack := for_rent and need_rack and game.racks.size() < game.rack_limit()
		var lease_button := action("购买机柜" if buy_rack else "租用" if for_rent else "查看", "default")
		lease_button.custom_minimum_size.x = 67
		if buy_rack:
			lease_button.pressed.connect(show_rack_shop)
		elif for_rent:
			lease_button.pressed.connect(lease_hardware.bind(slot))
			lease_button.disabled = need_rack
			if need_rack:
				state.add_child(paragraph(rack_issue, 11, ORANGE))
		else:
			lease_button.pressed.connect(show_trade.bind(slot))
		details.add_child(lease_button)
	else:
		var setup := action("配置", "default")
		setup.custom_minimum_size.x = 48
		setup.pressed.connect(show_configuration.bind(slot))
		details.add_child(setup)
		if job.is_empty():
			var compatible := game.assignment_issue(slot, selected).is_empty()
			var dispatch := action("派单", "primary" if compatible else "soft")
			dispatch.custom_minimum_size.x = 57
			dispatch.pressed.connect(dispatch_order.bind(slot))
			details.add_child(dispatch)
		elif not bool(job.started):
			var cancel := action("撤单", "soft")
			cancel.custom_minimum_size.x = 57
			cancel.pressed.connect(cancel_order.bind(slot))
			details.add_child(cancel)


func show_ledger() -> void:
	var content := open_dialog("账本", 490)
	var bill := game.monthly_bill()
	var closed := game.finished or game.month_closed
	var today := game.forecast() if not closed else {}
	content.add_child(words("月末账单" if closed else "今日预估", 15, INK, true))
	add_bill_rows(content, bill if closed else today)
	if closed:
		add_loan_payment_rows(content, game.settled_loan_payment(game.month()))
		content.add_child(words("已统一结算" if game.month_closed else "经营提前结束 · 账单未结算", 12, MUTED))
	else:
		ledger_pair(content, "本月已累计净额", signed_money(bill.net), delta_color(bill.net), true)
		if game.lending.operating_funds > 0:
			ledger_pair(content, "周转专户余额", money(game.lending.operating_funds), GREEN)
		var principal := game.principal_due()
		if principal > 0:
			ledger_pair(content, "月末应还本金", money(principal), ORANGE)
		var closing_cash := game.month_end_cash_forecast(bill, today)
		ledger_pair(content, "预计月末现金", money(closing_cash), ORANGE if closing_cash <= 0 else GREEN, true)
		content.add_child(paragraph("含已记账收支和今日安排，其余日期按目前固定开支估算。余额为零或负数将触发破产。", 12, MUTED))
	var links := row(6)
	content.add_child(links)
	var history := action("账单记录", "default")
	history.pressed.connect(show_history)
	links.add_child(history)
	if game.historical_calendar and game.chapter() >= 4:
		var accounting := action("会计与应收款", "default")
		accounting.pressed.connect(show_accounting)
		links.add_child(accounting)
		var treasury := action("公司资金管理", "default")
		treasury.pressed.connect(show_treasury)
		links.add_child(treasury)


func show_menu() -> void:
	var content := open_dialog("菜单", 468)
	ledger_pair(content, "净资产", money(game.net_worth()), INK)
	ledger_pair(content, "知名度 · 公众好感", "%d · %d" % [game.awareness, game.public_favor], INK)
	if game.location == Business.Site.HOME:
		ledger_pair(content, "邻里好感", "%d / 100" % game.neighbors, INK)
	else:
		ledger_pair(content, "合同交付", str(game.delivered), INK)
	if not game.finished and not game.awaiting_next_month():
		if game.location == Business.Site.HOME:
			var quiet := action("关闭静音" if game.quiet else "开启静音", "default")
			quiet.tooltip_text = "降噪 8 dBA，吞吐和并发下降 25%。"
			quiet.pressed.connect(toggle_quiet)
			content.add_child(quiet)
		elif game.location >= Business.Site.PARK:
			var expansion := action("机房招租" if game.location == Business.Site.OWNED else "园区扩张", "default")
			expansion.pressed.connect(show_campus)
			content.add_child(expansion)
		var team := action("运维团队", "default")
		team.pressed.connect(show_team)
		content.add_child(team)
		var bank := action("银行贷款", "default")
		bank.pressed.connect(show_bank)
		content.add_child(bank)
	var help := action("玩法说明", "default")
	help.pressed.connect(show_help)
	content.add_child(help)
	var story := action("故事回顾", "default")
	story.pressed.connect(show_story_recap)
	content.add_child(story)
	if tutorial_enabled:
		var skip := action("跳过新手引导", "plain")
		skip.pressed.connect(finish_intro.bind(false))
		content.add_child(skip)
	var storage := row(7)
	content.add_child(storage)
	var save := action("手动存档", "default")
	save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save.pressed.connect(show_save_slots.bind(true))
	storage.add_child(save)
	var load := action("读档", "default")
	load.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load.pressed.connect(show_save_slots.bind(false))
	storage.add_child(load)
	var title := action("返回标题", "default")
	title.pressed.connect(return_to_title)
	content.add_child(title)
	var reset := action("重新开始", "soft")
	reset.pressed.connect(show_reset)
	content.add_child(reset)


func add_bill_rows(ledger: VBoxContainer, bill: Dictionary) -> void:
	var contract_income := int(bill.long_contract_income)
	ledger_pair(ledger, "订单收入", money(int(bill.revenue) - int(bill.facility_income) - contract_income - int(bill.center_income)), GREEN)
	if contract_income > 0:
		ledger_pair(ledger, "长约收入", money(contract_income), GREEN)
	if int(bill.facility_income) > 0:
		ledger_pair(ledger, "分区租金收入", money(bill.facility_income), GREEN)
	if int(bill.center_income) > 0:
		ledger_pair(ledger, "算力中心批发收入", money(bill.center_income), GREEN)
	for line in [
		["显卡租金与维护" if int(bill.maintenance) > 0 else "计算卡租金", int(bill.hardware) + int(bill.maintenance)],
		["电费 · %d kWh" % bill.kwh, bill.energy],
		["场地费用", bill.site],
		["广告投放", bill.ads],
		["固定运营费", bill.overhead],
	]:
		var expense := int(line[1])
		ledger_pair(ledger, line[0], signed_money(-expense), ORANGE if expense else MUTED)
	if int(bill.boost) > 0:
		ledger_pair(ledger, "水军投放", signed_money(-int(bill.boost)), ORANGE)
	if int(bill.wages) > 0:
		ledger_pair(ledger, "运维薪资", signed_money(-int(bill.wages)), ORANGE)
	if int(bill.review_fee) > 0:
		ledger_pair(ledger, "上市审阅费", signed_money(-int(bill.review_fee)), ORANGE)
	if int(bill.api_cost) > 0:
		ledger_pair(ledger, "API 服务费", signed_money(-int(bill.api_cost)), ORANGE)
	if int(bill.contract_penalty) > 0:
		ledger_pair(ledger, "长约违约扣款", signed_money(-int(bill.contract_penalty)), ORANGE)
	if int(bill.park_prelease_penalty) > 0:
		ledger_pair(ledger, "园区预租逾期扣款", signed_money(-int(bill.park_prelease_penalty)), ORANGE)
	for expense in [["算力中心运营费", bill.center_cost], ["会计薪资", bill.accountant_wages], ["应收款保理费", bill.factoring_fee], ["供应商谈判费", bill.partner_fee]]:
		if int(expense[1]) > 0:
			ledger_pair(ledger, expense[0], signed_money(-int(expense[1])), ORANGE)
	var legacy_interest := int(bill.interest) - int(bill.working_interest) - int(bill.construction_interest)
	for line in [["流动资金贷利息", bill.working_interest], ["建设贷利息", bill.construction_interest], ["原贷款利息", legacy_interest]]:
		if int(line[1]) > 0:
			ledger_pair(ledger, line[0], signed_money(-int(line[1])), ORANGE)
	ledger.add_child(horizontal_rule())
	ledger_pair(ledger, "净额", signed_money(bill.net), delta_color(bill.net), true)


func add_loan_payment_rows(content: VBoxContainer, payment: Dictionary) -> void:
	if payment.is_empty():
		return
	if payment.has("working"):
		for line in [["流动资金贷还本", payment.working], ["建设贷还本", payment.construction], ["原贷款还本", payment.legacy]]:
			var item: Dictionary = line[1]
			if item.due > 0:
				ledger_pair(content, line[0], "%s / 应还 %s" % [money(item.paid), money(item.due)], ORANGE if item.paid < item.due else INK)
		var from_account := int(payment.working.from_account)
		if from_account > 0:
			ledger_pair(content, "其中周转专户归还本金", money(from_account), MUTED)
		return
	ledger_pair(content, "月末应还本金", money(payment.due), INK)
	ledger_pair(content, "月末已还本金", money(payment.paid), ORANGE if payment.paid < payment.due else INK)


func pick_order(order: Dictionary) -> void:
	close_dialog()
	selected = order
	var slot := game.assigned_slot(order.id)
	if slot < 0:
		message = "已选 %s · 点机柜派单" % order.title
	else:
		focused_slot = slot
		message = "订单已派给 %s。" % Business.HARDWARE[slot].name
	message_is_error = false
	autosave()
	render()


func lease_hardware(slot: int) -> void:
	var issue := game.lease(slot)
	close_dialog()
	if issue.is_empty():
		focused_slot = slot
	update_status(issue, "已租用 %s，可以派发租赁订单。" % Business.HARDWARE[slot].name)


func toggle_quiet() -> void:
	var enabled := not game.quiet
	var issue := game.set_quiet(enabled)
	close_dialog()
	update_status(issue, "静音已开启，吞吐下降 25%。" if enabled else "静音已关闭，设备恢复全速。")


func dispatch_order(slot: int) -> void:
	var issue := game.assign(slot, selected)
	close_dialog()
	update_status(issue, "已派给 %s，今天结束时处理。" % Business.HARDWARE[slot].name)


func cancel_order(slot: int) -> void:
	close_dialog()
	update_status(game.unassign(slot), "派单已取消，可以重新分配。")


func update_status(issue: String, success: String) -> void:
	message_is_error = not issue.is_empty()
	message = issue if message_is_error else success
	if issue.is_empty():
		autosave()
	render()


func close_day() -> void:
	var had_deliveries := game.delivered > 0
	var report := game.settle()
	if report.is_empty():
		return
	show_settlement(report, had_deliveries)


func show_settlement(report: Dictionary, had_deliveries: bool, days := 1) -> void:
	selected = {}
	message_is_error = int(report.net) < 0
	var calendar := ModelMarket.date_label(int(report.day)) if game.historical_calendar else "第 %d 天" % ((int(report.day) - 1) % Business.DAYS_PER_MONTH + 1)
	message = "%s · %d 单交付 · 已记账" % [calendar, report.completed]
	if days > 1:
		message = "已推进 %d 天 · " % days + message
	if report.has("month_bill"):
		message = "月末已结算 · %s" % signed_money(report.month_bill.net)
		message_is_error = int(report.month_bill.net) < 0
		if report.has("loan_payment"):
			message += " · 已还本金 %s" % money(report.loan_payment.paid)
	if int(report.trials) > 0:
		message += " · 试用完成"
	if int(report.crew_orders) > 0:
		message += " · 运维代派 %d 单" % report.crew_orders
	if int(report.contract_penalty) > 0:
		message += " · 长约当日失约"
		message_is_error = true
	if game.long_contract_signed_day > 0 and int(report.day) == game.long_contract_signed_day + Business.LONG_CONTRACT_DAYS - 1:
		message += " · 长约到期"
	if game.review_ready() and int(report.day) == game.review_started_on + Business.REVIEW_DAYS - 1:
		message += " · 上市审阅完成"
	if report.get("facility_opened", false):
		message = "自建机房已投运。可签分区租约，也可保留全量自营吞吐。"
		message_is_error = false
	if game.day > int(report.day):
		message += treasury_arrival_notice() + park_milestone_notice()
	var first_delivery := not had_deliveries and game.delivered > 0
	if first_delivery:
		tutorial_enabled = false
	autosave()
	render()
	if game.finished:
		show_results()
	elif game.awaiting_next_month():
		show_chapter_end()
	elif first_delivery:
		show_first_delivery(report.results)


func show_first_delivery(results: Array) -> void:
	var content := open_dialog("首单已交付", 512)
	for result in results:
		if result.text == "已交付":
			content.add_child(words("客户：%s" % result.title, 15, INK, true))
			break
	story_line(content, LIN_LAN, "把这张交付单留着，尤其是交付时间。下次有人差一晚的算力，我就把你的联系方式给他。")
	content.add_child(paragraph("客户的费用已经记入账本。订单每天交付，收入和经营开支在月末统一收付。"))
	var ledger := action("查看账本", "default")
	ledger.pressed.connect(show_ledger)
	content.add_child(ledger)
	var onward := action("继续经营", "primary")
	onward.pressed.connect(close_dialog)
	content.add_child(onward)


func show_chapter_end() -> void:
	if game.listed():
		show_public_company()
		return
	if game.month() >= game.listing_month():
		show_listing()
		return
	if game.chapter_for_month(game.month() + 1) == game.chapter():
		var content := open_dialog("月末结算", 480)
		var bill := game.monthly_bill()
		ledger_pair(content, "本月经营净额", signed_money(bill.net), delta_color(bill.net), true)
		ledger_pair(content, "结算后现金", money(game.cash), INK, true)
		var next := action("进入下个月", "primary")
		next.pressed.connect(begin_next_month)
		content.add_child(next)
		var ledger := action("查看本月账单", "plain")
		ledger.pressed.connect(show_history)
		content.add_child(ledger)
		return
	if game.chapter() >= 3:
		show_later_month_end()
		return
	if game.chapter() == 2:
		show_second_month_end()
		return
	var content := open_dialog("第一章完成 · 月末结算", 540)
	var bill := game.monthly_bill()
	ledger_pair(content, "本月经营净额", signed_money(bill.net), delta_color(bill.net), true)
	ledger_pair(content, "结算后现金", money(game.cash), INK, true)
	ledger_pair(content, "累计交付 · 客户", "%d 单 · %d 位" % [game.delivered, game.customers.size()], INK)
	story_line(content, LIN_LAN, "账本有了。下个月有些客户还会回来，你得决定给他们留多少机位，也得给自己留够付账的钱。")
	content.add_child(paragraph("现金、贷款、设备和客户会带入第二章。搬迁时机柜和显卡一起搬走。"))
	var stay := action("留在家里，开始第二章", "default")
	stay.custom_minimum_size.y = 45
	stay.pressed.connect(begin_second_chapter.bind(false))
	content.add_child(stay)
	content.add_child(paragraph("免场租 · 仍限两台机柜 · 噪音会影响邻里好感", 12))
	var shared: Dictionary = Business.LOCATIONS[Business.Site.SHARED]
	var moving := action("搬入托管机房，开始第二章", "primary")
	moving.custom_minimum_size.y = 45
	var issue := game.move_at_month_end_issue()
	moving.disabled = not issue.is_empty()
	moving.pressed.connect(begin_second_chapter.bind(true))
	content.add_child(moving)
	content.add_child(paragraph("签约费 %s · 场租 %s / 天 · 最多可放 %d 台机柜" % [
		money(shared.signing_fee), money(shared.rent), Business.HOSTED_RACK_LIMIT
	], 12))
	if not issue.is_empty():
		content.add_child(paragraph(issue, 12, ORANGE))
	var ledger := action("查看本月账单", "plain")
	ledger.pressed.connect(show_history)
	content.add_child(ledger)


func begin_second_chapter(move_to_shared: bool) -> void:
	var issue := game.advance_month(move_to_shared)
	if issue.is_empty():
		chapter_brief_pending = true
	close_dialog()
	update_status(issue, "已搬入托管机房，第二章开始。" if move_to_shared else "继续在家经营，第二章开始。")
	if not issue.is_empty():
		show_chapter_end()
	else:
		show_second_chapter_brief()


func show_second_chapter_brief() -> void:
	var home := game.location == Business.Site.HOME
	var content := open_dialog("第二章 · %s" % ("把两台用好" if home else "第一次扩容"), 528, false)
	add_chapter_recap(content, 1)
	if home:
		story_line(content, XU_ZHOU, CampaignStory.scenes.chapter_two.home_scene)
		content.add_child(paragraph("留在家里省下场租，两台机柜要优先留给回报合适的单子。静音能缓解投诉，吞吐也会下降。"))
	else:
		story_line(content, ZHOU_HENG, CampaignStory.scenes.chapter_two.hosted_scene)
		content.add_child(paragraph("托管场地最多可放六台机柜。符合条件后可以接并发订单，场租和电费会一起记入账本。"))
	var onward := action("开始第二章", "primary")
	onward.pressed.connect(finish_chapter_brief)
	content.add_child(onward)
	onward.grab_focus()


func show_second_month_end() -> void:
	var content := open_dialog("第二章完成 · 月末结算", 540)
	var bill := game.monthly_bill()
	ledger_pair(content, "本月经营净额", signed_money(bill.net), delta_color(bill.net), true)
	ledger_pair(content, "结算后现金", money(game.cash), INK, true)
	ledger_pair(content, "累计交付 · 客户", "%d 单 · %d 位" % [game.delivered, game.customers.size()], INK)
	var result := "这个月赚到了钱。你现在接大单，我也敢替你引荐。" if int(bill.net) > 0 else "账面还有现金，这个月却亏了。下个月每张卡能赚多少，得算清楚。"
	story_line(content, LIN_LAN, result + " 几家制作团队凑了一份算力长约，要不要见一见？")
	var onward := action("进入第三章", "primary")
	onward.pressed.connect(begin_next_month)
	content.add_child(onward)
	var ledger := action("查看本月账单", "plain")
	ledger.pressed.connect(show_history)
	content.add_child(ledger)


func begin_next_month() -> void:
	var previous_chapter := game.chapter()
	var previous_quarter := ModelMarket.quarter_start(game.day)
	var issue := game.advance_month(false)
	if issue.is_empty():
		chapter_brief_pending = game.chapter() > previous_chapter
	close_dialog()
	var status := "第 %d 个月开始。场地、设备和客户已带入本月。" % game.month()
	if game.historical_calendar and ModelMarket.quarter_start(game.day) != previous_quarter:
		status = "新季度 · 模型目录与显卡现货已换批，二手报价已更新。"
	if issue.is_empty():
		status += treasury_arrival_notice() + park_milestone_notice()
	update_status(issue, status)
	if not issue.is_empty():
		show_chapter_end()
	elif chapter_brief_pending:
		show_chapter_brief()


func show_chapter_brief() -> void:
	match game.chapter():
		2: show_second_chapter_brief()
		3: show_third_chapter_brief()
		_: show_later_chapter_brief()


func treasury_arrival_notice() -> String:
	var flows := game.treasury.cash_flows(game.day, game.day)
	var notice := ""
	if int(flows.dividends_paid) > 0:
		notice += " · 股息已派发"
	if int(flows.deposit_principal_returned) > 0:
		notice += " · 存款本金已到账"
	return notice


func park_milestone_notice() -> String:
	for park in game.parks.values():
		if park.site_id.is_empty():
			continue
		for phase in range(park.phases.size()):
			var project: Dictionary = park.phases[phase]
			var title: String = park.project_label(phase)
			for milestone in [["test_on", "可以验收"], ["grid_on", "已送电"], ["civil_on", "土建完工"], ["equipment_on", "设备到货"], ["review_on", "节能审查完成"]]:
				if project[milestone[0]] == game.day:
					return " · " + title + milestone[1]
			var deadline: int = park.prelease_deadline(project)
			if deadline > 0 and deadline == game.day and int(project.opened_on) == 0:
				return " · " + title + "预租今日到交付期限"
	return ""


func show_third_chapter_brief() -> void:
	var content := open_dialog(CHAPTER_TITLES[2], 552, false)
	add_chapter_recap(content, 2)
	story_line(content, LIN_LAN, CampaignStory.scenes.chapter_three.scene)
	content.add_child(paragraph("长约每天 %s，连续占用一张卡 %d 天，费用月末统一结算。你也可以保留所有机位接散单。" % [
		money(Business.LONG_CONTRACT_RATE), Business.LONG_CONTRACT_DAYS
	]))
	var choices := row(8)
	content.add_child(choices)
	var offer := action("查看长约", "primary")
	offer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	offer.pressed.connect(func() -> void:
		finish_chapter_brief()
		show_long_contract()
	)
	choices.add_child(offer)
	var spot := action("先接散单", "default")
	spot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spot.pressed.connect(finish_chapter_brief)
	choices.add_child(spot)
	offer.grab_focus()


func show_long_contract() -> void:
	var content := open_dialog("算力长约 · " + Business.LONG_CONTRACT_CLIENT, 530)
	ledger_pair(content, "合同总额 · 月末结算", money(Business.LONG_CONTRACT_RATE * Business.LONG_CONTRACT_DAYS), GREEN, true)
	ledger_pair(content, "期限 · 日费", "%d 天 · %s / 天" % [Business.LONG_CONTRACT_DAYS, money(Business.LONG_CONTRACT_RATE)], INK)
	if game.contract_signed_this_month():
		var bill := game.monthly_bill()
		var income := int(bill.long_contract_income)
		@warning_ignore("integer_division")
		var days := income / Business.LONG_CONTRACT_RATE
		@warning_ignore("integer_division")
		var missed := int(bill.contract_penalty) / Business.LONG_CONTRACT_PENALTY
		var device: String = Business.HARDWARE[game.long_contract_slot].name
		ledger_pair(content, "签约设备", device, VIOLET)
		ledger_pair(content, "已履行", "%d / %d 天" % [days, Business.LONG_CONTRACT_DAYS], INK)
		if missed > 0:
			ledger_pair(content, "已失约", "%d 天" % missed, ORANGE)
		ledger_pair(content, "已结算收入" if game.month_closed else "本月已记账", money(income), GREEN)
		if game.long_contract_active():
			if game.historical_calendar:
				ledger_pair(content, "今日需求 / 显卡吞吐", "%d / %d" % [game.contract_work(), game.capacity(game.long_contract_slot)], INK)
				var risk := game.contract_outlook()
				if int(risk.shortage) > 0:
					if bool(risk.covered):
						content.add_child(paragraph("今天还差 %d 单位，将用备用 API 补足，预计费用 %s。" % [risk.shortage, money(risk.cost)], 13, ORANGE))
					else:
						content.add_child(paragraph("今天还差 %d 单位。若失约，当日没有合同收入，并在月末扣款 %s。" % [risk.shortage, money(Business.LONG_CONTRACT_PENALTY)], 13, ORANGE))
				var backup := action("备用 API · " + String(game.model_data(game.contract_backup).get("name", "未设置")), "default")
				backup.pressed.connect(show_api_choices.bind({}, true))
				backup.disabled = ModelMarket.available_ids("api", game.day).is_empty()
				content.add_child(backup)
			else:
				content.add_child(paragraph("设备履约中。其他设备仍可接散单。"))
		elif days + missed == Business.LONG_CONTRACT_DAYS:
			var completed := "长约已履行完毕。"
			if missed > 0:
				completed = "长约已到期。"
			if not game.finished:
				completed += "设备可重新接单。"
			content.add_child(paragraph(completed))
		else:
			content.add_child(paragraph("本轮经营提前结束，合同未履行完毕。"))
		return
	var issue := game.long_contract_offer_issue()
	if not issue.is_empty():
		content.add_child(paragraph("本月未签约。", 13, MUTED))
		content.add_child(paragraph(issue, 13, ORANGE))
		return
	content.add_child(paragraph("请在本月第 %d 天结束前，选一张空闲显卡签约。履约期间，该卡不能接散单、重新配置或交易。" % [
		game.contract_last_sign_day() - game.first_day_of_month(game.month()) + 1
	]))
	if game.historical_calendar:
		content.add_child(paragraph("新模型发布时，客户可能提高每日需求，日费保持签约价。可以留出吞吐余量，或另外购买备用 API。"))
	if game.active_slots() == 0:
		content.add_child(paragraph("需要先租用或购买一张显卡。", 12, ORANGE))
		var hardware := action("管理设备", "default")
		hardware.pressed.connect(show_devices)
		content.add_child(hardware)
	for slot in game.racks:
		if slot < 0:
			continue
		var reason := game.long_contract_slot_issue(slot)
		var label: String = Business.HARDWARE[slot].name
		var choice := action("使用 " + label if reason.is_empty() else "%s · %s" % [label, reason], "default")
		choice.disabled = not reason.is_empty()
		choice.pressed.connect(confirm_long_contract.bind(slot))
		content.add_child(choice)


func confirm_long_contract(slot: int) -> void:
	var content := open_dialog("确认签署长约", 465)
	var device: String = Business.HARDWARE[slot].name
	content.add_child(paragraph("%s 将从今天起专供青禾制作联盟 %d 天，期满自动恢复接单。" % [device, Business.LONG_CONTRACT_DAYS]))
	var confirm := action("签署长约", "primary")
	confirm.pressed.connect(apply_long_contract.bind(slot))
	content.add_child(confirm)
	var back := action("返回长约", "plain")
	back.pressed.connect(show_long_contract)
	content.add_child(back)


func apply_long_contract(slot: int) -> void:
	var issue := game.sign_long_contract(slot)
	if issue.is_empty():
		focused_slot = slot
	close_dialog()
	update_status(issue, "已签署长约 · %s 开始履约。" % Business.HARDWARE[slot].name)
	if issue.is_empty():
		show_long_contract()


func finish_chapter_brief() -> void:
	chapter_brief_pending = false
	close_dialog()
	autosave()
	render()


func show_later_month_end() -> void:
	var content := open_dialog(CHAPTER_NAMES[game.chapter() - 1] + "完成 · 月末结算", 550)
	var bill := game.monthly_bill()
	ledger_pair(content, "本月经营净额", signed_money(bill.net), delta_color(bill.net), true)
	ledger_pair(content, "结算后现金", money(game.cash), INK, true)
	match game.chapter():
		3:
			var outlook := "你把机位留给了散单。现在看看这批客户能不能撑起更大的场地。"
			if int(bill.long_contract_income) > 0:
				var share := roundi(100.0 * int(bill.long_contract_income) / int(bill.revenue))
				ledger_pair(content, "长约收入 · 占本月营收", "%s · %d%%" % [money(bill.long_contract_income), share], VIOLET)
				outlook = "青禾这批活交完了。要是我们下个月不续约，你会把空出来的机位留给谁？"
			if int(bill.contract_penalty) > 0:
				outlook = "这个月有几天没交齐。下次续约前，我们得约好缺的算力从哪里补。"
			story_line(content, LIN_LAN, outlook)
		4:
			ledger_pair(content, "当前场地", game.venue().name, INK)
			var outlook := "新机房已经投运。场地能提供多少吞吐、出租分区能赚多少，都得拿账本说话。"
			if game.location != Business.Site.OWNED:
				outlook = "现在的场地还能继续经营。花钱扩建之前，先把现有租金和近几个月的利润摊开看看。"
			if int(game.parks["chengdu"].phases[0].opened_on) > 0:
				outlook = "成都一期已经验收，下一张账单会记上客户实际租了多少机位。我们先把这期运营跑稳，二期和海外的报价都可以留到上市后再看。"
			story_line(content, ZHOU_HENG, outlook)
		5:
			var outlook := "审阅的底稿齐了。发行要用最新的两期月结数据，我们会在下一次结算后重新核对。"
			if not game.review_ready():
				outlook = "底稿还没审完。到了最终章仍能安排审阅，资料齐全以后再申请发行。"
			story_line(content, REVIEWER, outlook)
	var next := action("进入" + CHAPTER_NAMES[game.chapter()], "primary")
	next.pressed.connect(begin_next_month)
	content.add_child(next)
	var ledger := action("查看本月账单", "plain")
	ledger.pressed.connect(show_history)
	content.add_child(ledger)


func show_later_chapter_brief() -> void:
	var content := open_dialog(CHAPTER_TITLES[game.chapter() - 1], 564, false)
	add_chapter_recap(content, game.chapter() - 1)
	var details: Button
	match game.chapter():
		4:
			story_line(content, ZHOU_HENG, CampaignStory.scenes.chapter_four.scene)
			if game.historical_calendar:
				content.add_child(paragraph("全国算力园区开放。可以先看成都两块地，也可以比较其他城市的地价、电费和接电工期。"))
			else:
				content.add_child(paragraph("可以维持现有场地，也可以去「场地」比较整租和自建。"))
			details = action("规划成都园区" if game.historical_calendar else "比较场地方案", "default")
			details.pressed.connect(func() -> void:
				finish_chapter_brief()
				if game.historical_calendar:
					show_data_center_park("chengdu")
				else:
					show_locations()
			)
			if game.historical_calendar:
				var regions := action("比较全国选址", "default")
				regions.pressed.connect(func() -> void:
					finish_chapter_brief()
					show_compute_centers()
				)
				content.add_child(regions)
		5:
			story_line(content, REVIEWER, CampaignStory.scenes.chapter_five.scene)
			content.add_child(paragraph("从底栏「上市」安排审阅。之后可以照常经营，用两期实际的月末账单改善发行条件。"))
		_:
			story_line(content, LIN_LAN, CampaignStory.scenes.finale.scene)
			var filing := "2026 年 12 月结算后" if game.historical_calendar else "结算后"
			content.add_child(paragraph(filing + "可选稳健发行或扩大募资。条件未到时可以继续经营，下个月按最新数据再申请。"))
	if details != null:
		content.add_child(details)
	var onward := action("开始本月", "primary")
	onward.pressed.connect(finish_chapter_brief)
	content.add_child(onward)
	onward.grab_focus()


func show_listing(selected_offer := 0) -> void:
	if game.listed() and not game.finished:
		show_public_company()
		return
	var content := open_dialog("上市审核", 610)
	if game.finished:
		var result := action("查看上市结果" if game.end_reason == "listed" else "查看经营结果", "primary")
		result.pressed.connect(show_results)
		content.add_child(result)
		return
	if game.review_started_on == 0:
		content.add_child(paragraph("审阅需要 %d 天，会核对旧账、客户和交付记录。审阅费 %s 从安排当天记账，月末统一结算。" % [
			Business.REVIEW_DAYS, money(Business.REVIEW_FEE)
		]))
		var review := action("安排上市审阅", "primary")
		review.disabled = game.month_closed
		review.pressed.connect(apply_listing_review)
		content.add_child(review)
	elif not game.review_ready():
		var elapsed := mini(Business.REVIEW_DAYS, game.history.size() - game.review_started_on + 1)
		ledger_pair(content, "账本与工单审阅", "%d / %d 天" % [elapsed, Business.REVIEW_DAYS], VIOLET)
	else:
		ledger_pair(content, "账本与工单审阅", "已完成", GREEN)

	var choices := row(8)
	content.add_child(choices)
	for index in range(Business.LISTING_OFFERS.size()):
		var offer: Dictionary = Business.LISTING_OFFERS[index]
		var button := action("%s · %s" % [offer.name, money(offer.proceeds)], "soft" if index == selected_offer else "default")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(show_listing.bind(index))
		choices.add_child(button)
	var plan: Dictionary = Business.LISTING_OFFERS[selected_offer]
	var metrics := game.listing_metrics()
	content.add_child(paragraph("业绩取最近两期已结算月份，从第四个月起计算。"))
	add_listing_metric(content, "经营净额", money(metrics.profit), money(plan.profit), int(metrics.profit) >= int(plan.profit))
	add_listing_metric(content, "扣除贷款后的现金", money(metrics.net_cash), money(plan.cash), int(metrics.net_cash) >= int(plan.cash))
	add_listing_metric(content, "贷款余额", money(game.outstanding_debt()), "现金的一半", 2 * game.outstanding_debt() <= game.cash, "≤")
	add_listing_metric(content, "交付订单", "%d 单" % metrics.deliveries, "%d 单" % Business.LISTING_DELIVERIES, int(metrics.deliveries) >= Business.LISTING_DELIVERIES)
	add_listing_metric(content, "付费客户", "%d 位" % metrics.clients, "%d 位" % Business.LISTING_CLIENTS, int(metrics.clients) >= Business.LISTING_CLIENTS)
	var limit := int(plan.concentration)
	if String(metrics.dominant_client).is_empty():
		ledger_pair(content, "最大客户营收占比", "待结算 · 需 ≤ %d%%" % limit, MUTED)
	else:
		add_listing_metric(content, "最大客户营收占比", "%d%%" % metrics.concentration, "%d%%" % limit, int(metrics.concentration) <= limit, "≤")
		content.add_child(paragraph("营收最高的客户 · %s" % metrics.dominant_client))
	var issue := game.listing_issue(selected_offer)
	if game.historical_calendar and game.month_closed and game.review_ready() and game.month() >= game.listing_month():
		if game.company.filed_month == game.month():
			ledger_pair(content, "发行财务报表", "已提交", GREEN)
		else:
			var filing := action("提交本期财务报表", "default")
			filing.pressed.connect(file_financials.bind(selected_offer))
			content.add_child(filing)
	if not issue.is_empty():
		content.add_child(paragraph(issue, 12, ORANGE))
	var links := row(8)
	content.add_child(links)
	var ledger := action("查看账单", "default")
	ledger.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ledger.pressed.connect(show_history)
	links.add_child(ledger)
	if not game.month_closed:
		var bank := action("调整贷款", "default")
		bank.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bank.pressed.connect(show_bank)
		links.add_child(bank)
	if game.month() >= game.listing_month() and game.month_closed:
		var file := action("申请发行", "primary")
		file.disabled = not issue.is_empty()
		file.pressed.connect(confirm_listing.bind(selected_offer))
		content.add_child(file)
		var later := action("下个月再审", "default")
		later.pressed.connect(begin_next_month)
		content.add_child(later)


func add_listing_metric(content: VBoxContainer, label: String, value: String, target: String, passing: bool, comparison := "≥") -> void:
	ledger_pair(content, label, "%s  ·  需 %s %s" % [value, comparison, target], GREEN if passing else ORANGE)


func apply_listing_review() -> void:
	var issue := game.start_listing_review()
	close_dialog()
	update_status(issue, "已安排上市审阅，费用已列入本月账本。")
	if issue.is_empty():
		show_listing()


func confirm_listing(index: int) -> void:
	var plan: Dictionary = Business.LISTING_OFFERS[index]
	var metrics := game.listing_metrics()
	var content := open_dialog("上市路演 · 确认发行", 530)
	story_line(content, LIN_LAN, "有人问，最早那张渲染单怎么变成了一门生意。给他们看看，这两个月一共为 %d 位客户交了 %d 单。" % [metrics.clients, metrics.deliveries])
	ledger_pair(content, plan.name + " · 募集资金", money(plan.proceeds), GREEN, true)
	if game.historical_calendar:
		var new_shares := game.offering_share_count(index)
		var founder := int(game.treasury.funds.founder_shares)
		ledger_pair(content, "新发行股份", "%d 股" % new_shares, INK)
		ledger_pair(content, "发行后创始人持股", "%.2f%%" % (100.0 * founder / (founder + new_shares)), INK)
	var continuation := "敲钟后继续经营。股价会随行业行情和公司的月度业绩波动。" if game.historical_calendar else "确认后进入上市结局，并保存本轮经营结果。"
	content.add_child(paragraph(continuation))
	var confirm := action("确认发行并敲钟", "primary")
	confirm.pressed.connect(apply_listing.bind(index))
	content.add_child(confirm)
	var back := action("返回上市审核", "default")
	back.pressed.connect(show_listing.bind(index))
	content.add_child(back)


func apply_listing(index: int) -> void:
	var issue := game.complete_listing(index)
	close_dialog()
	update_status(issue, "发行完成。")
	if not issue.is_empty():
		return
	show_results()


func file_financials(offer := 0) -> void:
	var issue := game.submit_financials()
	close_dialog()
	update_status(issue, "本期财务报表已提交。")
	show_listing(offer)


func show_public_company() -> void:
	var content := open_dialog("上市公司 · 股价与披露", 555)
	var price := int(game.company.close)
	var prior := int(game.company.prior_close)
	var change := 100.0 * (price - prior) / prior
	ledger_pair(content, "公司股价（人民币）", "¥%.2f  ·  %+.2f%%" % [price / 100.0, change], delta_color(price - prior), true)
	var close_day := maxi(int(game.company.listed_on), game.history.size())
	var quote := CompanyRules.sector_quote(close_day, int(game.company.listed_on))
	if close_day > int(game.company.listed_on):
		quote = game.history.back().get("sector_quote", {"basis": "往期行业行情", "cents": 0, "bps": 0, "sample_day": 0})
	if int(quote.sample_day) > 0:
		ledger_pair(content, quote.basis, "$%.2f  ·  %+.2f%%" % [int(quote.cents) / 100.0, int(quote.bps) / 100.0], VIOLET)
		var attribution := paragraph("原始交易日 %s · %s" % [ModelMarket.date_label(quote.sample_day), CompanyRules.quote_source_name], 12, MUTED)
		attribution.tooltip_text = CompanyRules.quote_source
		content.add_child(attribution)
	else:
		ledger_pair(content, quote.basis, "%+.2f%%" % (int(quote.bps) / 100.0), VIOLET)
	content.add_child(paragraph("行业波动影响每日股价，月末经营业绩和披露也会影响估值。", 12, MUTED))
	add_share_chart(content)
	var closed_month := game.month() if game.month_closed else game.month() - 1
	var filed := int(game.company.filed_month) == closed_month
	var status := "已披露" if filed else "待披露" if game.month_closed else "已逾期"
	ledger_pair(content, "第 %d 月财务报表" % closed_month, status, GREEN if filed else ORANGE)
	var links := row(6)
	content.add_child(links)
	var ledger := action("查看账单", "default")
	ledger.pressed.connect(show_history.bind(closed_month))
	links.add_child(ledger)
	var shareholders := action("股东与分红", "default")
	shareholders.pressed.connect(show_shareholders)
	links.add_child(shareholders)
	var expansion := action("看上市后的扩张方向", "default")
	expansion.pressed.connect(show_post_ipo_expansion)
	links.add_child(expansion)
	if game.awaiting_next_month():
		if not filed:
			var filing := action("披露本月财务报表", "primary")
			filing.pressed.connect(file_financials)
			content.add_child(filing)
			var penalty := -float(CompanyRules.stock.late_report_bps) / 100.0
			content.add_child(paragraph("逾期披露预计令股价下调 %.1f%%。" % penalty, 12, ORANGE))
		var onward := action("进入下个月" if filed else "暂缓披露，进入下个月", "primary" if filed else "default")
		onward.pressed.connect(begin_next_month)
		content.add_child(onward)


func show_shareholders() -> void:
	var content := open_dialog("股东与分红", 535)
	var funds := game.treasury.funds
	var total := game.treasury.share_count()
	var founder := int(funds.founder_shares)
	var public := int(funds.public_shares)
	ledger_pair(content, "总股本", "%d 股" % total, INK, true)
	ledger_pair(content, "创始人持股", "%d 股 · %.2f%%" % [founder, 100.0 * founder / total], INK)
	ledger_pair(content, "公众股东持股", "%d 股 · %.2f%%" % [public, 100.0 * public / total], INK)
	ledger_pair(content, "创始人个人股息余额", money(funds.founder_cash), GREEN, true)
	content.add_child(horizontal_rule())
	ledger_pair(content, "累计可分配利润", money(maxi(0, int(funds.retained))), INK)
	ledger_pair(content, "已提取公积金", money(funds.reserve), MUTED)
	ledger_pair(content, "经营与还款预留", money(game.operating_cash_reserve()), ORANGE)
	var dividend := game.treasury.last_dividend()
	if not dividend.is_empty():
		var state := "待派息" if game.day < int(dividend.pay_on) else "已派息"
		ledger_pair(content, "最近分红 · " + state, money(dividend.amount), INK)
		content.add_child(paragraph("登记 %s · 除息 %s · 派息 %s" % [ModelMarket.date_label(dividend.declared_on), ModelMarket.date_label(dividend.ex_on), ModelMarket.date_label(dividend.pay_on)], 12))
	var issue := game.dividend_issue()
	if issue.is_empty():
		var maximum := game.dividend_limit()
		ledger_pair(content, "本季度分红上限", money(maximum), GREEN, true)
		var choices := row(6)
		content.add_child(choices)
		for percent in CompanyRules.treasury.dividend_options:
			var amount := floori(maximum * float(percent) / 100.0)
			var option := action("%d%% · %s" % [int(percent), money(amount)], "default")
			option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			option.disabled = amount <= 0
			option.pressed.connect(confirm_dividend.bind(amount))
			choices.add_child(option)
	else:
		content.add_child(paragraph(issue, 12, MUTED))
	var back := action("返回股价与披露", "plain")
	back.pressed.connect(show_public_company)
	content.add_child(back)


func confirm_dividend(amount: int) -> void:
	var content := open_dialog("确认季度现金分红", 490)
	var plan := game.treasury.describe_dividend(amount)
	ledger_pair(content, "公司派出", money(amount), ORANGE, true)
	ledger_pair(content, "创始人个人到账", money(plan.personal), GREEN)
	ledger_pair(content, "公众股东到账", money(amount - int(plan.personal)), INK)
	ledger_pair(content, "每股现金红利", "¥%.4f" % (float(amount) / game.treasury.share_count()), INK)
	ledger_pair(content, "预留分红后的可用现金", money(game.spendable_cash() - amount), INK)
	content.add_child(paragraph("确认时登记股东并预留派息现金。下一个工作日除息，再下一个工作日付款。"))
	var confirm := action("批准分红", "primary")
	confirm.pressed.connect(apply_dividend.bind(amount))
	content.add_child(confirm)
	var back := action("返回持股表", "plain")
	back.pressed.connect(show_shareholders)
	content.add_child(back)


func apply_dividend(amount: int) -> void:
	var issue := game.declare_dividend(amount)
	close_dialog()
	update_status(issue, "已批准分红，派息资金已预留。")
	show_shareholders()


func show_treasury() -> void:
	var content := open_dialog("公司资金管理", 515)
	var terms := CompanyRules.treasury
	ledger_pair(content, "公司现金", money(game.cash), INK, true)
	if game.treasury.payable_dividend(game.day) > 0:
		ledger_pair(content, "已预留待派股息", money(game.treasury.payable_dividend(game.day)), ORANGE)
	ledger_pair(content, "经营与还款预留", money(game.operating_cash_reserve()), ORANGE)
	ledger_pair(content, "扣除债务及预留后可投资", money(game.available_treasury_cash()), GREEN, true)
	content.add_child(horizontal_rule())
	var deposit: Dictionary = game.treasury.funds.deposit
	if not deposit.is_empty():
		ledger_pair(content, "在途存款本金", money(deposit.principal), INK)
		ledger_pair(content, "到期日", ModelMarket.date_label(deposit.matures_on), INK)
		ledger_pair(content, "到期利息", money(deposit.interest), GREEN)
		var early := action("提前取出 · 放弃利息", "default")
		early.disabled = game.finished
		early.pressed.connect(confirm_deposit_withdrawal)
		content.add_child(early)
	else:
		content.add_child(paragraph("定期存款 · %d 天 · 游戏内年利率 %.2f%%。到期自动收回本金及利息，提前取出只收回本金。" % [int(terms.deposit_days), float(terms.deposit_annual_bps) / 100.0]))
		var choices := row(6)
		content.add_child(choices)
		for option in terms.deposit_amounts:
			var amount := int(option)
			var buy := action("存入 " + money(amount), "default")
			var issue := game.deposit_issue(amount)
			buy.disabled = not issue.is_empty()
			buy.tooltip_text = issue
			buy.pressed.connect(apply_deposit.bind(amount))
			choices.add_child(buy)
	if not game.treasury.funds.deposits_closed.is_empty():
		var receipt: Dictionary = game.treasury.funds.deposits_closed.back()
		ledger_pair(content, "最近到账 · " + ModelMarket.date_label(receipt.closed_on), money(int(receipt.earned) + int(receipt.principal)), GREEN)
	var back := action("返回账本", "plain")
	back.pressed.connect(show_ledger)
	content.add_child(back)


func confirm_deposit_withdrawal() -> void:
	var content := open_dialog("提前取出存款", 465)
	var deposit: Dictionary = game.treasury.funds.deposit
	content.add_child(paragraph("现在取出可立即收回本金 %s，放弃到期利息 %s。" % [money(deposit.principal), money(deposit.interest)]))
	var confirm := action("确认取出本金", "primary")
	confirm.pressed.connect(apply_deposit.bind(0))
	content.add_child(confirm)
	var back := action("返回资金管理", "plain")
	back.pressed.connect(show_treasury)
	content.add_child(back)


func apply_deposit(amount: int) -> void:
	var issue := game.place_deposit(amount) if amount > 0 else game.withdraw_deposit()
	close_dialog()
	update_status(issue, "定期存款已办理。" if amount > 0 else "存款本金已收回。")
	show_treasury()


func add_share_chart(content: VBoxContainer) -> void:
	var series: Array[int] = []
	for index in range(maxi(int(game.company.listed_on), game.history.size() - 20), game.history.size()):
		var price := int(game.history[index].get("share_close", 0))
		if price > 0:
			series.append(price)
	if series.size() < 2:
		return
	var chart := Control.new()
	chart.custom_minimum_size = Vector2(475, 70)
	chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(chart)
	var trend := Line2D.new()
	trend.default_color = GREEN if series.back() >= series.front() else ORANGE
	trend.width = 3
	var low := int(series.min())
	var spread := maxi(1, int(series.max()) - low)
	for index in range(series.size()):
		trend.add_point(Vector2(12 + 445.0 * index / (series.size() - 1), 58 - 46.0 * (series[index] - low) / spread))
	chart.add_child(trend)


func show_configuration(slot: int) -> void:
	var hardware: Dictionary = Business.HARDWARE[slot]
	var content := open_dialog("配置 " + String(hardware.name), 490)
	var terms := "自有，每天维护 %s" % money(game.device_maintenance(slot)) if game.owned[slot] else "租用，每天 %s" % money(hardware.rent)
	add_gpu_summary(content, slot, Vector2(96, 62), "%d GB 显存 · %s。切换模型即时生效。" % [hardware.vram, terms])
	var occupied := not game.jobs[slot].is_empty()
	if occupied:
		content.add_child(paragraph("设备有已派发的任务，完成任务或撤单后可修改配置。", 13, ORANGE))
	elif not game.service_open(Business.Service.SINGLE):
		content.add_child(paragraph("目前仅提供裸卡算力租赁。累计交付 2 单后可部署模型。", 13, ORANGE))
	var models := content
	var model_ids := game.open_models()
	if game.historical_calendar:
		var next := ModelMarket.date_label(ModelMarket.quarter_start(game.day, 1))
		ledger_pair(content, "本季机柜目录", "下次轮换 " + next, VIOLET)
		var installed := game.installed[slot]
		if installed >= 0 and not model_ids.has(installed):
			content.add_child(paragraph("仍在运行 %s。切换模型后，需等它重新入选目录才能再部署。" % game.model_data(installed).name))
		models = add_scroll_list(content, minf(270, model_ids.size() * 46.0 + 5))
	for model_id in model_ids:
		var model := game.model_data(model_id)
		var chosen := game.installed[slot] == model_id
		var fits := int(model.vram) <= int(hardware.vram)
		var suffix := " · 正在使用" if chosen else ""
		if not fits:
			suffix = " · 显存不足"
		var button := action("%s  ·  %d GB  ·  质量 %d%s" % [model.name, model.vram, model.quality, suffix], "soft" if chosen else "default")
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 40
		button.disabled = occupied or chosen or not fits or not game.service_open(Business.Service.SINGLE)
		button.pressed.connect(apply_model.bind(slot, model_id))
		models.add_child(button)
	var actions := row(6)
	content.add_child(actions)
	if game.leased[slot]:
		var release_button := action("退租设备", "plain")
		release_button.disabled = occupied
		release_button.pressed.connect(release_hardware.bind(slot))
		actions.add_child(release_button)
	var trade := action("设备交易", "default")
	trade.pressed.connect(show_trade.bind(slot))
	actions.add_child(trade)


func apply_model(slot: int, model: int) -> void:
	var issue := game.set_model(slot, model)
	close_dialog()
	update_status(issue, "已部署 %s。" % game.model_data(model).get("name", ""))


func release_hardware(slot: int) -> void:
	var issue := game.release(slot)
	close_dialog()
	update_status(issue, "已退租 %s。" % Business.HARDWARE[slot].name)


func show_hardware_market(tab := HardwareTab.STOCK, category := "") -> void:
	if not game.historical_calendar:
		show_classic_hardware_market()
		return
	var content := open_dialog("显卡市场", 606)
	if tab == HardwareTab.USED:
		ledger_pair(content, "下次二手补货", ModelMarket.date_label(HardwareMarket.used_week(game.day) + 7), INK, true)
	else:
		ledger_pair(content, "下次现货换批", ModelMarket.date_label(ModelMarket.quarter_start(game.day, 1)), INK, true)
	var tabs := row(7)
	content.add_child(tabs)
	var labels := ["本季现货", "二手市场", "设备租用", "型号目录"]
	for index in range(labels.size()):
		var choice := action(labels[index], "soft" if index == tab else "default")
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.disabled = index == tab
		choice.pressed.connect(show_hardware_market.bind(index, category if index != HardwareTab.RENT else ""))
		tabs.add_child(choice)
	if tab != HardwareTab.RENT:
		var filters := row(7)
		content.add_child(filters)
		for key in HARDWARE_CATEGORIES:
			var filter := action(HARDWARE_CATEGORIES[key], "soft" if key == category else "plain")
			filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			filter.disabled = key == category
			filter.pressed.connect(show_hardware_market.bind(tab, key))
			filters.add_child(filter)
	var slots: Array[int] = []
	for slot in range(Business.HARDWARE.size()):
		var card: Dictionary = Business.HARDWARE[slot]
		if not category.is_empty() and card.category != category:
			continue
		match tab:
			HardwareTab.STOCK:
				if game.stock_available(slot):
					slots.append(slot)
			HardwareTab.USED:
				if game.used_available(slot) or game.owned[slot]:
					slots.append(slot)
			HardwareTab.RENT:
				if int(card.rent) > 0:
					slots.append(slot)
			HardwareTab.CATALOGUE:
				slots.append(slot)
	if tab == HardwareTab.CATALOGUE:
		slots.sort_custom(compare_hardware_arrivals)
	if tab == HardwareTab.USED:
		content.add_child(paragraph("同款卡按成色分档。每周一补货，季度现货和成色共同影响报价。"))
	elif tab == HardwareTab.RENT:
		content.add_child(paragraph("租金按天记账，月末结算。"))
	elif tab == HardwareTab.CATALOGUE:
		content.add_child(paragraph("%d 款型号 · 首批现货为游戏内的季度到货日。" % slots.size()))
	if slots.is_empty():
		content.add_child(paragraph("这类设备尚未进入二手市场。" if tab == HardwareTab.USED else "本季暂无可交易的设备。"))
		return
	var entries := add_scroll_list(content, minf(400, 66.0 * slots.size() + 4))
	for slot in slots:
		var card: Dictionary = Business.HARDWARE[slot]
		var price := money(game.purchase_price(slot))
		var details := "%d GB" % card.vram
		if tab == HardwareTab.RENT:
			price = "%s / 天" % money(card.rent)
		elif tab == HardwareTab.CATALOGUE:
			price = hardware_supply_label(slot)
			var first := HardwareMarket.first_stock_day(card.key)
			if first > 0:
				details += " · 首批现货 " + ModelMarket.date_label(first)
		elif tab == HardwareTab.USED:
			if not game.owned[slot]:
				var available := 0
				var lowest := 0
				for offer in game.used_offers(slot):
					if int(offer.remaining) > 0:
						available += int(offer.remaining)
						lowest = int(offer.price) if lowest == 0 else mini(lowest, int(offer.price))
				price = money(lowest) + " 起" if available > 0 else "本周售罄"
				if available > 0:
					details += " · 本周剩 %d 张" % available
		var site := game.purchase_site(slot)
		if game.owned[slot]:
			details += " · 已拥有"
			if tab != HardwareTab.CATALOGUE:
				price = "回收 " + money(game.resale_value(slot))
		elif game.leased[slot]:
			details += " · 租用中"
		elif tab != HardwareTab.RENT and game.location < site:
			details += " · 需%s" % Business.LOCATIONS[site].name
		var entry := gpu_market_choice(entries, slot, "%s    %s\n%s" % [card.name, price, details])
		entry.pressed.connect(show_trade.bind(slot, tab, category))


func hardware_supply_label(slot: int) -> String:
	if game.stock_available(slot):
		return "本季现货"
	if game.used_available(slot):
		return "二手可购" if game.used_offers(slot).any(func(offer: Dictionary) -> bool: return int(offer.remaining) > 0) else "本周售罄"
	return "待到货"


func compare_hardware_arrivals(first: int, second: int) -> bool:
	var first_day := HardwareMarket.first_stock_day(Business.HARDWARE[first].key)
	var second_day := HardwareMarket.first_stock_day(Business.HARDWARE[second].key)
	return first < second if first_day == second_day else first_day < second_day


func show_classic_hardware_market() -> void:
	var content := open_dialog("显卡市场", 559)
	content.add_child(paragraph("租用与维护按天计费，月末结算。每张计算卡需要一台机柜。设备买入即时付款，空闲时可以按折旧价卖出。"))
	for slot in range(Business.CLASSIC_CARD_COUNT):
		var card: Dictionary = Business.HARDWARE[slot]
		var description := "购入 %s · %s解锁" % [money(card.price), Business.LOCATIONS[game.purchase_site(slot)].name]
		if game.owned[slot]:
			description = "自有 · 当前卖价 %s" % money(game.resale_value(slot))
		elif game.leased[slot]:
			description = "租用中 · 买断 %s" % money(card.price)
		var entry := gpu_market_choice(content, slot, "%s\n%d GB · %s" % [card.name, card.vram, description])
		entry.pressed.connect(show_trade.bind(slot))


func gpu_texture(slot: int) -> Texture2D:
	if not gpu_textures.has(slot):
		var path := "res://assets/gpu_%s.png" % Business.HARDWARE[slot].key
		if ResourceLoader.exists(path, "Texture2D"):
			gpu_textures[slot] = load(path) as Texture2D
	return gpu_textures.get(slot)


func gpu_preview(slot: int, preview_size: Vector2) -> TextureRect:
	var preview := TextureRect.new()
	preview.texture = gpu_texture(slot)
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.custom_minimum_size = preview_size
	preview.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return preview


func gpu_market_choice(parent: VBoxContainer, slot: int, label: String) -> Button:
	var entry := dialog_choice(parent, label, game.owned[slot])
	entry.custom_minimum_size.y = 60
	entry.icon = gpu_texture(slot)
	entry.expand_icon = true
	entry.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	entry.add_theme_constant_override("icon_max_width", 80)
	entry.add_theme_constant_override("h_separation", 12)
	return entry


func add_gpu_summary(parent: VBoxContainer, slot: int, preview_size: Vector2, description: String) -> void:
	var summary := row(12)
	parent.add_child(summary)
	summary.add_child(gpu_preview(slot, preview_size))
	var specs := paragraph(description)
	specs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	specs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	summary.add_child(specs)


func show_trade(slot: int, tab := HardwareTab.STOCK, category := "") -> void:
	var card: Dictionary = Business.HARDWARE[slot]
	var content := open_dialog(String(card.name) + " · 设备交易", 483)
	add_gpu_summary(content, slot, Vector2(160, 104), "%d GB 显存 · 基础裸卡吞吐 %d。所有价格和指标均为游戏数值。" % [card.vram, int(card.speed) * 5])
	if not game.historical_calendar:
		ledger_pair(content, "购入价", money(card.price), INK)
	ledger_pair(content, "自有维护费 / 天" if game.owned[slot] else "基础维护费 / 天", money(game.device_maintenance(slot)), MUTED)
	if game.owned[slot]:
		var value := game.resale_value(slot)
		if game.historical_calendar:
			ledger_pair(content, "设备成色", "%.1f%%" % (game.used_hardware.condition(slot) / 10.0), INK)
			ledger_pair(content, "B 档参考价", money(game.purchase_price(slot, true)), INK)
			add_used_quote_change(content, slot)
		ledger_pair(content, "折旧后卖价", money(value), GREEN, true)
		var sell_button := action("出售设备 · 回收 %s" % money(value), "primary")
		sell_button.disabled = game.finished or game.month_closed or game.reserved_for_long_contract(slot) or not game.jobs[slot].is_empty()
		if game.reserved_for_long_contract(slot):
			content.add_child(paragraph("长约到期后可出售。", 12, ORANGE))
		elif not game.jobs[slot].is_empty():
			content.add_child(paragraph("有任务的设备需要等待交付或撤单后才能卖出。", 12, ORANGE))
		sell_button.pressed.connect(apply_trade.bind(slot, false))
		content.add_child(sell_button)
		if game.historical_calendar and game.used_hardware.condition(slot) < int(HardwareMarket.used_pricing.maintenance_threshold):
			var repair_issue := game.equipment_service_issue(slot)
			var repair := action("整备设备 · %s" % money(game.equipment_service_cost(slot)), "default")
			repair.disabled = not repair_issue.is_empty()
			repair.pressed.connect(apply_equipment_service.bind(slot, tab, category))
			content.add_child(repair)
			var description := "即时付费，恢复到 %.1f%% 成色。整备后每天维护 %s。" % [
				float(HardwareMarket.used_pricing.service_condition) / 10.0, money(card.maintenance)
			]
			content.add_child(paragraph(description if repair_issue.is_empty() else repair_issue, 12, MUTED if repair_issue.is_empty() else ORANGE))
	else:
		var rack_issue := game.device_rack_issue()
		var can_rent := int(card.rent) > 0
		var in_stock := game.stock_available(slot)
		var in_used := game.used_available(slot)
		if can_rent:
			ledger_pair(content, "租金 / 天", money(card.rent), MUTED)
		if in_stock:
			add_stock_purchase(content, slot, tab != HardwareTab.USED)
		if in_used:
			add_used_purchases(content, slot, tab == HardwareTab.USED or not in_stock)
		if not in_stock and not in_used:
			var first := HardwareMarket.first_stock_day(card.key)
			var notice := "本季没有这款卡的现货或二手供应。"
			if first > game.day:
				notice = "首批现货预计 %s 到货。" % ModelMarket.date_label(first)
			content.add_child(paragraph(notice, 12, ORANGE))
		if not game.leased[slot] and can_rent and not game.finished:
			var rental := action("先租用", "default")
			rental.disabled = game.month_closed or not rack_issue.is_empty()
			rental.pressed.connect(lease_hardware.bind(slot))
			content.add_child(rental)
		if (in_stock or in_used or can_rent) and not game.finished and not game.leased[slot] and not rack_issue.is_empty():
			if not game.month_closed and game.racks.size() < game.rack_limit():
				var rack_shop := action("购买机柜", "soft")
				rack_shop.pressed.connect(show_rack_shop)
				content.add_child(rack_shop)
	var back := action("返回显卡市场", "plain")
	back.pressed.connect(show_hardware_market.bind(tab, category))
	content.add_child(back)


func add_used_quote_change(content: VBoxContainer, slot: int) -> void:
	var change := game.used_quote_change(slot)
	if change != 0:
		ledger_pair(content, "B 档较上季", signed_money(change), delta_color(change))


func add_stock_purchase(content: VBoxContainer, slot: int, highlighted: bool) -> void:
	var issue := game.purchase_issue(slot)
	var label := "买断设备" if game.leased[slot] else "购买设备"
	if game.historical_calendar:
		label += " · 现货 · " + money(game.purchase_price(slot))
	var buy := action(label, "primary" if highlighted else "default")
	buy.disabled = not issue.is_empty()
	buy.tooltip_text = issue
	buy.pressed.connect(apply_trade.bind(slot, true))
	content.add_child(buy)
	if not issue.is_empty() and (highlighted or not game.historical_calendar):
		content.add_child(paragraph(issue, 12, ORANGE))


func add_used_purchases(content: VBoxContainer, slot: int, highlighted: bool) -> void:
	ledger_pair(content, "本周二手库存", ModelMarket.date_label(HardwareMarket.used_week(game.day) + 7) + " 补货", INK)
	if game.leased[slot]:
		content.add_child(paragraph("换购会结束当前租约，保留已部署的模型。", 12))
	var available := false
	var can_buy := false
	var lowest_offer_issue := ""
	for offer in game.used_offers(slot):
		var grade := String(offer.grade)
		var issue := game.purchase_issue(slot, true, grade)
		var remaining := int(offer.remaining)
		var stock_label := "剩 %d 张" % remaining if remaining > 0 else ("本周无货" if int(offer.stock) == 0 else "已售罄")
		var buy := action("%s · %s · %s\n成色 %.1f%% · 维护 %s / 天" % [
			offer.name, money(offer.price), stock_label, float(offer.condition) / 10.0, money(offer.maintenance)
		], "primary" if highlighted and grade == HardwareMarket.STANDARD_GRADE else "default")
		buy.custom_minimum_size.y = 48
		buy.alignment = HORIZONTAL_ALIGNMENT_LEFT
		buy.disabled = not issue.is_empty()
		buy.tooltip_text = issue
		buy.pressed.connect(apply_trade.bind(slot, true, true, grade))
		content.add_child(buy)
		if remaining > 0:
			available = true
			can_buy = can_buy or issue.is_empty()
			lowest_offer_issue = issue
	if available and not can_buy:
		content.add_child(paragraph(lowest_offer_issue, 12, ORANGE))
	add_used_quote_change(content, slot)


func apply_trade(slot: int, buying: bool, used := false, grade := HardwareMarket.STANDARD_GRADE) -> void:
	var price := game.purchase_price(slot, used, grade) if buying else game.resale_value(slot)
	var issue := game.purchase(slot, used, grade) if buying else game.sell(slot)
	close_dialog()
	var verb := "已买入" if buying else "已出售"
	update_status(issue, "%s %s · %s" % [verb, Business.HARDWARE[slot].name, money(price)])


func apply_equipment_service(slot: int, tab: int, category: String) -> void:
	var cost := game.equipment_service_cost(slot)
	var issue := game.service_equipment(slot)
	close_dialog()
	update_status(issue, "%s 已整备 · %s" % [Business.HARDWARE[slot].name, money(cost)])
	show_trade(slot, tab, category)


func show_team() -> void:
	var content := open_dialog("运维团队", 538)
	content.add_child(paragraph("运维可以用已到位的显卡选模型、提交订单。自动派单在每天结束前执行，已有的人工派单会保留。"))
	ledger_pair(content, "当前调度", Business.CREWS[game.crew].name, INK, true)
	ledger_pair(content, "今天已代派 / 上限", "%d / %d" % [game.crew_dispatched, Business.CREWS[game.crew].limit], INK)
	ledger_pair(content, "今日工资", money(game.crew_wages), MUTED)
	for level in range(1, Business.CREWS.size()):
		var team: Dictionary = Business.CREWS[level]
		var scope := "含微调" if team.training else "租赁、调用与试用"
		var choice := dialog_choice(content, "%s · 每天 %d 单 · %s\n入职 %s · 每天 %s · 累计交付 %d 单解锁" % [
			team.name, team.limit, scope, money(team.hire), money(team.wage), team.deals
		], game.crew == level)
		choice.custom_minimum_size.y = 52
		choice.disabled = game.finished or game.crew == level or game.delivered < int(team.deals)
		choice.pressed.connect(apply_crew.bind(level))
	if game.crew > 0 and not game.finished:
		var controls := row(7)
		content.add_child(controls)
		var automatic := action("暂停自动派单" if game.auto_dispatch else "开启自动派单", "default")
		automatic.pressed.connect(toggle_crew_automation)
		controls.add_child(automatic)
		var dispatch := action("先代派今天的单", "primary")
		dispatch.disabled = game.crew_orders_left() == 0
		dispatch.pressed.connect(dispatch_now)
		controls.add_child(dispatch)
		var dismiss := action("解雇", "plain")
		dismiss.tooltip_text = "今天工资照付，从明天起停薪。"
		dismiss.pressed.connect(apply_crew.bind(0))
		controls.add_child(dismiss)


func apply_crew(level: int) -> void:
	var issue := game.set_crew(level)
	close_dialog()
	var hint := "你已接回调度，明日起停薪。" if level == 0 else "已雇佣 %s，自动派单已开启。" % Business.CREWS[level].name
	update_status(issue, hint)
	if issue.is_empty() and level > 0:
		show_team()


func toggle_crew_automation() -> void:
	game.auto_dispatch = not game.auto_dispatch
	close_dialog()
	update_status("", "自动派单已开启。" if game.auto_dispatch else "自动派单已暂停。")


func dispatch_now() -> void:
	var count := game.dispatch_by_crew()
	close_dialog()
	if count > 0:
		update_status("", "运维刚刚代派了 %d 单，可以在机架核对。" % count)
	else:
		update_status("当前没有符合条件的订单与空闲显卡。", "")


func show_acquisition() -> void:
	var content := open_dialog("获客策略", 562)
	var reputation: Dictionary = game.forecast().marketing
	content.add_child(words("知名度 %d → %d   ·   公众好感 %d → %d" % [
		game.awareness, reputation.awareness, game.public_favor, reputation.favor
	], 15, INK, true))
	content.add_child(paragraph("自然流量 %d · 投放压力 %d → %d\n连续重投消耗公众好感，暂停投放后压力逐日下降。" % [
		game.organic_traffic(), game.ad_pressure, reputation.pressure
	], 12, ORANGE if int(reputation.pressure) > 8 else MUTED))
	content.add_child(words("广告投放 · 今日客流 %d" % game.daily_traffic(), 14, INK, true))
	for index in range(Business.CAMPAIGNS.size()):
		var offer: Dictionary = Business.CAMPAIGNS[index]
		var label := "%s    %s / 天    客流 +%d    知名度 +%d" % [
			offer.name, money(offer.cost), offer.traffic, offer.awareness
		]
		var button := dialog_choice(content, label, game.campaign == index)
		button.disabled = game.finished or game.campaign == index
		button.pressed.connect(apply_market.bind(true, index))
	content.add_child(words("新订单价格", 14, INK, true))
	var prices := row(6)
	content.add_child(prices)
	for index in range(Business.PRICES.size()):
		var price_option: Dictionary = Business.PRICES[index]
		var button := action("%s · 客流 +%d" % [price_option.name, price_option.traffic], "soft" if game.price == index else "default")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = game.finished or game.price == index
		button.pressed.connect(apply_market.bind(false, index))
		prices.add_child(button)
	content.add_child(paragraph("标准价和适度降价能建立公众好感。更深的折扣会带来更多曝光，也会压低新订单报价。", 12))
	var options := row(6)
	content.add_child(options)
	var trial := action("取消免费试用" if game.trial_offered else "开放免费试用", "soft" if game.trial_offered else "default")
	trial.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trial.pressed.connect(apply_optional_promotion.bind(false))
	options.add_child(trial)
	var boost := action("取消水军投放" if game.boosting else "购买水军  " + money(Business.BOOST_COST), "soft" if game.boosting else "default")
	boost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boost.pressed.connect(apply_optional_promotion.bind(true))
	options.add_child(boost)
	content.add_child(paragraph("试用交付后才加知名度和好感，会占一张卡。水军带来短期客流与曝光，也会损伤好感。", 12))


func apply_market(advertising: bool, index: int) -> void:
	var issue := game.set_campaign(index) if advertising else game.set_price(index)
	finish_market_change(issue, "市场已刷新，当前客流 %d。" % game.daily_traffic())


func apply_optional_promotion(use_boost: bool) -> void:
	var issue := game.set_boosting(not game.boosting) if use_boost else game.set_trial(not game.trial_offered)
	var hint := "水军已安排，费用计入月末账单。" if game.boosting else "已取消水军投放。"
	if not use_boost:
		hint = "免费试用名额已上架，请给它派一张卡。" if game.trial_offered else "已关闭免费试用。"
	finish_market_change(issue, hint)


func finish_market_change(issue: String, hint: String) -> void:
	if issue.is_empty():
		selected = {}
	close_dialog()
	update_status(issue, hint)


func show_locations() -> void:
	var content := open_dialog("场地协议", 563)
	content.add_child(paragraph("家里免场租，但要付电费，也可能收到噪音投诉。搬入机房后按协议付租金。签约供电容量超过 1 GW 时，开放模型微调。"))
	for index in range(Business.Site.FULL + 1):
		var offer: Dictionary = Business.LOCATIONS[index]
		var current := index == game.location
		var suffix := " · 当前场地" if current else " · 累计交付 %d 单" % offer.deals
		var title := String(offer.name) + suffix
		var label := "%s\n%s · 签约费 %s · %s / 天" % [
			title, power_text(float(offer.power_mw)), money(offer.signing_fee), money(offer.rent)
		]
		if index == Business.Site.FULL:
			label += " · 吞吐 135%"
		var button := dialog_choice(content, label, current)
		button.custom_minimum_size.y = 58
		var issue := game.location_issue(index)
		button.disabled = current or not issue.is_empty()
		if not current:
			button.tooltip_text = issue
		button.pressed.connect(apply_location.bind(index))
	if game.location == 0:
		content.add_child(paragraph("邻里好感 %d / 100。降到 %d 或更低时，你会被要求搬离，经营结束。" % [
			game.neighbors, Business.EVICTION_THRESHOLD
		], 12, ORANGE))
	elif game.location >= Business.Site.PARK and not game.finished:
		var expansion := action("进入机房招租" if game.location == Business.Site.OWNED else "查看园区扩张", "soft")
		expansion.pressed.connect(show_campus)
		content.add_child(expansion)
	if game.historical_calendar and game.chapter() >= 4:
		var centers := action("国内与海外算力中心", "primary")
		centers.pressed.connect(show_compute_centers)
		content.add_child(centers)


func apply_location(index: int) -> void:
	var issue := game.sign_location(index)
	if issue.is_empty():
		selected = {}
	close_dialog()
	update_status(issue, "已签署 %s。场租和电费从今天开始按新协议计费。" % Business.LOCATIONS[index].name)


func show_compute_centers(region_name := "西南") -> void:
	var content := open_dialog("算力中心选址", 654)
	ledger_pair(content, "可用公司现金", money(game.spendable_cash()), INK, true)
	var navigation: HBoxContainer
	for index in range(CompanyRules.park_regions.size()):
		if index % 4 == 0:
			navigation = row(8)
			content.add_child(navigation)
		var region: Dictionary = CompanyRules.park_regions[index]
		var button := action(region.name, "soft" if region.name == region_name else "default")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = region.name == region_name
		button.pressed.connect(show_compute_centers.bind(region.name))
		navigation.add_child(button)
	if region_name == "海外" and not game.listed():
		content.add_child(paragraph("上市后可在海外买地开工，现在可查看各城市的报价。", 12, ORANGE))
	content.add_child(words("游戏内报价 · 人民币", 12, MUTED))
	var entries := add_scroll_list(content, 398)
	for region in CompanyRules.park_regions:
		if region.name != region_name:
			continue
		for city in region.cities:
			add_city_comparison(entries, game.parks[city.id])
		break
	if game.awaiting_next_month():
		var next := action("进入下个月", "primary")
		next.pressed.connect(begin_next_month)
		content.add_child(next)


func add_city_comparison(entries: VBoxContainer, park: DataCenterPark) -> void:
	var project := park.phases[0]
	var title := String(park.profile.name)
	var state := "可查看报价"
	if game.company.centers.has(park.city_id):
		state = "已有项目"
	elif int(project.opened_on) > 0:
		state = "已投运"
	elif int(project.started_on) > 0:
		state = "建设中"
	elif not park.site_id.is_empty():
		state = "已购地"
	ledger_pair(entries, title, state, INK, true)
	for parcel in park.profile.sites.values():
		if park.city_id == "chengdu":
			entries.add_child(words(parcel.name, 13, INK, true))
		entries.add_child(paragraph("地价 %s / ㎡ · 电价 ¥%.3f / kWh · 接电 %d 天" % [
			money(parcel.land_per_sqm), float(parcel.tariff_per_mwh) / 1000.0, int(parcel.grid_days)
		], 13))
		var total := int(parcel.land) + int(parcel.grid) + park.build_cost(0, "air")
		entries.add_child(paragraph("风冷总投入 %s · 最快 %d 天验收 · 建设减免 %d%%" % [
			money(total), park.estimated_duration(parcel), int(park.profile.support_percent)
		], 12, MUTED))
	var details := action("查看" + title + "项目", "default")
	details.pressed.connect(show_data_center_park.bind(park.city_id))
	entries.add_child(details)
	entries.add_child(horizontal_rule())


func add_legacy_center(entries: VBoxContainer, city: String) -> void:
	var site: Dictionary = CompanyRules.centers[city]
	var opening := int(game.company.centers[city])
	if opening > 0:
		var status := "已投运" if game.day >= opening else "建设中 · %s 投运" % ModelMarket.date_label(opening)
		entries.add_child(paragraph(status + " · 每天收入 %s，运营费 %s" % [money(site.income), money(site.daily)], 13, GREEN))
		if not game.lending.projects.has(city):
			return
	else:
		var start := action("自筹开工 " + money(site.build), "default")
		var issue := game.center_issue(city)
		start.disabled = not issue.is_empty()
		start.tooltip_text = issue
		start.pressed.connect(apply_center_investment.bind(city))
		entries.add_child(start)
	var finance := action("查看已有项目建设贷", "default")
	finance.pressed.connect(show_construction_loan.bind(city))
	entries.add_child(finance)


func apply_center_investment(city: String) -> void:
	var issue := game.invest_center(city)
	close_dialog()
	update_status(issue, "建设已开工。")
	show_data_center_park(city)


func show_post_ipo_expansion() -> void:
	var content := open_dialog("上市后扩张", 560)
	ledger_pair(content, "可用公司现金", money(game.spendable_cash()), INK, true)
	content.add_child(paragraph("可以在一期旁增加二期，也可以开拓海外市场。两条路线都使用公司现金，并各自承担接下来的工程和还款。"))
	var phase_two := action("成都二期 · 原址增容", "primary")
	phase_two.pressed.connect(show_data_center_park.bind("chengdu", 1))
	content.add_child(phase_two)
	if not game.park_first_phase_online():
		content.add_child(paragraph("成都一期投运后可原址增容。", 12, MUTED))
	var overseas := action("海外建站 · 比较各城市", "default")
	overseas.pressed.connect(show_compute_centers.bind("海外"))
	content.add_child(overseas)


func show_data_center_park(city: String, phase := 0) -> void:
	var park := game.parks[city]
	var content := open_dialog(String(park.profile.name) + "算力园区", 646)
	if city == "chengdu":
		var tabs := row(8)
		content.add_child(tabs)
		for index in range(2):
			var tab := action("一期" if index == 0 else "二期", "soft" if index == phase else "default")
			tab.disabled = index == phase
			tab.pressed.connect(show_data_center_park.bind(city, index))
			tabs.add_child(tab)
		if game.listed():
			var overseas := action("比较海外建站", "default")
			overseas.pressed.connect(show_post_ipo_expansion)
			tabs.add_child(overseas)
	ledger_pair(content, "可用公司现金", money(game.spendable_cash()), INK, true)
	var entries := add_scroll_list(content, 465)
	var issue := game.park_phase_issue(phase, city)
	if not issue.is_empty():
		entries.add_child(paragraph(issue, 14, ORANGE))
	entries.add_child(paragraph(String(park.profile.policy), 13, INK))
	if phase == 0:
		if game.company.centers.has(city):
			add_legacy_center(entries, city)
		elif park.site_id.is_empty():
			add_park_land_choices(entries, park)
		else:
			add_park_phase(entries, park, phase)
	elif game.listed() and game.park_first_phase_online():
		add_park_phase(entries, park, phase)
	if game.awaiting_next_month():
		var next := action("进入下个月", "primary")
		next.pressed.connect(begin_next_month)
		content.add_child(next)
	var back := action("返回" + String(park.profile.region) + "选址", "plain")
	back.pressed.connect(show_compute_centers.bind(park.profile.region))
	content.add_child(back)


func add_park_land_choices(entries: VBoxContainer, park: DataCenterPark) -> void:
	for id in park.profile.sites:
		var parcel: Dictionary = park.profile.sites[id]
		ledger_pair(entries, String(parcel.name) if park.city_id == "chengdu" else "园区地块", money(parcel.land), INK, true)
		entries.add_child(paragraph("%s / ㎡ × %d ㎡ · 电价 ¥%.3f / kWh" % [money(parcel.land_per_sqm), int(parcel.area_sqm), float(parcel.tariff_per_mwh) / 1000.0], 13))
		entries.add_child(paragraph("容量 %.1f MW · 约 %d 天接电 · 接电费 %s" % [float(parcel.grid_mw), int(parcel.grid_days), money(parcel.grid)]))
		entries.add_child(paragraph("风冷建设 %s · 散租报价 %s / MW·天 · 建设减免 %d%%" % [
			money(park.build_cost(0, "air")), money(parcel.spot_rate), int(park.profile.support_percent)
		], 12, MUTED))
		var choices := row(8)
		entries.add_child(choices)
		add_park_button(choices, park, "保留地块 · 订金 " + money(parcel.deposit), "reserve", 0, id)
		add_park_button(choices, park, "购地 " + money(game.park_land_cost(id, park.city_id)), "buy", 0, id)
		entries.add_child(horizontal_rule())
	var held := park.active_reservation(game.day)
	if not held.is_empty():
		ledger_pair(entries, "已保留 · " + String(park.profile.sites[held].name), ModelMarket.date_label(park.reserved_until), GREEN)
		entries.add_child(paragraph("同一地块成交时抵扣订金，超过保留期限或主动放弃时损失订金。", 12))
		add_park_button(entries, park, "放弃保留", "release", 0)


func add_park_phase(entries: VBoxContainer, park: DataCenterPark, phase: int) -> void:
	var project: Dictionary = park.phases[phase]
	var parcel: Dictionary = park.site()
	var terms := CompanyRules.park_construction
	ledger_pair(entries, parcel.name, "规划可用供电 %.1f MW" % game.park_grid_capacity(phase, park.city_id), INK, true)
	if int(project.grid_on) == 0:
		var days := int(parcel.grid_days if phase == 0 else parcel.upgrade_days)
		entries.add_child(paragraph("接电预计需要 %d 天。设计审查和工程可以在供电到位前进行。" % days))
		add_park_button(entries, park, "签接电协议 " + money(game.park_grid_fee(phase, park.city_id)), "grid", phase)
		return
	park_progress_row(entries, "电网送电", int(project.grid_on))
	if int(project.started_on) == 0 and project.tenant.is_empty():
		for id in terms.designs:
			var design: Dictionary = terms.designs[id]
			var it_load := int(design.it_mw[phase])
			var label := "%s · IT 容量 %d MW · PUE %.2f" % [design.name, it_load, float(design.pue)]
			add_park_button(entries, park, label, "design", phase, id)
			entries.add_child(paragraph("建设 %s · 需 %.1f MW 供电 · 审查 %d 天" % [money(park.build_cost(phase, id)), it_load * float(design.pue), park.review_days(id)], 12))
	if project.design.is_empty():
		return
	var chosen: Dictionary = terms.designs[project.design]
	ledger_pair(entries, "已选设计 · " + String(chosen.name), "%d MW IT" % int(chosen.it_mw[phase]), INK)
	park_progress_row(entries, "节能审查", int(project.review_on))
	if int(project.started_on) == 0:
		var start := maxi(game.day, int(project.review_on))
		var projected := park.projected_acceptance(phase, start)
		ledger_pair(entries, "按最早开工预估验收", ModelMarket.date_label(projected), VIOLET)
		var choices := row(8)
		entries.add_child(choices)
		add_park_button(choices, park, "自筹开工 " + money(game.park_build_cost(phase, park.city_id)), "cash", phase)
		add_park_button(choices, park, "建设贷开工 · 自付 " + money(game.park_build_cost(phase, park.city_id) - game.park_construction_credit(phase, park.city_id)), "loan", phase)
		entries.add_child(paragraph("建设贷最高 %s，开工、土建完工及最终验收后分批直付项目。" % money(game.park_construction_credit(phase, park.city_id)), 12))
		var loan_issue := game.park_action_issue("loan", phase, "", park.city_id)
		if not loan_issue.is_empty():
			entries.add_child(paragraph(loan_issue, 12, ORANGE))
	else:
		park_progress_row(entries, "土建完工", int(project.civil_on))
		park_progress_row(entries, "设备到货", int(project.equipment_on))
		park_progress_row(entries, "联调完成", int(project.test_on))
		if int(project.opened_on) == 0:
			add_park_button(entries, park, "确认验收并投运", "accept", phase)
		else:
			var today := park.operations(phase, game.day)
			ledger_pair(entries, "已投运 · 上架容量", "%.1f / %d MW" % [float(today.occupied_mw), int(chosen.it_mw[phase])], GREEN, true)
			ledger_pair(entries, "今日经营净额", signed_money(int(today.prelease) + int(today.spot) - int(today.cost)), GREEN)
		add_park_loan_rows(entries, park, phase)
	add_park_prelease(entries, park, phase)


func add_park_loan_rows(entries: VBoxContainer, park: DataCenterPark, phase: int) -> void:
	var id := park.loan_id(phase)
	var loan: Dictionary = game.lending.projects.get(id, {})
	if loan.is_empty():
		return
	ledger_pair(entries, "建设贷已拨 / 合同额", "%s / %s" % [money(loan.drawn), money(loan.total)], INK)
	if int(loan.first_due_month) == 0:
		entries.add_child(paragraph("建设期间按已拨本金计息，验收后释放尾款。", 12, MUTED))
	else:
		var first := game.first_day_of_month(int(loan.first_due_month) + 1) - 1
		ledger_pair(entries, "首期还本 · " + ModelMarket.date_label(first), money(loan.installment), ORANGE)
		ledger_pair(entries, "未还本金", money(loan.balance), INK)
		var amount := mini(int(loan.balance), maxi(0, game.spendable_cash()))
		if amount > 0 and not game.finished and not game.month_closed:
			var repay := action("提前还款 " + money(amount), "default")
			repay.pressed.connect(apply_facility_repayment.bind(id, amount))
			entries.add_child(repay)


func add_park_prelease(entries: VBoxContainer, park: DataCenterPark, phase: int) -> void:
	var project: Dictionary = park.phases[phase]
	var terms := CompanyRules.park_construction
	entries.add_child(horizontal_rule())
	if project.tenant.is_empty():
		if int(project.opened_on) == 0:
			for id in terms.tenants:
				var offer := park.tenant_offer(id)
				add_park_button(entries, park, "预租 · " + String(offer.name), "prelease", phase, id)
				entries.add_child(paragraph("交付截止 %s · %d%% 容量 · %d 天租期 · %s / MW·天" % [ModelMarket.date_label(game.day + int(offer.deadline_days)), int(offer.share_percent), int(offer.term_days), money(offer.rate)], 12))
			entries.add_child(paragraph("逾期每天扣 %s，宽限 %d 天。未预租的容量随运营逐步上架。" % [money(terms.prelease_penalty_daily), int(terms.prelease_grace_days)], 12, ORANGE))
		return
	var lease := park.tenant_offer(project.tenant)
	var deadline: int = park.prelease_deadline(project)
	var opening := int(project.opened_on)
	var last := deadline + int(terms.prelease_grace_days)
	var state := "等候交付"
	if opening > 0:
		state = "已供租户使用" if opening <= last else "预租已失效"
		if opening <= last and game.day >= opening + int(lease.term_days):
			state = "租期结束，机位回到散租"
	elif game.day > deadline:
		state = "预租已失效" if game.day > last else "交付逾期 · 每日扣款"
	ledger_pair(entries, String(lease.name) + " · " + state, ModelMarket.date_label(deadline), VIOLET)
	if not game.park_action_issue("extend", phase, "", park.city_id).is_empty():
		return
	var label := "与客户改期 · 延后 %d 天 · 租金降低 %d%%" % [int(terms.prelease_extension_days), int(terms.prelease_extension_discount)]
	add_park_button(entries, park, label, "extend", phase)


func park_progress_row(entries: VBoxContainer, label: String, due: int) -> void:
	var done := game.day >= due
	ledger_pair(entries, label, ("已完成 · " if done else "预计 · ") + ModelMarket.date_label(due), GREEN if done else MUTED)


func add_park_button(parent: Container, park: DataCenterPark, label: String, operation: String, phase: int, choice := "") -> void:
	var button := action(label, "primary" if operation == "accept" else "default")
	var issue := game.park_action_issue(operation, phase, choice, park.city_id)
	button.disabled = not issue.is_empty()
	button.tooltip_text = issue
	button.pressed.connect(apply_park_action.bind(park.city_id, operation, phase, choice, label))
	parent.add_child(button)


func apply_park_action(city: String, operation: String, phase: int, choice: String, label: String) -> void:
	var issue := game.take_park_action(operation, phase, choice, city)
	close_dialog()
	update_status(issue, label + " · 已办理")
	show_data_center_park(city, phase)


func show_campus() -> void:
	if game.location == Business.Site.OWNED:
		show_tenancies()
		return
	var content := open_dialog("园区扩张", 534)
	content.add_child(paragraph("整机房可以立即提升自营任务吞吐。也可以预订电力接入，在当前机房继续营业，等自建机房完工后再搬。"))
	ledger_pair(content, "已签约建设容量", power_text(game.project_power_mw()), INK, true)
	var eligible := game.project_power_mw() >= Business.BUILD_POWER_MW
	if not eligible:
		var connect_power := dialog_choice(content, "预订 16 GW 接入 · 一次性 %s" % money(Business.GRID_FEE), false)
		connect_power.disabled = game.delivered < Business.EXPANSION_DEALS or game.finished
		connect_power.pressed.connect(apply_grid_reservation)
		content.add_child(paragraph("累计交付 %d 单后可预订接入或签整机房协议。预约只用于新机房建设。" % Business.EXPANSION_DEALS, 12))
	content.add_child(words("自建机房", 15, INK, true))
	if game.construction_days > 0:
		content.add_child(paragraph("工程进行中 · 剩余 %d 天。完工次日自动迁入。" % game.construction_days, 13, GREEN))
	else:
		var build := dialog_choice(content, "启动建设 · %s · %d 天" % [money(Business.BUILD_COST), Business.BUILD_DAYS], false)
		build.disabled = game.finished or not eligible
		build.pressed.connect(apply_construction)
		content.add_child(paragraph("至少 16 GW 才能开工。投运后缴纳机房维护费，可把 4、8 或 12 GW 分区租给客户。", 12))


func apply_grid_reservation() -> void:
	var issue := game.reserve_grid()
	close_dialog()
	update_status(issue, "已锁定 16 GW 建设容量。")
	if issue.is_empty():
		show_campus()


func apply_construction() -> void:
	var issue := game.start_construction()
	close_dialog()
	update_status(issue, "已支付建造费，预计 %d 天后投运。" % Business.BUILD_DAYS)


func show_tenancies() -> void:
	var content := open_dialog("机房招租", 535)
	var active := game.tenant_contract()
	var reserved := int(active.get("power_gw", 0))
	ledger_pair(content, "自用容量", power_text(Business.BUILD_POWER_MW - reserved * 1_000), GREEN, true)
	ledger_pair(content, "当前自营吞吐", "%d%%" % roundi(game.throughput_factor() * 100), INK)
	if not active.is_empty():
		content.add_child(paragraph("%s · 已租 %d GW · 剩 %d 天 · 每日收入 %s" % [
			active.name, reserved, game.tenant_days, money(active.daily)
		], 13, GREEN))
	else:
		content.add_child(paragraph("机房目前全部自用。接受租约后会增加电费，并在整段租期内占用部分容量。"))
	for index in range(Business.TENANCIES.size()):
		var offer: Dictionary = Business.TENANCIES[index]
		var label := "%s · %d GW · %d 天\n%s / 天 · 签后自营吞吐 %d%%" % [
			offer.name, offer.power_gw, offer.days, money(offer.daily),
			roundi(game.throughput_factor(int(offer.power_gw)) * 100)
		]
		var button := dialog_choice(content, label, game.tenant_index == index)
		button.custom_minimum_size.y = 56
		button.disabled = game.finished or not active.is_empty()
		button.pressed.connect(apply_tenant.bind(index))


func apply_tenant(index: int) -> void:
	var issue := game.sign_tenant(index)
	close_dialog()
	update_status(issue, "已签约 %s，今日开始计租。" % Business.TENANCIES[index].name)


func show_bank() -> void:
	if game.historical_calendar:
		var summary := open_dialog("银行贷款", 520)
		ledger_pair(summary, "贷款余额合计", money(game.outstanding_debt()), INK, true)
		ledger_pair(summary, "本月应还本金", money(game.principal_due()), ORANGE)
		ledger_pair(summary, "预计今日利息", money(game.total_daily_interest()), INK)
		var working := action("流动资金贷款", "primary")
		working.pressed.connect(show_working_loan)
		summary.add_child(working)
		var projects := action("算力中心建设贷", "default")
		projects.pressed.connect(show_project_loans)
		summary.add_child(projects)
		if game.debt > 0:
			summary.add_child(horizontal_rule())
			ledger_pair(summary, "原贷款余额", money(game.debt), INK)
			summary.add_child(paragraph("原贷款沿用日利率 %.1f%%，每月底按余额偿还 %d%% 的本金。" % [Business.INTEREST_RATE * 100.0, roundi(Business.MONTHLY_PRINCIPAL_RATE * 100.0)], 12))
			var choices := row(6)
			summary.add_child(choices)
			var amounts: Array[int] = [game.debt]
			if game.debt > 25_000:
				amounts.push_front(25_000)
			for amount in amounts:
				var label := "结清原贷款 " if amount == game.debt else "部分还款 "
				var repay := action(label + money(amount), "default")
				repay.disabled = game.finished or game.month_closed or game.spendable_cash() < amount
				repay.pressed.connect(apply_loan.bind(false, amount))
				choices.add_child(repay)
		return
	var content := open_dialog("银行贷款", 504)
	content.add_child(paragraph("每晚按未偿贷款计息，日利率 %.1f%%。净资产计入机房价值和显卡卖价，再扣除贷款本金。" % [Business.INTEREST_RATE * 100.0]))
	ledger_pair(content, "当前贷款", money(game.debt), INK, true)
	ledger_pair(content, "剩余授信", money(Business.CREDIT_LIMIT - game.debt), GREEN)
	var principal := game.principal_due()
	if principal > 0:
		ledger_pair(content, "月末应还本金", money(principal), ORANGE)
	if game.property_value() > 0:
		ledger_pair(content, "自有机房账面价值", money(game.property_value()), INK)
	if game.equipment_value() > 0:
		ledger_pair(content, "自有显卡当前估值", money(game.equipment_value()), INK)
	var offers := row(6)
	content.add_child(offers)
	for amount in [50_000, 120_000, 250_000]:
		var button := action("借 " + money(amount), "default")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = not game.borrow_issue(amount).is_empty()
		button.pressed.connect(apply_loan.bind(true, amount))
		offers.add_child(button)
	if game.debt > 0:
		var repayments := row(6)
		content.add_child(repayments)
		var amounts: Array[int] = [game.debt]
		if game.debt > 25_000:
			amounts.push_front(25_000)
		for amount in amounts:
			var button := action("还 " + money(amount), "soft")
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.pressed.connect(apply_loan.bind(false, amount))
			repayments.add_child(button)


func show_working_loan() -> void:
	var content := open_dialog("流动资金贷款", 574)
	var terms: Dictionary = CompanyRules.lending.working
	var unsettled := game.lending.working_balance()
	var limit := game.working_credit_limit()
	ledger_pair(content, "本期授信", money(limit), INK, true)
	ledger_pair(content, "周转贷余额", money(unsettled), INK)
	ledger_pair(content, "周转专户余额", money(game.lending.operating_funds), GREEN)
	content.add_child(paragraph("授信依据近 %d 期经营表现和已占用资金核定。提款进入专户，月结时用于工资、电费、设备租金等经营支出。" % int(terms.review_months)))
	content.add_child(paragraph("新提款年利率 %.2f%%，按实际借款天数计息，第 %d 次月结时偿还本金。" % [float(terms.annual_bps) / 100.0, int(terms.repayment_months)]))
	var choices := row(6)
	content.add_child(choices)
	for option in terms.draw_amounts:
		var amount := int(option)
		var draw := action("提款 " + money(amount), "default")
		var issue := game.borrow_issue(amount)
		draw.disabled = not issue.is_empty()
		draw.tooltip_text = issue
		draw.pressed.connect(apply_loan.bind(true, amount))
		choices.add_child(draw)
	var available := maxi(0, limit - unsettled)
	if available > 0 and not terms.draw_amounts.has(float(available)):
		var draw_rest := action("提取剩余额度 " + money(available), "default")
		draw_rest.disabled = not game.borrow_issue(available).is_empty()
		draw_rest.pressed.connect(apply_loan.bind(true, available))
		content.add_child(draw_rest)
	if not game.lending.working.is_empty():
		var first: Dictionary = game.lending.working.front()
		var date := ModelMarket.date_label(game.first_day_of_month(int(first.due_month) + 1) - 1)
		ledger_pair(content, "最近到期本金 · " + date, money(game.lending.working_due(first.due_month)), ORANGE)
		var repayable := mini(unsettled, maxi(0, game.spendable_cash()) + game.lending.operating_funds)
		var repay := action("提前还款 " + money(repayable), "default")
		repay.disabled = repayable <= 0 or game.finished or game.month_closed
		repay.pressed.connect(apply_facility_repayment.bind("", repayable))
		content.add_child(repay)
	var back := action("返回银行", "plain")
	back.pressed.connect(show_bank)
	content.add_child(back)


func show_project_loans() -> void:
	var content := open_dialog("算力中心建设贷", 549)
	content.add_child(paragraph("购地后可申请项目建设贷，按开工、土建完工、验收三个节点放款。"))
	var entries := add_scroll_list(content, 360)
	for park in game.parks.values():
		if park.site_id.is_empty():
			continue
		for phase in range(park.phases.size()):
			var loan: Dictionary = game.lending.projects.get(park.loan_id(phase), {})
			if loan.is_empty() and (phase > 0 or game.company.centers.has(park.city_id)):
				continue
			var status := "查看建设方案"
			if not loan.is_empty():
				status = "已结清" if int(loan.balance) == 0 else "贷款余额 " + money(loan.balance)
			var project := action(String(park.project_label(phase)) + " · " + status, "default")
			project.pressed.connect(show_data_center_park.bind(park.city_id, phase))
			entries.add_child(project)
	for id in game.company.centers:
		if not game.lending.projects.has(id) and int(game.company.centers[id]) > 0:
			continue
		var site: Dictionary = CompanyRules.centers[id]
		var project := action(String(site.name) + " · 已有项目", "default")
		project.pressed.connect(show_construction_loan.bind(id))
		entries.add_child(project)
	var selection := action("查看城市选址", "default")
	selection.pressed.connect(show_compute_centers)
	content.add_child(selection)
	var back := action("返回银行", "plain")
	back.pressed.connect(show_bank)
	content.add_child(back)


func show_construction_loan(id: String) -> void:
	var site: Dictionary = CompanyRules.centers[id]
	var content := open_dialog(String(site.name) + " · 建设贷", 552)
	var loan: Dictionary = game.lending.projects.get(id, {})
	if loan.is_empty():
		var terms: Dictionary = CompanyRules.lending.construction
		var credit := game.construction_credit(id)
		ledger_pair(content, "建设总投入", money(site.build), INK)
		ledger_pair(content, "自有资金首付", money(int(site.build) - credit), ORANGE)
		ledger_pair(content, "银行审批额度", money(credit), GREEN, true)
		content.add_child(paragraph("新合同年利率 %.2f%%。建设期间按已拨款金额计息，投运后的下个月起分 %d 期等额还本。" % [float(terms.annual_bps) / 100.0, int(terms.installments)]))
		var start := action("确认贷款并开工", "primary")
		var issue := game.center_issue(id, true)
		start.disabled = not issue.is_empty()
		start.pressed.connect(apply_project_financing.bind(id))
		content.add_child(start)
		if not issue.is_empty():
			content.add_child(paragraph(issue, 12, ORANGE))
	else:
		ledger_pair(content, "已付给项目 / 合同额", "%s / %s" % [money(loan.drawn), money(loan.total)], INK)
		ledger_pair(content, "未还本金", money(loan.balance), INK, true)
		if int(loan.drawn) < int(loan.total):
			ledger_pair(content, "中期放款日", ModelMarket.date_label(loan.second_draw_on), GREEN)
		var due := game.first_day_of_month(int(loan.first_due_month) + 1) - 1
		ledger_pair(content, "首期还本日", ModelMarket.date_label(due), INK)
		ledger_pair(content, "每期本金 · 年利率 %.2f%%" % (float(loan.annual_bps) / 100.0), money(loan.installment), ORANGE)
		var repayable := mini(int(loan.balance), maxi(0, game.spendable_cash()))
		var repay := action("提前还款 " + money(repayable), "default")
		repay.disabled = repayable <= 0 or game.day < int(game.company.centers[id]) or game.month_closed or game.finished
		repay.pressed.connect(apply_facility_repayment.bind(id, repayable))
		content.add_child(repay)
	var back := row(6)
	content.add_child(back)
	var bank := action("查看建设贷列表", "plain")
	bank.pressed.connect(show_project_loans)
	back.add_child(bank)
	var centers := action("查看算力中心", "plain")
	centers.pressed.connect(show_compute_centers)
	back.add_child(centers)


func apply_project_financing(id: String) -> void:
	var issue := game.invest_center(id, true)
	close_dialog()
	update_status(issue, "建设已开工，首批贷款已付给项目。")
	show_construction_loan(id)


func apply_facility_repayment(id: String, amount: int) -> void:
	var issue := game.repay_working_loan(amount) if id.is_empty() else game.repay_construction_loan(id, amount)
	close_dialog()
	update_status(issue, "已偿还本金 %s。" % money(amount))
	if id.is_empty():
		show_working_loan()
	else:
		var scope := game.park_loan_scope(id)
		if not scope.is_empty():
			show_data_center_park(scope.city, scope.phase)
		else:
			show_construction_loan(id)


func show_accounting() -> void:
	var content := open_dialog("会计与应收款", 515)
	var terms := CompanyRules.accounting
	if not game.company.accountant:
		content.add_child(paragraph("资深会计可办理应收款保理，并在审阅通过后自动提交财务报表。入职费 %s，日薪 %s。" % [money(terms.hire), money(terms.daily)]))
		var hire := action("聘用资深会计", "primary")
		var issue := game.accountant_issue()
		hire.disabled = not issue.is_empty()
		hire.pressed.connect(apply_accounting.bind(true))
		content.add_child(hire)
		if not issue.is_empty():
			content.add_child(paragraph(issue, 12, ORANGE))
		return
	content.add_child(paragraph("每月可预支已入账订单收入的 %d%%，收取预支额的 %d%% 作为手续费。月末会从回款中扣除预支本金。" % [int(terms.receivable_percent), int(terms.factoring_fee_percent)]))
	ledger_pair(content, "资深会计日薪", money(terms.daily), INK)
	var offered := game.receivable_offer()
	ledger_pair(content, "可预支金额", money(offered), GREEN)
	if game.current_receivable_advance() > 0:
		ledger_pair(content, "本月已预支", money(game.current_receivable_advance()), ORANGE)
	var factor := action("办理应收款保理", "primary")
	factor.disabled = offered <= 0
	factor.pressed.connect(apply_accounting.bind(false))
	content.add_child(factor)


func apply_accounting(hire: bool) -> void:
	var issue := game.hire_accountant() if hire else game.factor_receivables()
	close_dialog()
	update_status(issue, "资深会计已到岗。" if hire else "应收款已到账，月底扣除预支本金。")
	show_accounting()


func show_api_providers() -> void:
	var content := open_dialog("闭源 API 供应商", 560)
	content.add_child(paragraph("谈判按供应商分别进行。协议生效后，符合要求的已上线模型按折扣价接单或保长约。"))
	var entries := add_scroll_list(content, 420)
	for id in CompanyRules.providers:
		var provider: Dictionary = CompanyRules.providers[id]
		var signed_on := int(game.company.providers.get(id, 0))
		ledger_pair(entries, provider.name, "协议折扣 %d%%" % int(provider.discount), VIOLET, true)
		if signed_on > 0:
			var activation := signed_on + int(provider.days)
			var status := "协议已生效" if game.day >= activation else "谈判中 · %s 生效" % ModelMarket.date_label(activation)
			entries.add_child(paragraph(status, 12, GREEN))
		else:
			var label := "发起谈判 · %d 天 · %s 记入月账" % [int(provider.days), money(provider.fee)]
			var negotiate := action(label, "default")
			var issue := game.provider_issue(id)
			negotiate.disabled = not issue.is_empty()
			negotiate.pressed.connect(apply_provider_negotiation.bind(id))
			entries.add_child(negotiate)
			if not issue.is_empty():
				entries.add_child(paragraph(issue, 12, ORANGE))


func apply_provider_negotiation(id: String) -> void:
	var issue := game.negotiate_provider(id)
	close_dialog()
	update_status(issue, "已与 %s 开始谈判，费用记入月账。" % CompanyRules.providers[id].name)
	show_api_providers()


func apply_loan(borrowing: bool, amount: int) -> void:
	var issue := game.borrow(amount) if borrowing else game.repay(amount)
	close_dialog()
	var success := "已借入 %s。" % money(amount) if borrowing else "已还款 %s。" % money(amount)
	if borrowing and game.historical_calendar:
		success = "%s 已转入经营周转专户。" % money(amount)
	update_status(issue, success)
	if borrowing and game.historical_calendar:
		show_working_loan()


func dialog_choice(parent: VBoxContainer, label: String, chosen: bool) -> Button:
	var button := action(label, "soft" if chosen else "default")
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 39
	parent.add_child(button)
	return button


func show_help() -> void:
	var content := open_dialog("玩法说明", 505)
	var calendar := "从 2025 年 1 月 1 日开始，按自然月结算。" if game.historical_calendar else "每月固定 30 天。"
	content.add_child(paragraph(calendar + "开局现金 20 万，每天固定运营费 %s。月末结算后余额为零或负数时将破产。第一章结算后可以留在家里或搬入托管机房。" % money(Business.OPERATING_COST)))
	help_step(content, "1", "让客户找到你", "付费投放和降价能增加知名度。交付免费试用也会积累口碑，过度投放和买水军会伤害公众好感。")
	help_step(content, "2", "控制居家噪音", "家中最多放两台机柜。购买机柜即时付款，经营收支在月末统一结算。静音可降低噪音，邻里好感降到 20 就会被要求搬离。")
	help_step(content, "3", "签约扩张", "累计 2 单后可部署模型。入住共享机房并累计 4 单后开放并发服务，园区签约容量超过 1 GW 后开放微调。")
	help_step(content, "4", "扩大机房", "整租机房可提高吞吐。锁定至少 16 GW 后可自建，再决定把多少容量出租。")
	help_step(content, "5", "交给运维", "运营稳定后可雇人自动派单。迁入更大场地可采购并转卖不同显卡。")
	var start := action("开始运营", "primary")
	start.pressed.connect(close_dialog)
	content.add_child(start)


func help_step(parent: VBoxContainer, number: String, title: String, explanation: String) -> void:
	var contents := row(9)
	parent.add_child(contents)
	contents.add_child(chip(number, ORANGE, ORANGE_SOFT))
	var detail := column(2)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contents.add_child(detail)
	detail.add_child(words(title, 14, INK, true))
	detail.add_child(paragraph(explanation, 12))


func save_ui() -> Dictionary:
	return {
		"intro_pending": intro_pending, "tutorial_enabled": tutorial_enabled,
		"chapter_brief_pending": chapter_brief_pending,
		"selected_order": selected.get("id", ""), "focused_slot": focused_slot,
	}


func autosave() -> void:
	save_failed = not SaveStore.write_game(game, 0, save_ui())


func return_to_title() -> void:
	autosave()
	if save_failed:
		close_dialog()
		render()
		return
	show_title()


func show_title() -> void:
	var saved := SaveStore.read_game()
	var content := open_dialog("算力工场", 468, false)
	content.add_child(words("从家里的一台机柜开始", 17, INK, true))
	var saved_game: Business = saved.get("game")
	if saved_game != null:
		var saved_date := ModelMarket.date_label(saved_game.day) if saved_game.historical_calendar else "经典日历 · 第 %d 月第 %d 天" % [saved_game.month(), saved_game.day_of_month()]
		var resume_label := "查看破产结局  →  " if saved_game.bankrupt() else "继续游戏  →  "
		var resume := action(resume_label + saved_date, "primary")
		resume.custom_minimum_size.y = 50
		resume.pressed.connect(continue_game.bind(saved))
		content.add_child(resume)
		resume.grab_focus()
	elif saved.get("error", false):
		content.add_child(paragraph("自动存档无法读取。可以从手动存档继续游戏。", 12, ORANGE))
	var choices := row(7)
	content.add_child(choices)
	var start := action("新游戏", "primary" if saved_game == null else "default")
	start.custom_minimum_size.y = 45
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if saved.is_empty():
		start.pressed.connect(start_again)
	else:
		start.pressed.connect(show_reset.bind(true))
	choices.add_child(start)
	var load := action("读档", "default")
	load.custom_minimum_size.y = 45
	load.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load.pressed.connect(show_save_slots.bind(false, true))
	choices.add_child(load)
	if saved_game == null:
		start.grab_focus()


func show_save_slots(writing: bool, from_title := false, notice := "", issue := false) -> void:
	var content := open_dialog("手动存档" if writing else "读档", 532, not from_title)
	if not notice.is_empty():
		content.add_child(paragraph(notice, 13, ORANGE if issue else GREEN))
	if writing:
		content.add_child(paragraph("选择一个位置保存当前进度。手动存档会保留到你主动覆盖。"))
	for slot in range(1 if writing else 0, SaveStore.SLOT_COUNT + 1):
		var saved := SaveStore.read_game(slot)
		var title := "自动存档" if slot == 0 else "存档 %d" % slot
		var entry := dialog_choice(content, title + "\n" + slot_summary(saved), false)
		entry.custom_minimum_size.y = 58
		entry.disabled = not writing and not saved.has("game")
		if writing:
			entry.pressed.connect(select_save_slot.bind(slot))
		else:
			entry.pressed.connect(select_load_slot.bind(slot, from_title))
	var back := action("返回标题" if from_title else "返回菜单", "plain")
	back.pressed.connect(show_title if from_title else show_menu)
	content.add_child(back)
	if from_title:
		back.grab_focus()


func slot_summary(saved: Dictionary) -> String:
	var saved_game: Business = saved.get("game")
	if saved_game == null:
		return "无法读取" if saved.get("error", false) else "空"
	var suffix := ""
	if saved_game.awaiting_next_month():
		suffix = " · 已结算"
	if saved_game.bankrupt():
		suffix = " · 已破产"
	elif saved_game.won():
		suffix = " · 已上市"
	var date := ModelMarket.date_label(saved_game.day) if saved_game.historical_calendar else "经典日历 · 第 %d 月第 %d 天" % [saved_game.month(), saved_game.day_of_month()]
	return "%s · %s · %s%s" % [
		date, saved_game.venue().name, money(saved_game.cash), suffix,
	]


func select_save_slot(slot: int) -> void:
	var saved := SaveStore.read_game(slot)
	if saved.is_empty():
		write_manual_save(slot)
		return
	var content := open_dialog("覆盖存档 %d？" % slot, 502)
	content.add_child(paragraph(slot_summary(saved)))
	var overwrite := action("覆盖存档", "primary")
	overwrite.pressed.connect(write_manual_save.bind(slot))
	content.add_child(overwrite)
	var back := action("返回", "default")
	back.pressed.connect(show_save_slots.bind(true))
	content.add_child(back)
	back.grab_focus()


func write_manual_save(slot: int) -> void:
	var success := SaveStore.write_game(game, slot, save_ui())
	show_save_slots(true, false, "已保存到存档 %d。" % slot if success else "存档写入失败，请检查存储权限。", not success)


func select_load_slot(slot: int, from_title: bool) -> void:
	var saved := SaveStore.read_game(slot)
	if not saved.has("game"):
		show_save_slots(false, from_title, "无法读取所选存档。", true)
		return
	if from_title and slot == 0:
		continue_game(saved)
		return
	var content := open_dialog("确认读档", 502, not from_title)
	content.add_child(paragraph(slot_summary(saved)))
	content.add_child(paragraph("读取后，将从这份进度继续。后续自动存档也会接续这份进度。", 12))
	var load := action("读取存档", "primary")
	load.pressed.connect(load_slot.bind(slot, from_title))
	content.add_child(load)
	var back := action("返回", "default")
	back.pressed.connect(show_save_slots.bind(false, from_title))
	content.add_child(back)
	back.grab_focus()


func load_slot(slot: int, from_title: bool) -> void:
	var saved := SaveStore.read_game(slot)
	if not saved.has("game"):
		show_save_slots(false, from_title, "无法读取所选存档。", true)
		return
	continue_game(saved, slot != 0)


func continue_game(saved: Dictionary, from_manual := false) -> void:
	close_dialog()
	game = saved.game
	var ui: Dictionary = saved.get("ui", {})
	intro_pending = ui.get("intro_pending") == true and game.day == 1 and not game.finished
	chapter_brief_pending = ui.get("chapter_brief_pending") == true and game.chapter() > 1 and game.month() == game.first_month_of_chapter(game.chapter()) and game.day_of_month() == 1 and not game.finished
	tutorial_enabled = ui.get("tutorial_enabled") == true
	var saved_slot: Variant = ui.get("focused_slot")
	focused_slot = clampi(saved_slot, 0, Business.HARDWARE.size() - 1) if saved_slot is int else 0
	selected = {}
	for order in game.orders():
		if order.id == ui.get("selected_order", ""):
			selected = order
			break
	message = "已读取手动存档。" if from_manual else "已读取自动存档。"
	message_is_error = false
	save_failed = false
	if from_manual:
		autosave()
	render()
	if intro_pending:
		show_intro()
	elif chapter_brief_pending:
		show_chapter_brief()
	elif game.awaiting_next_month():
		show_chapter_end()
	elif game.finished:
		show_results()


func show_reset(from_title := false) -> void:
	var content := open_dialog("重新开始", 407, not from_title)
	content.add_child(paragraph("开启新一局会覆盖当前自动存档。"))
	var confirm := action("开始新一局", "primary")
	confirm.pressed.connect(start_again)
	content.add_child(confirm)
	if from_title:
		var back := action("返回标题", "default")
		back.pressed.connect(show_title)
		content.add_child(back)
		back.grab_focus()


func start_again() -> void:
	close_dialog()
	focused_slot = 0
	game = Business.new()
	selected = {}
	message = ""
	message_is_error = false
	intro_pending = true
	chapter_brief_pending = false
	tutorial_enabled = false
	autosave()
	render()
	show_intro()


func show_intro(replay := false) -> void:
	var content := open_dialog("前情提要", 552, replay)
	var start_date := ModelMarket.date_label(1) if game.historical_calendar else "开业第一天"
	content.add_child(words("%s · %s" % [start_date, CHAPTER_TITLES[0]], 17, INK, true))
	var opening: Dictionary = CampaignStory.scenes.opening
	content.add_child(paragraph(opening.incident, 15, INK))
	content.add_child(paragraph(opening.decision % money(Business.STARTING_CASH), 15, INK))
	story_line(content, LIN_LAN, opening.lin_lan)
	story_line(content, XU_ZHOU, opening.xu_zhou)
	if replay:
		var back := action("返回故事回顾", "primary")
		back.pressed.connect(show_story_recap)
		content.add_child(back)
		back.grab_focus()
		return
	var choices := row(8)
	content.add_child(choices)
	var start := action("开始新手引导", "primary")
	start.custom_minimum_size.y = 44
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.pressed.connect(finish_intro.bind(true))
	choices.add_child(start)
	start.grab_focus()
	var skip := action("跳过引导，直接开始", "default")
	skip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skip.pressed.connect(finish_intro.bind(false))
	choices.add_child(skip)


func finish_intro(with_guide: bool) -> void:
	intro_pending = false
	tutorial_enabled = with_guide
	close_dialog()
	if not with_guide:
		message = ""
		message_is_error = false
	autosave()
	render()


func show_story_recap() -> void:
	var content := open_dialog("故事回顾", 548)
	var entries := content
	if game.chapter() >= 4:
		entries = add_scroll_list(content, 404)
	for chapter in range(1, game.chapter() + 1):
		entries.add_child(words(CHAPTER_TITLES[chapter - 1], 16, INK, true))
		entries.add_child(paragraph(CampaignStory.recap(game, chapter), 14, INK))
	var choices := row(8)
	content.add_child(choices)
	var opening := action("重看开场", "default")
	opening.pressed.connect(show_intro.bind(true))
	choices.add_child(opening)
	var back := action("继续经营" if not game.finished else "返回结果", "primary")
	back.pressed.connect(show_results if game.finished else close_dialog)
	choices.add_child(back)


func add_chapter_recap(content: VBoxContainer, previous_chapter: int) -> void:
	story_line(content, "前情提要", CampaignStory.recap(game, previous_chapter))


func story_line(parent: VBoxContainer, speaker: String, text: String) -> void:
	var card := panel(SOFT, BORDER, 4)
	parent.add_child(card)
	var inset := margin(11, 8, 11, 9)
	card.add_child(inset)
	var lines := column(3)
	inset.add_child(lines)
	lines.add_child(words(speaker, 12, GREEN, true))
	lines.add_child(paragraph(text, 14, INK))


func show_history(month := 0) -> void:
	if month == 0:
		month = game.month()
	var content := open_dialog("月末账单", 469)
	var tabs := row(6)
	content.add_child(tabs)
	var first := action("首月", "plain")
	first.disabled = month == 1
	first.pressed.connect(show_history.bind(1))
	tabs.add_child(first)
	var previous := action("上个月", "default")
	previous.disabled = month == 1
	previous.pressed.connect(show_history.bind(month - 1))
	tabs.add_child(previous)
	var month_label := ModelMarket.date_label(game.first_day_of_month(month)).left(7) if game.historical_calendar else "第 %d 个月" % month
	var period := words(month_label, 15, INK, true)
	period.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	period.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(period)
	var next := action("下个月", "default")
	next.disabled = month == game.month()
	next.pressed.connect(show_history.bind(month + 1))
	tabs.add_child(next)
	var closed := month < game.month() or game.month_closed
	var entries := add_scroll_list(content, 650)
	entries.add_child(paragraph("经营收支已结算。" if closed else "以下是已累计的经营收支，月末统一结算。"))
	add_bill_rows(entries, game.monthly_bill(month))
	if closed:
		add_loan_payment_rows(entries, game.settled_loan_payment(month))
	var flows := game.treasury_flows(month)
	for line in [["已派现金股息", -int(flows.dividends_paid)], ["短期存款转出", -int(flows.deposit_principal_placed)], ["存款本金收回", int(flows.deposit_principal_returned)], ["存款利息到账", int(flows.deposit_interest)]]:
		if line[1] != 0:
			ledger_pair(entries, line[0], signed_money(line[1]), delta_color(line[1]))
	var first_day := game.first_day_of_month(month)
	var last_day := mini(game.history.size(), game.first_day_of_month(month + 1) - 1)
	if last_day < first_day:
		return
	var advanced := int(game.history[last_day - 1].get("receivable_advance", 0))
	if advanced > 0:
		ledger_pair(entries, "扣除已预支的应收款", signed_money(-advanced), ORANGE)
	var covered := int(game.history[last_day - 1].get("working_expenses_paid", 0))
	if covered > 0:
		ledger_pair(entries, "周转专户已支付经营账款", money(covered), GREEN)
	entries.add_child(words("每日记录", 13, INK, true))
	for index in range(last_day - 1, first_day - 2, -1):
		var report := game.history[index]
		var hint := "第 %d 天  ·  %d 单交付  ·  支出 %s" % [index - first_day + 2, report.completed, money(report.costs)]
		ledger_pair(entries, hint, signed_money(report.net), delta_color(report.net), true)


func show_results() -> void:
	var won := game.end_reason == "listed" or (game.listed() and not game.finished)
	var title := "上市敲钟" if won else "本轮经营结束"
	if game.end_reason == "evicted":
		title = "你被要求搬离"
	elif game.bankrupt():
		title = "公司破产"
	var content := open_dialog(title, 560 if won else 460)
	if won:
		var celebration := YardView.new()
		celebration.custom_minimum_size.y = 226
		celebration.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(celebration)
		celebration.show_celebration()
		var plan: Dictionary = Business.LISTING_OFFERS[game.listing_offer]
		ledger_pair(content, "第 %d 个月 · %s" % [game.month(), plan.name], money(plan.proceeds), GREEN, true)
	var cash_label := "结算后现金 " if game.bankrupt() else "剩余现金 "
	var cash_color := GREEN if won else INK
	if game.bankrupt():
		cash_color = ORANGE
	content.add_child(words(cash_label + money(game.cash), 29, cash_color, true))
	if game.bankrupt():
		var bill := game.monthly_bill()
		var payment := game.settled_loan_payment(game.month())
		ledger_pair(content, "本月经营净额", signed_money(bill.net), delta_color(bill.net))
		add_loan_payment_rows(content, payment)
		var unpaid := maxi(0, -game.cash) + int(payment.get("due", 0)) - int(payment.get("paid", 0))
		if unpaid > 0:
			ledger_pair(content, "未付到期款项", money(unpaid), ORANGE, true)
		content.add_child(paragraph("第 %d 个月结算后已无可用现金，公司停止经营。" % game.month()))
	content.add_child(paragraph("净资产 %s，已交付 %d 单，完成 %d 个微调项目。剩余贷款 %s。" % [
		money(game.net_worth()), game.delivered, game.trained, money(game.outstanding_debt())
	]))
	content.add_child(paragraph("知名度 %d / 100 · 公众好感 %d / 100" % [game.awareness, game.public_favor]))
	if game.property_value() > 0:
		content.add_child(paragraph("自有机房账面价值 %s，累计分区租金 %s。" % [
			money(game.property_value()), money(game.tenant_total)
		]))
	if game.end_reason == "evicted":
		content.add_child(paragraph("邻里好感降到 %d。下轮可以开静音、少租设备或提前搬进机房。" % game.neighbors))
	if won:
		var first_bill := signed_money(int(game.monthly_bill(1).net))
		story_line(content, LIN_LAN, "第一张账单的净额是 %s。那时只有楼下的机柜和几张工单。今天客户还在等交付，敲完钟咱们再回去看看。" % first_bill)
		var story := action("回顾公司起步", "default")
		story.pressed.connect(show_story_recap)
		content.add_child(story)
	if game.listed() and not game.finished:
		var onward := action("继续上市后经营", "primary")
		onward.pressed.connect(show_public_company)
		content.add_child(onward)
	else:
		var again := action("再玩一局", "primary")
		again.pressed.connect(show_reset)
		content.add_child(again)
	var ledger := action("查看账单", "default")
	ledger.pressed.connect(show_history)
	content.add_child(ledger)


func open_dialog(title: String, width: int, dismissible := true) -> VBoxContainer:
	close_dialog()
	dialog_dismissible = dismissible
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	modal = ColorRect.new()
	modal.color = Color(0.11, 0.12, 0.11, 0.57)
	add_child(modal)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	modal.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := panel(WHITE, BORDER, 15)
	frame.custom_minimum_size.x = width
	center.add_child(frame)
	var spacing := margin(22, 17, 22, 20)
	frame.add_child(spacing)
	var content := column(11)
	spacing.add_child(content)
	var heading := row(5)
	content.add_child(heading)
	heading.add_child(words(title, 22, INK, true))
	heading.add_child(spacer())
	if dismissible:
		var close_button := action("关闭", "plain")
		close_button.pressed.connect(close_dialog)
		heading.add_child(close_button)
		close_button.grab_focus()
	content.add_child(horizontal_rule())
	return content


func close_dialog() -> void:
	if is_instance_valid(modal):
		remove_child(modal)
		modal.queue_free()
		modal = null
	if is_instance_valid(screen):
		screen.process_mode = Node.PROCESS_MODE_INHERIT


func _unhandled_key_input(event: InputEvent) -> void:
	if dialog_dismissible and event.is_action_pressed("ui_cancel"):
		close_dialog()


func ledger_pair(parent: VBoxContainer, title: String, value: String, tint: Color, strong := false) -> void:
	var line := row(5)
	parent.add_child(line)
	line.add_child(words(title, 13, INK if strong else MUTED, strong))
	line.add_child(spacer())
	line.add_child(words(value, 18 if strong else 14, tint, true))


func chip(text: String, tint: Color, background: Color) -> PanelContainer:
	var badge := panel(background, Color.TRANSPARENT, 5)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var inset := margin(7, 2, 7, 2)
	badge.add_child(inset)
	inset.add_child(words(text, 10, tint, true))
	return badge


func words(text: String, size_px: int, tint := INK, bold := false) -> Label:
	var text_label := Label.new()
	text_label.text = text
	text_label.add_theme_font_override("font", strong_font if bold else normal_font)
	text_label.add_theme_font_size_override("font_size", size_px)
	text_label.add_theme_color_override("font_color", tint)
	text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return text_label


func paragraph(text: String, size_px := 13, tint := MUTED) -> Label:
	var description := words(text, size_px, tint)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return description


func action(title: String, variant: String) -> Button:
	var button := Button.new()
	button.text = title
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size.y = 32
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", strong_font)
	button.add_theme_font_size_override("font_size", 12)
	var fill := WHITE
	var border_color := BORDER
	var hover_fill := SOFT
	var ink := INK
	match variant:
		"guide":
			fill = GREEN_SOFT
			border_color = Color("#acc37e")
			hover_fill = Color("#e9efcf")
		"primary":
			fill = ORANGE
			border_color = ORANGE
			hover_fill = Color("#873828")
			ink = Color.WHITE
		"advance":
			fill = Color("#edc77e")
			border_color = Color("#ffd98f")
			hover_fill = Color("#ffe0a1")
		"plain":
			fill = Color.TRANSPARENT
			border_color = Color.TRANSPARENT
			hover_fill = SOFT
		"nav":
			fill = NAV
			border_color = NAV_HOVER
			hover_fill = NAV_HOVER
			ink = NAV_INK
		"soft":
			fill = ORANGE_SOFT
			border_color = ORANGE_SOFT
			hover_fill = Color("#f4d9c8")
			ink = ORANGE
	for state in ["normal", "hover", "pressed", "disabled"]:
		var state_fill := fill
		var tint := ink
		if state == "hover" or state == "pressed":
			state_fill = hover_fill
		elif state == "disabled":
			state_fill = NAV if variant == "nav" else SOFT
			tint = Color("#95aa9a") if variant == "nav" else MUTED
		var style := surface_style(state_fill, border_color, 7)
		style.content_margin_left = 9
		style.content_margin_right = 9
		button.add_theme_stylebox_override(state, style)
		var color_name := "font_color" if state == "normal" else "font_%s_color" % state
		button.add_theme_color_override(color_name, tint)
	button.add_theme_color_override("font_focus_color", ink)
	button.add_theme_color_override("font_hover_pressed_color", ink)
	var focus := surface_style(Color.TRANSPARENT, Color("#8b4a28"), 7)
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", focus)
	return button


func margin(left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var inset := MarginContainer.new()
	inset.add_theme_constant_override("margin_left", left)
	inset.add_theme_constant_override("margin_top", top)
	inset.add_theme_constant_override("margin_right", right)
	inset.add_theme_constant_override("margin_bottom", bottom)
	return inset


func row(separation: int) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	return box


func column(separation: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	return box


func spacer(vertical := false) -> Control:
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if vertical:
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return gap


func panel(fill: Color, edge: Color, radius: int) -> PanelContainer:
	var surface := PanelContainer.new()
	surface.add_theme_stylebox_override("panel", surface_style(fill, edge, radius))
	return surface


func surface_style(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1 if edge.a > 0 else 0)
	style.set_corner_radius_all(mini(radius, 4))
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, 0)
	return style


func horizontal_rule() -> ColorRect:
	var divider := ColorRect.new()
	divider.color = BORDER
	divider.custom_minimum_size.y = 1
	return divider


func ignore_mouse(element: Control) -> void:
	element.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in element.get_children():
		if child is Control:
			ignore_mouse(child)


func glyph(symbol: String, tint: Color, background: Color, width: int) -> Control:
	var face := panel(background, Color.TRANSPARENT, 8)
	face.custom_minimum_size = Vector2(width, width)
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var icon := Control.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(icon)
	icon.draw.connect(draw_glyph.bind(icon, symbol, tint))
	return face


func draw_glyph(target: Control, symbol: String, color: Color) -> void:
	var center := target.size * 0.5
	match symbol:
		"brand":
			target.draw_rect(Rect2(center + Vector2(-8, -7), Vector2(16, 13)), color)
			target.draw_rect(Rect2(center + Vector2(-5, -4), Vector2(10, 6)), Color("#f6d48a"))
			target.draw_rect(Rect2(center + Vector2(-2, 6), Vector2(4, 3)), color)
			target.draw_rect(Rect2(center + Vector2(-6, 9), Vector2(12, 2)), color)
			target.draw_rect(Rect2(center + Vector2(-3, -2), Vector2(3, 2)), color)
		"mail":
			target.draw_rect(Rect2(center + Vector2(-15, -10), Vector2(30, 21)), color)
			target.draw_rect(Rect2(center + Vector2(-12, -7), Vector2(24, 15)), Color("#fff0ba"))
			for step in range(8):
				var left := center + Vector2(-12 + step, -6 + step)
				var right := center + Vector2(10 - step, -6 + step)
				target.draw_rect(Rect2(left, Vector2(4, 2)), color)
				target.draw_rect(Rect2(right, Vector2(4, 2)), color)
			target.draw_rect(Rect2(center + Vector2(-3, 2), Vector2(6, 5)), ORANGE)
		"cash":
			target.draw_rect(Rect2(center - Vector2(8, 6), Vector2(16, 12)), color, false, 1.5)
			target.draw_arc(center, 2.8, 0, TAU, 20, color, 1.3, true)
		"trend":
			target.draw_polyline(PackedVector2Array([center + Vector2(-8, 5), center + Vector2(-3, 0), center + Vector2(1, 3), center + Vector2(8, -5)]), color, 1.7, true)
			target.draw_polyline(PackedVector2Array([center + Vector2(3, -5), center + Vector2(8, -5), center + Vector2(8, 0)]), color, 1.7, true)
		"contract":
			target.draw_rect(Rect2(center - Vector2(6, 8), Vector2(12, 16)), color, false, 1.5)
			for y in [-3, 1, 5]:
				target.draw_line(center + Vector2(-3, y), center + Vector2(3, y), color, 1.3, true)
		"rack":
			for y in [-6, 0, 6]:
				target.draw_rect(Rect2(center + Vector2(-8, y - 2), Vector2(16, 4)), color, false, 1.2)
				target.draw_circle(center + Vector2(5, y), 0.9, color)
		"device":
			target.draw_rect(Rect2(center + Vector2(-11, -8), Vector2(22, 15)), color, false, 2)
			for x in [-6, 5]:
				target.draw_arc(center + Vector2(x, -1), 3, 0, TAU, 12, color, 1.5)
			target.draw_rect(Rect2(center + Vector2(-8, 8), Vector2(16, 2)), color)
		"site":
			target.draw_polyline(PackedVector2Array([center + Vector2(-12, -1), center + Vector2(0, -11), center + Vector2(12, -1)]), color, 2)
			target.draw_rect(Rect2(center + Vector2(-8, -2), Vector2(16, 11)), color, false, 2)
			target.draw_rect(Rect2(center + Vector2(-2, 2), Vector2(4, 7)), color)
		"menu":
			for y in [-6, 0, 6]:
				target.draw_rect(Rect2(center + Vector2(-8, y), Vector2(16, 2)), color)


func money(amount: int) -> String:
	var source := str(absi(amount))
	var result := ""
	for index in range(source.length()):
		if index > 0 and (source.length() - index) % 3 == 0:
			result += ","
		result += source[index]
	return ("-" if amount < 0 else "") + "¥" + result


func signed_money(amount: int) -> String:
	return ("+" if amount > 0 else "") + money(amount)


func power_text(megawatts: float) -> String:
	if megawatts >= 1_000.0:
		return "%.2f GW" % (megawatts / 1_000.0)
	if megawatts >= 1.0:
		return "%.0f MW" % megawatts
	return "%.0f kW" % (megawatts * 1_000.0)


func delta_color(amount: int) -> Color:
	if amount > 0:
		return GREEN
	if amount < 0:
		return ORANGE
	return INK
