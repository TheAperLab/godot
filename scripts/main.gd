extends Control

const Business = preload("res://scripts/business.gd")
const YardView = preload("res://scripts/yard_view.gd")

const PAPER := Color("#e5e7cf")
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
const EDGE := Color("#758474")

var game := Business.new()
var selected: Dictionary = {}
var message := ""
var message_is_error := false
var screen: VBoxContainer
var modal: ColorRect
var order_scroll: ScrollContainer
var yard_view: YardView
var rack_details: VBoxContainer
var rack_buttons: Array[Button] = []
var focused_slot := 0
var normal_font: Font
var strong_font: Font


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


func render() -> void:
	if is_instance_valid(screen):
		remove_child(screen)
		screen.queue_free()
	screen = column(0)
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_header()
	var body_background := panel(PAPER, Color.TRANSPARENT, 0)
	body_background.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen.add_child(body_background)
	var inset := margin(24, 12, 24, 10)
	body_background.add_child(inset)
	var body := column(11)
	inset.add_child(body)
	add_intro(body)
	add_stats(body)
	var workspace := row(12)
	workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(workspace)
	add_orders(workspace)
	add_hardware(workspace)
	add_settlement(workspace)
	add_footer(body)


func add_header() -> void:
	var header := panel(NAV, Color.TRANSPARENT, 0)
	header.custom_minimum_size.y = 60
	screen.add_child(header)
	var spacing := margin(24, 0, 24, 0)
	header.add_child(spacing)
	var content := row(10)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	spacing.add_child(content)

	var logo := glyph("brand", NAV, Color("#f6d48a"), 34)
	content.add_child(logo)
	var brand := words("算力工场", 22, NAV_INK, true)
	brand.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	content.add_child(brand)
	var divider := ColorRect.new()
	divider.color = NAV_HOVER
	divider.custom_minimum_size = Vector2(1, 19)
	divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var divider_space := margin(9, 0, 8, 0)
	divider_space.add_child(divider)
	content.add_child(divider_space)
	content.add_child(words("COMPUTE YARD", 12, Color("#b9d2ae"), true))
	content.add_child(spacer())
	var acquisition := action("获客策略", "nav")
	acquisition.disabled = game.finished
	acquisition.pressed.connect(show_acquisition)
	content.add_child(acquisition)
	for item in [["运维团队", show_team], ["场地协议", show_locations], ["银行贷款", show_bank], ["玩法说明", show_help]]:
		var button := action(item[0], "nav")
		button.disabled = game.finished and item[0] != "玩法说明"
		button.pressed.connect(item[1])
		content.add_child(button)
	var reset := action("重新开始", "nav")
	reset.custom_minimum_size.x = 104
	reset.pressed.connect(show_reset)
	content.add_child(reset)


func add_intro(body: VBoxContainer) -> void:
	var intro := row(14)
	body.add_child(intro)
	intro.add_child(words("运营总览", 26, INK, true))
	intro.add_child(spacer())
	var timeline := column(7)
	timeline.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	intro.add_child(timeline)
	var timeline_heading := row(15)
	timeline.add_child(timeline_heading)
	timeline_heading.add_child(words("经营周期", 12, MUTED))
	timeline_heading.add_child(spacer())
	timeline_heading.add_child(words("第 %d / %d 天" % [game.day, Business.MAX_DAY], 14, INK, true))
	var segments := row(4)
	timeline.add_child(segments)
	for day_number in range(1, Business.MAX_DAY + 1):
		var color := BORDER
		if day_number < game.day or game.finished and day_number == game.day:
			color = Color("#77916b")
		elif day_number == game.day:
			color = ORANGE
		var block := panel(color, Color.TRANSPARENT, 3)
		block.custom_minimum_size = Vector2(8, 7)
		segments.add_child(block)


