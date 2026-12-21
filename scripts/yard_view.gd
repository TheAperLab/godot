extends Control

signal rack_selected(slot: int)

const Business = preload("res://scripts/business.gd")
const MAP_SIZE := Vector2i(352, 236)
const BACKDROP := Color("#c7e1cd")

var room := PixelRoom.new()
var viewport := SubViewport.new()


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	mouse_exited.connect(_clear_hover)
	viewport.size = MAP_SIZE
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport)
	viewport.add_child(room)
	resized.connect(resize_map)
	resize_map()


func _draw() -> void:
	draw_texture_rect(viewport.get_texture(), Rect2(Vector2.ZERO, size), false)


func resize_map() -> void:
	var scale_factor := minf(size.x / MAP_SIZE.x, size.y / MAP_SIZE.y)
	if scale_factor <= 0.0:
		return
	viewport.size = Vector2i((size / scale_factor).ceil())
	room.position = (Vector2(viewport.size - MAP_SIZE) / 2.0).floor()
	room.queue_redraw()
	queue_redraw()


func show_site(game: Business, order: Dictionary) -> void:
	room.location = game.location
	room.crew = game.crew
	room.day = game.day
	room.traffic = game.daily_traffic()
	room.quiet = game.quiet
	room.tenant_active = game.tenant_days > 0
	room.construction_active = game.construction_days > 0
	room.states.clear()
	room.eligible_slots.clear()
	for slot in range(Business.HARDWARE.size()):
		room.states.append(2 if not game.jobs[slot].is_empty() else 1 if game.device_active(slot) else 0)
		if not order.is_empty() and game.assignment_issue(slot, order).is_empty():
			room.eligible_slots.append(slot)
	room.queue_redraw()


func focus_rack(slot: int) -> void:
	room.selected_slot = slot
	room.queue_redraw()


func _get_tooltip(at_position: Vector2) -> String:
	var slot := rack_at(at_position)
	return Business.HARDWARE[slot].name if slot >= 0 else ""


func rack_at(at_position: Vector2) -> int:
	if not Rect2(Vector2.ZERO, size).has_point(at_position):
		return -1
	return room.slot_at(at_position * Vector2(viewport.size) / size - room.position)


func _gui_input(event: InputEvent) -> void:
	if event is not InputEventMouseMotion and event is not InputEventMouseButton:
		return
	var slot := rack_at(event.position)
	if event is InputEventMouseMotion:
		room.hovered_slot = slot
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if slot >= 0 else CURSOR_ARROW
		room.queue_redraw()
	elif slot >= 0 and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		rack_selected.emit(slot)
		accept_event()


func _clear_hover() -> void:
	room.hovered_slot = -1
	room.queue_redraw()