func add_stats(body: VBoxContainer) -> void:
	var stats := row(12)
	body.add_child(stats)
	add_stat(stats, "可用资金", money(game.cash), "净资产 %s · 贷款 %s" % [
		money(game.net_worth()), money(game.debt)
	], "cash", ORANGE, ORANGE_SOFT)
	add_stat(stats, "知名度", "%d / 100" % game.awareness, "公众好感 %d · 今日客流 %d" % [
		game.public_favor, game.daily_traffic()
	], "trend", GREEN, GREEN_SOFT)
	var forecast := game.forecast()
	var venue_hint := "%s · %s / 天" % [power_text(float(game.venue().power_mw)), money(game.venue().rent)]
	if game.location == Business.Site.OWNED:
		venue_hint = "维护 %s / 天 · 自营吞吐 %d%%" % [money(game.venue().rent), roundi(game.throughput_factor() * 100)]
	add_stat(stats, "当前场地", game.venue().name, venue_hint, "rack", VIOLET, VIOLET_SOFT)
	if game.location == 0:
		var danger := game.neighbors + int(forecast.goodwill) <= Business.EVICTION_THRESHOLD
		add_stat(stats, "邻里好感", "%d / 100" % game.neighbors, "%d dBA · 今日 %+d" % [
			forecast.noise, forecast.goodwill
		], "contract", BLUE, BLUE_SOFT, ORANGE if danger else INK)
	else:
		add_stat(stats, "合同交付", "%02d" % game.delivered, "已完成 %d 个微调项目" % game.trained, "contract", BLUE, BLUE_SOFT)


func add_stat(parent: HBoxContainer, title: String, value: String, hint: String, icon: String, tint: Color, pale: Color, value_color := INK) -> void:
	var surface := panel(WHITE, EDGE, 4)
	surface.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	surface.custom_minimum_size.y = 76
	parent.add_child(surface)
	var spacing := margin(12, 6, 12, 7)
	surface.add_child(spacing)
	var contents := row(12)
	spacing.add_child(contents)
	contents.add_child(glyph(icon, tint, pale, 37))
	var text_stack := column(1)
	text_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	contents.add_child(text_stack)
	text_stack.add_child(words(title, 12, MUTED))
	text_stack.add_child(words(value, 24, value_color, true))
	text_stack.add_child(words(hint, 11, MUTED))


func add_orders(workspace: HBoxContainer) -> void:
	var content := workspace_panel(workspace, 275)
	var available := game.orders()
	var heading := section_heading("订单市场", count_chip("%d 个订单" % available.size()))
	content.add_child(heading)
	var scroll_position := order_scroll.scroll_vertical if is_instance_valid(order_scroll) else 0
	order_scroll = ScrollContainer.new()
	order_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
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
	order_scroll.set_deferred("scroll_vertical", scroll_position)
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
	var assigned := game.assigned_slot(order.id) >= 0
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
	tags.add_child(spacer())
	tags.add_child(words("不收费" if trial else money(order.reward), 15, GREEN, true))
	details.add_child(words(order.title, 17, INK, true))
	var metadata := row(4)
	details.add_child(metadata)
	var criteria := "负载 %d  ·  质量 ≥ %d" % [order.work, order.requirement]
	if trial:
		criteria = "占用设备一天  ·  完成后积累口碑"
	elif kind == 2:
		criteria = "%s  ·  %d 单位" % [Business.MODELS[order.requirement].name, order.work]
	elif kind == 1:
		criteria += "  ·  并发 %d" % order.parallel
	elif kind == Business.Service.RENTAL:
		criteria = "独占设备一天  ·  最低吞吐 %d" % order.work
	metadata.add_child(words(criteria, 12, MUTED))
	if assigned:
		metadata.add_child(spacer())
		metadata.add_child(words("已派单", 11, GREEN, true))
	ignore_mouse(spacing)


func add_hardware(workspace: HBoxContainer) -> void:
	var content := workspace_panel(workspace, 0)
	var indicators_line := row(8)
	indicators_line.add_child(chip("机柜 %d / %d · %d 台在线" % [game.racks.size(), game.rack_limit(), game.active_slots()], GREEN, GREEN_SOFT))
	if not game.finished:
		var rack_market := action("购买机柜", "soft" if game.racks.is_empty() else "plain")
		rack_market.pressed.connect(show_rack_shop)
		indicators_line.add_child(rack_market)
		var hardware_market := action("显卡市场", "plain")
		hardware_market.pressed.connect(show_hardware_market)
		indicators_line.add_child(hardware_market)
	if game.location == 0 and not game.finished:
		var quiet_button := action("静音已开" if game.quiet else "开启静音", "soft" if game.quiet else "plain")
		quiet_button.tooltip_text = "降噪 8 dBA，吞吐和并发下降 25%。"
		quiet_button.pressed.connect(toggle_quiet)
		indicators_line.add_child(quiet_button)
	elif game.location >= Business.Site.PARK and not game.finished:
		var planner := action("机房招租" if game.location == Business.Site.OWNED else "园区扩张", "soft")
		planner.pressed.connect(show_campus)
		indicators_line.add_child(planner)
	content.add_child(section_heading("机房现场", indicators_line))

	var map_frame := panel(YardView.BACKDROP, EDGE, 0)
	map_frame.custom_minimum_size.y = 320
	map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(map_frame)
	yard_view = YardView.new()
	map_frame.add_child(yard_view)
	yard_view.rack_selected.connect(select_cabinet)
	yard_view.show_site(game, selected)
	yard_view.focus_device(focused_slot)

	var overlay := margin(12, 11, 12, 11)
	map_frame.add_child(overlay)
	var labels := column(3)
	overlay.add_child(labels)
	var caption: String = game.venue().name
	if game.location == Business.Site.HOME:
		caption += " · %d dBA" % game.utilities().noise
	else:
		caption += " · " + power_text(float(game.venue().power_mw))
		if game.location >= Business.Site.FULL:
			caption += " · 吞吐 %d%%" % roundi(game.throughput_factor() * 100)
	labels.add_child(map_label(caption, NAV_INK, NAV))
	labels.add_child(spacer(true))
	var legend := row(5)
	labels.add_child(legend)
	legend.add_child(map_label("+ 可放机柜", Color("#564135"), Color("#e7d4be")))
	legend.add_child(map_label("空机柜", MUTED, SOFT))
	legend.add_child(map_label("设备空闲", Color("#244b3f"), Color("#b1edcc")))
	legend.add_child(map_label("运行中", Color("#654520"), Color("#ffe293")))
	if not selected.is_empty() and game.assigned_slot(selected.id) < 0:
		legend.add_child(map_label("可派单", NAV_INK, Color("#428878")))
	ignore_mouse(overlay)

	var stations := row(5)
	content.add_child(stations)
	rack_buttons.clear()
	for slot in range(Business.HARDWARE.size()):
		var active := game.device_active(slot)
		var busy := not game.jobs[slot].is_empty()
		var status := "运行中" if busy else "空闲" if active else "待租用" if int(Business.HARDWARE[slot].rent) > 0 else "限购买"
		var button := action(Business.HARDWARE[slot].name, "default")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 36
		button.toggle_mode = true
		button.set_pressed_no_signal(slot == focused_slot)
		button.tooltip_text = status
		button.accessibility_name = "%s · %s" % [Business.HARDWARE[slot].name, status]
		tint_rack_button(button, active, busy)
		button.pressed.connect(focus_rack.bind(slot))
		stations.add_child(button)
		rack_buttons.append(button)
	rack_details = column(0)
	content.add_child(rack_details)
	add_hardware_row(rack_details, focused_slot)


func map_label(label: String, ink: Color, background: Color) -> PanelContainer:
	var tag := chip(label, ink, background)
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return tag


func tint_rack_button(button: Button, active: bool, busy: bool) -> void:
	var color := Color("#ead7a3") if busy else GREEN_SOFT if active else SOFT
	button.add_theme_stylebox_override("normal", surface_style(color, EDGE, 4))
	button.add_theme_stylebox_override("pressed", surface_style(Color("#f9e4a6"), ORANGE, 4))


func focus_rack(slot: int) -> void:
	focused_slot = slot
	yard_view.focus_device(slot)
	for index in range(rack_buttons.size()):
		rack_buttons[index].set_pressed_no_signal(index == slot)
	for detail in rack_details.get_children():
		rack_details.remove_child(detail)
		detail.queue_free()
	add_hardware_row(rack_details, slot)