class PixelRoom extends Node2D:
	const ORIGIN := Vector2(163, 65)
	const RACKS := [
		Vector2(3.0, 0.75), Vector2(4.37, 0.75), Vector2(5.74, 0.75),
		Vector2(3.25, 2.95), Vector2(4.62, 2.95), Vector2(5.99, 2.95),
	]
	const OUTLINE := Color("#37464b")
	const MINT := Color("#96edd0")
	const AMBER := Color("#ffd36f")
	const OFFLINE := Color("#a19388")
	const RACK_COLORS := [
		Color("#3f7771"), Color("#4c7488"), Color("#695e88"),
		Color("#ab764e"), Color("#5d7958"), Color("#8c5d73"),
	]
	const SKINS := [Color("#ffca98"), Color("#d79472"), Color("#d7a984")]
	const UNIFORMS := [Color("#df7853"), Color("#5c97b2"), Color("#b380bb")]

	var states: Array[int] = []
	var eligible_slots: Array[int] = []
	var selected_slot := 0
	var hovered_slot := -1
	var location := 0
	var crew := 0
	var day := 1
	var traffic := 0
	var quiet := false
	var tenant_active := false
	var construction_active := false
	var shift := 0.0
	var tick := 0

	func _process(delta: float) -> void:
		shift += delta
		var next_tick := int(shift * 8.0)
		if next_tick != tick:
			tick = next_tick
			queue_redraw()

	func slot_at(point: Vector2) -> int:
		for slot in range(RACKS.size() - 1, -1, -1):
			var rack: Vector2 = RACKS[slot]
			var height := rack_height(slot)
			var top := project(rack + Vector2(0, 0.74), height)
			var bottom := project(rack + Vector2(0.77, 0.74))
			if Rect2(top - Vector2(2, 2), Vector2(37, bottom.y - top.y + 10)).has_point(point):
				return slot
		return -1

	func _draw() -> void:
		draw_landscape()
		draw_room()
		draw_furnishings()
		for slot in range(3):
			draw_rack(slot)
		draw_operator(Vector2(1.7 + 0.72 * sin(shift * 1.1), 3.25), 0)
		if crew > 0:
			draw_operator(Vector2(2.6 + 1.3 * sin(shift * 0.78), 2.0), 1)
		if crew > 1:
			draw_operator(Vector2(5.65, 1.9 + 0.43 * sin(shift * 1.3)), 2)
		for slot in range(3, RACKS.size()):
			draw_rack(slot)
		draw_planter(Vector2(0.37, 4.47), Color("#eaac7f"))
		draw_planter(Vector2(6.76, 4.42), Color("#c47c5f"))
		draw_entrance()

	func project(point: Vector2, height := 0.0) -> Vector2:
		return (ORIGIN + Vector2((point.x - point.y) * 23.0, (point.x + point.y) * 11.5 - height)).round()

	func flat(origin: Vector2, dimensions: Vector2, height: float, color: Color) -> void:
		polygon(color, [
			project(origin, height),
			project(origin + Vector2(dimensions.x, 0), height),
			project(origin + dimensions, height),
			project(origin + Vector2(0, dimensions.y), height),
		])

	func solid(origin: Vector2, dimensions: Vector2, height: float, color: Color, base := 0.0) -> void:
		var front := origin + Vector2(0, dimensions.y)
		var right := origin + Vector2(dimensions.x, 0)
		var corner := origin + dimensions
		var roof := base + height
		polygon(color.darkened(0.13), [project(front, roof), project(corner, roof), project(corner, base), project(front, base)])
		polygon(color.darkened(0.32), [project(corner, roof), project(right, roof), project(right, base), project(corner, base)])
		flat(origin, dimensions, roof, color.lightened(0.23))

	func face(origin: Vector2, run: Vector2, bottom: float, top: float, color: Color) -> void:
		polygon(color, [project(origin, top), project(origin + run, top), project(origin + run, bottom), project(origin, bottom)])

	func polygon(color: Color, points: Array[Vector2]) -> void:
		draw_colored_polygon(PackedVector2Array(points), color)

	func pixels(position: Vector2, width: int, height: int, color: Color) -> void:
		draw_rect(Rect2(position.floor(), Vector2(width, height)), color)

	func draw_landscape() -> void:
		var evening := day % 5 == 0
		var sky := Color("#bcd9d8") if evening else Color("#c4e1dc")
		var lawn := Color("#a8c68a") if evening else Color("#b6d592")
		var width := get_viewport_rect().size.x as int
		var height := get_viewport_rect().size.y as int
		var left := -position.x
		pixels(-position, width, height, lawn.lerp(BACKDROP, 0.7))
		pixels(-position, width, 49 + int(position.y), sky)
		pixels(Vector2(left, 49), width, 18, sky.lerp(lawn, 0.34))
		pixels(Vector2(left, 67), width, 140, lawn)
		var sun := Color("#ffdfa7") if evening else Color("#fff1b4")
		pixels(Vector2(283, 12), 13, 19, sun)
		pixels(Vector2(280, 15), 19, 13, sun)
		for cloud in [Vector2(36, 19), Vector2(212, 14), Vector2(301, 33)]:
			var offset := Vector2(roundi(sin(shift * 0.18 + cloud.x) * 5), 0)
			pixels(cloud + offset, 38, 4, Color("#eef1d9"))
			pixels(cloud + offset + Vector2(9, -4), 19, 4, Color("#eef1d9"))
			pixels(cloud + offset + Vector2(14, -7), 9, 3, Color("#eef1d9"))
		for building in range(floori(left / 13.0), ceili((left + width) / 13.0)):
			var building_width := 7 + posmod(building * 13, 12)
			var building_height := 4 + posmod(building * 17, 18)
			var building_at := Vector2(building * 13, 67 - building_height)
			pixels(building_at, building_width, building_height, Color("#91b4a7"))
			if building % 3 == 0:
				pixels(building_at + Vector2(2, 3), 3, 2, Color("#c5d4ac"))
		for patch in range(145):
			var x := left + (patch * 131 + 17) % width
			var y := 70 + (patch * 71 + 11) % 143
			var fleck := lawn.lightened(0.16) if patch % 3 == 0 else lawn.darkened(0.08)
			pixels(Vector2(x, y), 1 + patch % 3, 1, fleck)
		flat(Vector2(-1.2, 4.80), Vector2(10.1, 0.62), 0, Color("#e5d5a8"))
		flat(Vector2(7.1, -1.35), Vector2(0.67, 6.8), 0, Color("#e5d5a8"))
		for trunk in [Vector2(33, 93), Vector2(60, 70), Vector2(98, 54), Vector2(317, 74), Vector2(331, 105), Vector2(61, 163)]:
			draw_tree(trunk)
		for flower in [Vector2(74, 143), Vector2(40, 120), Vector2(83, 180), Vector2(193, 215), Vector2(310, 161), Vector2(321, 145), Vector2(43, 153)]:
			pixels(flower, 2, 4, Color("#65835a"))
			pixels(flower - Vector2(1, 2), 4, 3, Color("#f2a68b"))

	func draw_tree(at: Vector2) -> void:
		pixels(at + Vector2(-9, 1), 19, 3, Color("#96b781"))
		pixels(at + Vector2(-2, -9), 4, 13, Color("#8c6d55"))
		pixels(at + Vector2(-10, -21), 21, 12, Color("#6b9974"))
		pixels(at + Vector2(-7, -27), 14, 21, Color("#6b9974"))
		pixels(at + Vector2(-8, -22), 16, 11, Color("#86b86f"))
		pixels(at + Vector2(-5, -26), 10, 13, Color("#9dca83"))
		pixels(at + Vector2(-6, -22), 5, 4, Color("#b3d38a"))

	func draw_room() -> void:
		var home := location == 0
		var floor_color := Color("#f3c991") if home else Color("#ccd6c6")
		var wall := Color("#b6ceae") if home else [Color("#aec6c9"), Color("#b8bfdb"), Color("#93aea8"), Color("#b7c68f")][location - 1] as Color
		var timber := Color("#9f775c") if home else Color("#657e7a")
		flat(Vector2(0.17, 0.20), Vector2(7.32, 5.22), 0, Color("#8aa57b"))
		solid(Vector2(-0.1, -0.1), Vector2(7.43, 5.15), 10, timber, -10)
		for x in range(7):
			for y in range(5):
				var tile := Vector2(x, y)
				var shade := floor_color.darkened(0.06) if (x + y) % 2 == 0 else floor_color
				flat(tile, Vector2(1, 1), 0, shade)
				if home:
					for line in [0.33, 0.67]:
						flat(tile + Vector2(0, line), Vector2(1.0, 0.034), 0, floor_color.darkened(0.12))
					flat(tile + Vector2(0.15, 0.14), Vector2(0.34, 0.028), 0, floor_color.lightened(0.34))
				else:
					flat(tile, Vector2(1, 0.043), 0, floor_color.darkened(0.20))
					flat(tile, Vector2(0.043, 1), 0, floor_color.darkened(0.20))
		flat(Vector2(7, 0), Vector2(0.23, 5), 0, timber.lightened(0.24))
		flat(Vector2(0, 4.96), Vector2(7.22, 0.11), 0, timber.lightened(0.23))
		solid(Vector2(-0.1, -0.1), Vector2(0.17, 5.14), 27, wall.darkened(0.12))
		solid(Vector2(0.07, -0.1), Vector2(7.25, 0.19), 33, wall)
		face(Vector2(0.1, 0.095), Vector2(7.2, 0), 1, 5, timber.lightened(0.37))
		face(Vector2(0.1, 0.095), Vector2(7.2, 0), 28, 29, wall.lightened(0.35))
		face(Vector2(0.075, 0.1), Vector2(0, 4.92), 1, 4, timber.lightened(0.28))
		for index in range(3):
			draw_window(0.5 + index * 2.25, home)
		if not home:
			flat(Vector2(2.6, 2.12), Vector2(4.49, 0.46), 0, Color("#759a98"))
			flat(Vector2(2.65, 2.29), Vector2(4.38, 0.10), 0, AMBER if location >= 3 else Color("#b7dfb3"))
		if tenant_active:
			flat(Vector2(5.86, 2.68), Vector2(1.14, 2.14), 0, Color("#b4abd1"))

	func draw_window(x: float, home: bool) -> void:
		var origin := Vector2(x, 0.12)
		var glass := Color("#7fb9bb") if day % 5 else Color("#849ac4")
		face(origin, Vector2(1.64, 0), 8, 26, OUTLINE)
		face(origin + Vector2(0.07, 0), Vector2(1.49, 0), 10, 24, glass)
		face(origin + Vector2(0.13, 0), Vector2(0.22, 0), 12, 21, glass.lightened(0.3))
		face(origin + Vector2(0.68, 0), Vector2(0.07, 0), 9, 25, OUTLINE.lightened(0.15))
		face(origin + Vector2(0.06, 0), Vector2(1.52, 0), 13, 14, OUTLINE.lightened(0.15))
		face(origin + Vector2(-0.05, 0.025), Vector2(1.73, 0), 7, 9, Color("#ead4ae"))
		if home:
			face(origin, Vector2(0.15, 0), 10, 25, Color("#d99479"))
			face(origin + Vector2(1.49, 0), Vector2(0.15, 0), 10, 25, Color("#d99479"))

	func draw_furnishings() -> void:
		var wood := Color("#c78f61") if location == 0 else Color("#729592")
		var rug := Color("#ce8d70") if location == 0 else Color("#91a799")
		flat(Vector2(0.43, 1.15), Vector2(2.17, 2.86), 0, rug.darkened(0.20))
		flat(Vector2(0.51, 1.23), Vector2(2.01, 2.70), 0, rug)
		for stripe in [1.36, 3.59, 3.76]:
			flat(Vector2(0.59, stripe), Vector2(1.85, 0.065), 0, rug.lightened(0.47))
		var desk := Vector2(0.45, 0.65)
		for leg in [Vector2(0, 0), Vector2(1.83, 0), Vector2(0, 0.68), Vector2(1.83, 0.68)]:
			solid(desk + leg, Vector2(0.13, 0.13), 11, wood.darkened(0.3))
		solid(desk, Vector2(1.96, 0.82), 4, wood, 10)
		solid(desk + Vector2(0.25, 0.18), Vector2(0.62, 0.20), 3, OUTLINE, 14)
		solid(desk + Vector2(0.27, 0.05), Vector2(0.58, 0.09), 10, OUTLINE, 17)
		face(desk + Vector2(0.32, 0.15), Vector2(0.47, 0), 19, 25, Color("#91d6bb"))
		face(desk + Vector2(0.36, 0.155), Vector2(0.32, 0), 20, 21, Color("#e2edb2"))
		solid(desk + Vector2(0.32, 0.47), Vector2(0.50, 0.18), 2, Color("#ded7b7"), 14)
		solid(desk + Vector2(1.45, 0.38), Vector2(0.24, 0.25), 4, Color("#d27c69"), 14)
		solid(Vector2(1.06, 1.80), Vector2(0.13, 0.13), 7, OUTLINE)
		solid(Vector2(0.91, 1.66), Vector2(0.43, 0.44), 4, Color("#889a6d"), 6)
		solid(Vector2(0.91, 1.99), Vector2(0.43, 0.11), 8, Color("#889a6d"), 9)
		var cabinet := Vector2(0.29, 2.58)
		solid(cabinet, Vector2(0.65, 1.18), 12, wood.darkened(0.12))
		for book in range(4):
			solid(cabinet + Vector2(0.14 + book * 0.11, 0.17), Vector2(0.09, 0.33), 4 + book % 3, RACK_COLORS[book], 12)
		draw_planter(Vector2(0.32, 0.26), Color("#ebc18a"))
		if location >= 2:
			solid(Vector2(6.89, 0.39), Vector2(0.29, 1.1), 17, Color("#8299a1"))
			face(Vector2(6.92, 1.50), Vector2(0.22, 0), 10, 14, MINT)
		if construction_active:
			flat(Vector2(2.49, 3.92), Vector2(0.82, 0.67), 0, Color("#eabf6a"))
			solid(Vector2(2.65, 4.03), Vector2(0.46, 0.40), 8, Color("#d99259"))
			solid(Vector2(2.73, 4.08), Vector2(0.22, 0.24), 6, Color("#e6b676"), 8)

	func draw_planter(origin: Vector2, pot: Color) -> void:
		solid(origin, Vector2(0.4, 0.37), 6, pot)
		solid(origin + Vector2(-0.035, -0.035), Vector2(0.47, 0.44), 2, pot.lightened(0.21), 5)
		var at := project(origin + Vector2(0.2, 0.19), 7)
		pixels(at + Vector2(-1, -10), 2, 10, Color("#467660"))
		pixels(at + Vector2(-6, -10), 6, 3, Color("#79a660"))
		pixels(at + Vector2(1, -13), 5, 4, Color("#83b074"))
		pixels(at + Vector2(-2, -17), 4, 7, Color("#6f9c64"))
		pixels(at + Vector2(-5, -6), 5, 3, Color("#578e67"))

	func rack_height(slot: int) -> float:
		return 23.0 + float(slot % 3) * 3.0 + (4.0 if slot >= 3 else 0.0)

	func draw_rack(slot: int) -> void:
		var origin: Vector2 = RACKS[slot]
		var state := states[slot] if slot < states.size() else 0
		var accent := AMBER if state == 2 else MINT if state == 1 else OFFLINE
		var shell := RACK_COLORS[slot].lerp(Color("#8d9b91"), 0.57) if state == 0 else RACK_COLORS[slot] as Color
		if eligible_slots.has(slot):
			flat(origin - Vector2(0.20, 0.18), Vector2(1.26, 1.25), 0, Color("#428878"))
			flat(origin - Vector2(0.13, 0.11), Vector2(1.12, 1.11), 0, MINT)
		if slot == selected_slot or slot == hovered_slot:
			var focus := Color("#fff2aa") if slot == selected_slot else Color("#f5eed1")
			flat(origin - Vector2(0.14, 0.12), Vector2(1.15, 1.14), 0, focus)
		flat(origin + Vector2(0.04, 0.08), Vector2(0.89, 0.89), 0, Color("#596559a6"))
		var total_height := rack_height(slot)
		solid(origin, Vector2(0.77, 0.74), total_height, shell)
		flat(origin + Vector2(0.14, 0.12), Vector2(0.46, 0.45), total_height + 0.2, shell.darkened(0.11))
		var front := origin + Vector2(0.02, 0.745)
		face(front, Vector2(0.73, 0), 1, total_height - 1, OUTLINE.darkened(0.12))
		for tray in range(4):
			var elevation := 3.0 + tray * (total_height - 5.0) / 4.0
			face(front + Vector2(0.04, 0.004), Vector2(0.62, 0), elevation, elevation + 3, shell.lightened(0.13))
			face(front + Vector2(0.09, 0.008), Vector2(0.30, 0), elevation + 0.4, elevation + 1.35, OUTLINE)
			var lit := accent
			if state == 2 and (tray + tick) % 4 == 0:
				lit = accent.darkened(0.43)
			face(front + Vector2(0.51, 0.014), Vector2(0.085, 0), elevation + 0.1, elevation + 2, lit)
		var marker := project(origin + Vector2(0.37, 0.89))
		pixels(marker + Vector2(-3, 1), 7, 4, OUTLINE)
		pixels(marker + Vector2(-2, 2), 5, 2, accent)
		if state == 2 and not quiet:
			var pulse := (tick + slot * 3) % 12
			if pulse < 8:
				var vapor := project(origin + Vector2(0.35, 0.35), total_height + 4 + pulse)
				pixels(vapor, 3, 2, Color("#fff1b8"))
				pixels(vapor + Vector2(5, -4), 2, 2, Color("#ffe6a8"))

	func draw_operator(origin: Vector2, worker: int) -> void:
		var step := tick % 4
		var at := project(origin) + Vector2(0, -1 if step % 2 else 0)
		var shirt: Color = UNIFORMS[worker]
		var skin: Color = SKINS[worker]
		pixels(at + Vector2(-6, 0), 12, 3, Color("#67695982"))
		pixels(at + Vector2(-4, -4), 8, 4, OUTLINE)
		pixels(at + Vector2(-4, -3), 3, 4 if step < 2 else 3, OUTLINE)
		pixels(at + Vector2(1, -3), 3, 3 if step < 2 else 4, OUTLINE)
		pixels(at + Vector2(-5, -11), 10, 8, shirt.darkened(0.24))
		pixels(at + Vector2(-4, -11), 8, 6, shirt)
		pixels(at + Vector2(4, -9), 3, 3, skin)
		pixels(at + Vector2(-5, -19), 10, 7, OUTLINE)
		pixels(at + Vector2(-4, -18), 9, 7, skin)
		pixels(at + Vector2(-5, -20), 10, 4, Color("#564f51"))
		pixels(at + Vector2(-5, -17), 3, 3, Color("#564f51"))
		pixels(at + Vector2(2, -16), 1, 1, OUTLINE)

	func draw_entrance() -> void:
		solid(Vector2(1.75, 4.98), Vector2(1.24, 0.42), 3, Color("#d0b38a"), -4)
		flat(Vector2(1.83, 4.43), Vector2(1.08, 0.44), 0, Color("#7a9c7d"))
		for index in range(mini(traffic, 2)):
			draw_operator(Vector2(2.18 + index * 0.52, 5.54 + index * 0.29), index + 1)