func select_cabinet(rack: int) -> void:
	if rack < game.racks.size() and game.racks[rack] >= 0:
		focus_rack(game.racks[rack])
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
	var accent := GREEN if online else MUTED
	details.add_child(glyph("rack", NAV_INK, accent, 36))
	var identity := column(2)
	identity.custom_minimum_size.x = 116
	identity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.add_child(identity)
	identity.add_child(words(hardware.name, 14, INK, true))
	var contract := "%s / 天" % money(hardware.rent) if int(hardware.rent) > 0 else "购价 %s" % money(hardware.price)
	if game.owned[slot]:
		contract = "自有 · 维护 %s / 天" % money(hardware.maintenance)
	identity.add_child(words("%d GB · %s" % [hardware.vram, contract], 10, MUTED))

	var state := column(2)
	state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	state.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.add_child(state)
	if online:
		var label: String = Business.MODELS[model].name if model >= 0 else "算力租赁 · 裸卡"
		state.add_child(words(label, 12, stripe, true))
		if job.is_empty():
			if model >= 0:
				var used := int(Business.MODELS[model].vram)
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
			state.add_child(words(text + " · " + String(job.order.title), 10, MUTED))
	else:
		var availability := "待租用" if int(hardware.rent) > 0 else "限购买"
		if int(hardware.rent) == 0 and game.location < int(hardware.sale_site):
			availability = "%s解锁" % Business.LOCATIONS[hardware.sale_site].name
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


func add_settlement(workspace: HBoxContainer) -> void:
	var content := workspace_panel(workspace, 287)
	var reports := action("账单记录", "plain")
	reports.pressed.connect(show_history)
	content.add_child(section_heading("调度账本", reports))
	var info := panel(SOFT, BORDER, 9)
	info.custom_minimum_size.y = 90
	content.add_child(info)
	var inset := margin(11, 9, 11, 9)
	info.add_child(inset)
	var detail := column(4)
	inset.add_child(detail)
	if selected.is_empty():
		detail.add_child(words("待选择订单", 14, INK, true))
		detail.add_child(paragraph("先选订单，再选择机架派单。", 12))
	else:
		var type := int(selected.type)
		detail.add_child(words(selected.title, 14, INK, true))
		var rule := "单日吞吐至少 %d，质量至少 %d。" % [selected.work, selected.requirement]
		if selected.get("trial", false):
			rule = "用一台显卡完成一天的试用，提升知名度和公众好感，不计入付费交付。"
		elif type == 2:
			rule = "基于 %s 微调，需额外 %d GB 显存，可跨天完成。" % [
				Business.MODELS[selected.requirement].name, Business.TRAINING_VRAM
			]
		elif type == 1:
			rule = "单日吞吐至少 %d，质量至少 %d，峰值并发至少 %d。" % [
				selected.work, selected.requirement, selected.parallel
			]
		elif type == Business.Service.RENTAL:
			rule = "客户独占设备一天，最低裸卡吞吐 %d。" % selected.work
		detail.add_child(paragraph(rule, 12))
		var slot := game.assigned_slot(selected.id)
		if slot >= 0:
			detail.add_child(words("已分配给 %s" % Business.HARDWARE[slot].name, 11, GREEN, true))
	var forecast := game.forecast()
	var bill := game.monthly_bill()
	content.add_child(words("月末账单" if game.finished else "今日预估", 13, INK, true))
	var ledger := column(4)
	content.add_child(ledger)
	add_bill_rows(ledger, bill if game.finished else forecast)
	if game.finished:
		content.add_child(words("已统一结算" if game.month_closed else "经营提前结束 · 账单未结算", 11, MUTED))
	else:
		ledger_pair(content, "本月已累计净额", signed_money(bill.net), delta_color(bill.net))
		content.add_child(words("第 %d 天结束后统一收付" % Business.MAX_DAY, 11, MUTED))
	content.add_child(spacer(true))
	var status := ""
	var status_color := MUTED
	if not game.finished and game.day == Business.MAX_DAY and game.cash + int(bill.net) + int(forecast.net) <= 0:
		status = "按当前计划月末结算后现金不足。可增加收入或筹措资金。"
		status_color = ORANGE
	elif not message.is_empty():
		status = message
		status_color = ORANGE if message_is_error else GREEN
	elif game.finished:
		status = "目标已达成。" if game.won() else "本轮经营结束。"
	elif game.location == 0 and game.neighbors + int(forecast.goodwill) <= Business.EVICTION_THRESHOLD:
		status = "今天运营结束后将触发驱逐。请减轻噪音或搬入机房。"
		status_color = ORANGE
	elif game.location == 0 and int(forecast.goodwill) < 0:
		status = "预计邻里好感降低 %d 点。%d 点及以下会被要求搬离。" % [
			-int(forecast.goodwill), Business.EVICTION_THRESHOLD
		]
		status_color = ORANGE
	elif game.auto_dispatch and game.crew_orders_left() > 0:
		status = "运维将在今天结束前补派最多 %d 单。" % game.crew_orders_left()
	else:
		status = "空闲设备可在配置中退租。"
	var notice := paragraph(status, 11, status_color)
	notice.custom_minimum_size.y = 37
	content.add_child(notice)
	var next_label := "结束第 %d 天  →" % game.day
	if game.day == Business.MAX_DAY:
		next_label = "月末结算  →"
	var button := action("查看本轮结果  →" if game.finished else next_label, "primary")
	button.custom_minimum_size.y = 45
	button.pressed.connect(show_results if game.finished else close_day)
	content.add_child(button)


func add_bill_rows(ledger: VBoxContainer, bill: Dictionary) -> void:
	ledger_pair(ledger, "订单收入", money(int(bill.revenue) - int(bill.facility_income)), GREEN)
	if int(bill.facility_income) > 0:
		ledger_pair(ledger, "分区租金收入", money(bill.facility_income), GREEN)
	for line in [
		["显卡租金与维护" if int(bill.maintenance) > 0 else "计算卡租金", int(bill.hardware) + int(bill.maintenance)],
		["电费 · %d kWh" % bill.kwh, bill.energy],
		["场地费用", bill.site],
		["广告投放", bill.ads],
		["固定运营费", bill.overhead],
		["贷款利息", bill.interest],
	]:
		var expense := int(line[1])
		ledger_pair(ledger, line[0], signed_money(-expense), ORANGE if expense else MUTED)
	if int(bill.boost) > 0:
		ledger_pair(ledger, "水军投放", signed_money(-int(bill.boost)), ORANGE)
	if int(bill.wages) > 0:
		ledger_pair(ledger, "运维薪资", signed_money(-int(bill.wages)), ORANGE)
	ledger.add_child(horizontal_rule())
	ledger_pair(ledger, "净额", signed_money(bill.net), delta_color(bill.net), true)


func add_footer(body: VBoxContainer) -> void:
	var footer := row(8)
	body.add_child(footer)
	footer.add_child(words("模拟市场 · 金额与性能均为游戏数值", 11, MUTED))
	footer.add_child(spacer())
	var survived_days := game.history.size() - (1 if game.end_reason == "insolvent" or game.end_reason == "evicted" else 0)
	footer.add_child(words("已撑过 %d / %d 天" % [survived_days, Business.MAX_DAY], 11, MUTED))
	var meter := ProgressBar.new()
	meter.show_percentage = false
	meter.custom_minimum_size = Vector2(96, 5)
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meter.max_value = Business.MAX_DAY
	meter.value = survived_days
	meter.add_theme_stylebox_override("background", surface_style(BORDER, Color.TRANSPARENT, 3))
	meter.add_theme_stylebox_override("fill", surface_style(ORANGE, Color.TRANSPARENT, 3))
	footer.add_child(meter)
	var percent := roundi(100.0 * survived_days / Business.MAX_DAY)
	footer.add_child(words("%d%%" % percent, 11, ORANGE, true))


func pick_order(order: Dictionary) -> void:
	selected = order
	var slot := game.assigned_slot(order.id)
	if slot < 0:
		message = ""
		message_is_error = false
	else:
		focused_slot = slot
		message = "订单已派给 %s。" % Business.HARDWARE[slot].name
		message_is_error = false
	render()


func lease_hardware(slot: int) -> void:
	var issue := game.lease(slot)
	update_status(issue, "已租用 %s，可以派发租赁订单。" % Business.HARDWARE[slot].name)


func toggle_quiet() -> void:
	var enabled := not game.quiet
	var issue := game.set_quiet(enabled)
	update_status(issue, "静音已开启，吞吐下降 25%。" if enabled else "静音已关闭，设备恢复全速。")


func dispatch_order(slot: int) -> void:
	var issue := game.assign(slot, selected)
	update_status(issue, "已派给 %s，今天结束时处理。" % Business.HARDWARE[slot].name)


func cancel_order(slot: int) -> void:
	update_status(game.unassign(slot), "派单已取消，可以重新分配。")


func update_status(issue: String, success: String) -> void:
	message_is_error = not issue.is_empty()
	message = issue if message_is_error else success
	render()


func close_day() -> void:
	var report := game.settle()
	selected = {}
	message_is_error = int(report.net) < 0
	message = "第 %d 天 · %d 单交付 · 已记账" % [report.day, report.completed]
	if report.has("month_bill"):
		message = "月末已结算 · %s" % signed_money(report.month_bill.net)
	if int(report.trials) > 0:
		message += " · 试用完成"
	if int(report.crew_orders) > 0:
		message += " · 运维代派 %d 单" % report.crew_orders
	if report.get("facility_opened", false):
		message = "自建机房已投运。可签分区租约，也可保留全量自营吞吐。"
		message_is_error = false
	render()
	if game.finished:
		show_results()


func show_configuration(slot: int) -> void:
	var hardware: Dictionary = Business.HARDWARE[slot]
	var content := open_dialog("配置 " + String(hardware.name), 490)
	var terms := "自有，每天维护 %s" % money(hardware.maintenance) if game.owned[slot] else "租用，每天 %s" % money(hardware.rent)
	content.add_child(paragraph("%d GB 显存 · %s。切换模型即时生效。" % [hardware.vram, terms]))
	var occupied := not game.jobs[slot].is_empty()
	if occupied:
		content.add_child(paragraph("设备有已派发的任务，完成任务或撤单后可修改配置。", 13, ORANGE))
	elif not game.service_open(Business.Service.SINGLE):
		content.add_child(paragraph("目前仅提供裸卡算力租赁。累计交付 2 单后可部署模型。", 13, ORANGE))
	for model_id in range(Business.MODELS.size()):
		var model: Dictionary = Business.MODELS[model_id]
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
		content.add_child(button)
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
	update_status(issue, "已部署 %s。" % Business.MODELS[model].name)


func release_hardware(slot: int) -> void:
	var issue := game.release(slot)
	close_dialog()
	update_status(issue, "已退租 %s。" % Business.HARDWARE[slot].name)


func show_hardware_market() -> void:
	var content := open_dialog("显卡市场", 559)
	content.add_child(paragraph("租用与维护按天计费，月末结算。每张计算卡需要一台机柜。设备买入即时付款，空闲时可以按折旧价卖出。"))
	for slot in range(Business.HARDWARE.size()):
		var card: Dictionary = Business.HARDWARE[slot]
		var description := "购入 %s · %s解锁" % [money(card.price), Business.LOCATIONS[card.sale_site].name]
		if game.owned[slot]:
			description = "自有 · 当前卖价 %s" % money(game.resale_value(slot))
		elif game.leased[slot]:
			description = "租用中 · 买断 %s" % money(card.price)
		var entry := dialog_choice(content, "%s   ·   %d GB   ·   %s" % [card.name, card.vram, description], game.owned[slot])
		entry.pressed.connect(show_trade.bind(slot))


func show_trade(slot: int) -> void:
	var card: Dictionary = Business.HARDWARE[slot]
	var content := open_dialog(String(card.name) + " · 设备交易", 483)
	content.add_child(paragraph("%d GB 显存 · 基础裸卡吞吐 %d。所有价格和指标均为游戏数值。" % [card.vram, int(card.speed) * 5]))
	ledger_pair(content, "购入价", money(card.price), INK)
	ledger_pair(content, "自有维护费 / 天", money(card.maintenance), MUTED)
	if game.owned[slot]:
		var value := game.resale_value(slot)
		ledger_pair(content, "折旧后卖价", money(value), GREEN, true)
		var sell_button := action("出售设备 · 回收 %s" % money(value), "primary")
		sell_button.disabled = game.finished or not game.jobs[slot].is_empty()
		if not game.jobs[slot].is_empty():
			content.add_child(paragraph("有任务的设备需要等待交付或撤单后才能卖出。", 12, ORANGE))
		sell_button.pressed.connect(apply_trade.bind(slot, false))
		content.add_child(sell_button)
	else:
		var issue := game.purchase_issue(slot)
		var rack_issue := game.device_rack_issue()
		if int(card.rent) > 0:
			ledger_pair(content, "租金 / 天", money(card.rent), MUTED)
		if not issue.is_empty():
			content.add_child(paragraph(issue, 12, ORANGE))
		var buy := action("买断设备" if game.leased[slot] else "购买设备", "primary")
		buy.disabled = not issue.is_empty()
		buy.pressed.connect(apply_trade.bind(slot, true))
		content.add_child(buy)
		if not game.leased[slot] and int(card.rent) > 0 and not game.finished:
			var rental := action("先租用", "default")
			rental.disabled = not rack_issue.is_empty()
			rental.pressed.connect(lease_from_market.bind(slot))
			content.add_child(rental)
		if not game.finished and not game.leased[slot] and not rack_issue.is_empty():
			if issue != rack_issue:
				content.add_child(paragraph(rack_issue, 12, ORANGE))
			if game.racks.size() < game.rack_limit():
				var rack_shop := action("购买机柜", "soft")
				rack_shop.pressed.connect(show_rack_shop)
				content.add_child(rack_shop)
	var back := action("返回显卡市场", "plain")
	back.pressed.connect(show_hardware_market)
	content.add_child(back)


func apply_trade(slot: int, buying: bool) -> void:
	var price := int(Business.HARDWARE[slot].price) if buying else game.resale_value(slot)
	var issue := game.purchase(slot) if buying else game.sell(slot)
	close_dialog()
	var verb := "已买入" if buying else "已出售"
	update_status(issue, "%s %s · %s" % [verb, Business.HARDWARE[slot].name, money(price)])


func lease_from_market(slot: int) -> void:
	close_dialog()
	lease_hardware(slot)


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
		button.disabled = game.finished or index <= game.location or game.delivered < int(offer.deals)
		if index == Business.Site.FULL and game.location < Business.Site.PARK:
			button.disabled = true
			button.tooltip_text = "请先入住园区，再签整机房租约。"
		button.pressed.connect(apply_location.bind(index))
	if game.location == 0:
		content.add_child(paragraph("邻里好感 %d / 100。降到 %d 或更低时，你会被要求搬离，经营结束。" % [
			game.neighbors, Business.EVICTION_THRESHOLD
		], 12, ORANGE))
	elif game.location >= Business.Site.PARK and not game.finished:
		var expansion := action("进入机房招租" if game.location == Business.Site.OWNED else "查看园区扩张", "soft")
		expansion.pressed.connect(show_campus)
		content.add_child(expansion)


func apply_location(index: int) -> void:
	var issue := game.sign_location(index)
	if issue.is_empty():
		selected = {}
	close_dialog()
	update_status(issue, "已签署 %s。场租和电费从今天开始按新协议计费。" % Business.LOCATIONS[index].name)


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
	var content := open_dialog("银行贷款", 504)
	content.add_child(paragraph("每晚按未偿贷款计息，日利率 %.1f%%。净资产计入机房价值和显卡卖价，再扣除贷款本金。" % [Business.INTEREST_RATE * 100.0]))
	ledger_pair(content, "当前贷款", money(game.debt), INK, true)
	ledger_pair(content, "剩余授信", money(Business.CREDIT_LIMIT - game.debt), GREEN)
	if game.property_value() > 0:
		ledger_pair(content, "自有机房账面价值", money(game.property_value()), INK)
	if game.equipment_value() > 0:
		ledger_pair(content, "自有显卡当前估值", money(game.equipment_value()), INK)
	var offers := row(6)
	content.add_child(offers)
	for amount in [50_000, 120_000, 250_000]:
		var button := action("借 " + money(amount), "default")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = game.finished or game.debt + amount > Business.CREDIT_LIMIT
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


func apply_loan(borrowing: bool, amount: int) -> void:
	var issue := game.borrow(amount) if borrowing else game.repay(amount)
	close_dialog()
	update_status(issue, "已借入 %s。" % money(amount) if borrowing else "已还款 %s。" % money(amount))


func dialog_choice(parent: VBoxContainer, label: String, chosen: bool) -> Button:
	var button := action(label, "soft" if chosen else "default")
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 39
	parent.add_child(button)
	return button


func show_help() -> void:
	var content := open_dialog("玩法说明", 505)
	content.add_child(paragraph("开局现金 20 万。第 %d 天月末结算后现金大于 ¥0 即可过关，每天有 %s 固定运营费。" % [
		Business.MAX_DAY, money(Business.OPERATING_COST)
	]))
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


func show_reset() -> void:
	var content := open_dialog("重新开始", 407)
	content.add_child(paragraph("开启新一轮 %d 天经营，当前进度会清空。" % Business.MAX_DAY))
	var confirm := action("开始新一局", "primary")
	confirm.pressed.connect(start_again)
	content.add_child(confirm)


func start_again() -> void:
	close_dialog()
	focused_slot = 0
	game = Business.new()
	selected = {}
	message = ""
	message_is_error = false
	render()


func show_history() -> void:
	var content := open_dialog("月末账单", 469)
	content.add_child(paragraph("经营收支已结算。" if game.month_closed else "以下是已累计的经营收支，第 %d 天结束后统一结算。" % Business.MAX_DAY))
	add_bill_rows(content, game.monthly_bill())
	if game.history.is_empty():
		return
	content.add_child(words("每日记录", 13, INK, true))
	var journal := ScrollContainer.new()
	journal.custom_minimum_size.y = mini(340, game.history.size() * 32)
	journal.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(journal)
	var entries := column(8)
	entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	journal.add_child(entries)
	for index in range(game.history.size() - 1, -1, -1):
		var report := game.history[index]
		var hint := "第 %d 天  ·  %d 单交付  ·  支出 %s" % [report.day, report.completed, money(report.costs)]
		ledger_pair(entries, hint, signed_money(report.net), delta_color(report.net), true)


func show_results() -> void:
	var won := game.won()
	var title := "撑过了 %d 天" % Business.MAX_DAY if won else "本轮经营结束"
	if game.end_reason == "evicted":
		title = "你被要求搬离"
	elif game.end_reason == "insolvent":
		title = "现金周转失败"
	var content := open_dialog(title, 460)
	content.add_child(words("剩余现金 " + money(game.cash), 29, GREEN if won else INK, true))
	content.add_child(paragraph("净资产 %s，已交付 %d 单，完成 %d 个微调项目。剩余贷款 %s。" % [
		money(game.net_worth()), game.delivered, game.trained, money(game.debt)
	]))
	content.add_child(paragraph("知名度 %d / 100 · 公众好感 %d / 100" % [game.awareness, game.public_favor]))
	if game.property_value() > 0:
		content.add_child(paragraph("自有机房账面价值 %s，累计分区租金 %s。" % [
			money(game.property_value()), money(game.tenant_total)
		]))
	if game.end_reason == "evicted":
		content.add_child(paragraph("邻里好感降到 %d。下轮可以开静音、少租设备或提前搬进机房。" % game.neighbors))
	elif not won:
		content.add_child(paragraph("第 %d 天月末结算后现金不足。结算后现金大于 ¥0 才能过关。" % [game.day]))
	var again := action("再玩一局", "primary")
	again.pressed.connect(start_again)
	content.add_child(again)
	var ledger := action("查看账单", "default")
	ledger.pressed.connect(show_history)
	content.add_child(ledger)


func open_dialog(title: String, width: int) -> VBoxContainer:
	close_dialog()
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
	var close_button := action("关闭", "plain")
	close_button.pressed.connect(close_dialog)
	heading.add_child(close_button)
	close_button.call_deferred("grab_focus")
	content.add_child(horizontal_rule())
	return content


func close_dialog() -> void:
	if is_instance_valid(modal):
		remove_child(modal)
		modal.queue_free()
		modal = null


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		close_dialog()


func ledger_pair(parent: VBoxContainer, title: String, value: String, tint: Color, strong := false) -> void:
	var line := row(5)
	parent.add_child(line)
	line.add_child(words(title, 13, INK if strong else MUTED, strong))
	line.add_child(spacer())
	line.add_child(words(value, 18 if strong else 14, tint, true))


func workspace_panel(parent: HBoxContainer, width: int) -> VBoxContainer:
	var surface := panel(WHITE, EDGE, 4)
	parent.add_child(surface)
	if width == 0:
		surface.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		surface.custom_minimum_size.x = width
	var spacing := margin(12, 11, 12, 11)
	surface.add_child(spacing)
	var content := column(8)
	spacing.add_child(content)
	return content


func section_heading(title: String, right: Control) -> HBoxContainer:
	var heading := row(5)
	heading.custom_minimum_size.y = 30
	heading.add_child(words(title, 19, INK, true))
	heading.add_child(spacer())
	heading.add_child(right)
	return heading


func count_chip(text: String) -> PanelContainer:
	return chip(text, MUTED, SOFT)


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
		"primary":
			fill = ORANGE
			border_color = ORANGE
			hover_fill = Color("#873828")
			ink = Color.WHITE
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
		"light":
			target.draw_circle(center, 2.8, color, true, -1, true)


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
