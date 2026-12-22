extends Control

signal rack_selected(slot: int)

const Business = preload("res://scripts/business.gd")
const MAP_SIZE := Vector2i(352, 236)
const BACKDROP := Color("#cbd0c7")
enum RackState { EMPTY, IDLE, BUSY, RESERVED }

var room := PixelRoom.new()
var viewport := SubViewport.new()
var rack_devices: Array[int] = []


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
	room.rack_limit = game.rack_limit()
	rack_devices.assign(game.racks)
	room.states.clear()
	room.eligible_slots.clear()
	for rack in range(rack_devices.size()):
		var device := rack_devices[rack]
		if device < 0:
			room.states.append(RackState.EMPTY)
			continue
		if game.reserved_for_long_contract(device):
			room.states.append(RackState.RESERVED)
		else:
			room.states.append(RackState.IDLE if game.jobs[device].is_empty() else RackState.BUSY)
		if not order.is_empty() and game.assignment_issue(device, order).is_empty():
			room.eligible_slots.append(rack)
	room.queue_redraw()


func show_celebration() -> void:
	room.celebration = true
	room.queue_redraw()


func focus_device(device: int) -> void:
	room.selected_slot = rack_devices.find(device)
	room.queue_redraw()


func _get_tooltip(at_position: Vector2) -> String:
	var rack := rack_at(at_position)
	if rack < 0:
		return ""
	if rack >= rack_devices.size():
		return "购买机柜"
	if rack_devices[rack] < 0:
		return "空机柜"
	var device: String = Business.HARDWARE[rack_devices[rack]].name
	return device + " · 长约专用" if room.states[rack] == RackState.RESERVED else device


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
	const OUTLINE := Color("#343a40")
	const CURB := Color("#c3c7bb")
	const PAVEMENT := Color("#a4aca6")
	const LAWN := Color("#84a867")
	const MINT := Color("#96edd0")
	const AMBER := Color("#ffd36f")
	const LAVENDER := Color("#d8aaff")
	const OFFLINE := Color("#a19388")
	const RACK_COLORS := [
		Color("#3f7771"), Color("#4c7488"), Color("#695e88"),
		Color("#ab764e"), Color("#5d7958"), Color("#8c5d73"),
	]
	const SKINS := [Color("#f4c693"), Color("#c98e69"), Color("#edb38a")]
	const HAIR := [Color("#674536"), Color("#2d4c5a"), Color("#874f3f")]
	const UNIFORMS := [Color("#c76445"), Color("#487fa1"), Color("#9b6e9e")]
	const CHARACTER := [
		".....#####........",
		"...##hhHHH##......",
		"..#hhhHHHHHH#.....",
		"..#hhHHHHHHHH#....",
		".#hHHHHHHHHHH#....",
		".#HHH##hHHHH#s#...",
		".#HH#sshH##ssS#...",
		".#HH#sss##ssls#...",
		".#H#ssssessels#...",
		".#HH#sssssssS#....",
		"..##sssslSSS#.....",
		"...#s#SssSS#......",
		"....##SSS##.......",
		".....#wS##........",
		"....#jjwwj##......",
		"...#jjjjjjjk#.....",
		"...#jjkjjkjk#.....",
		"..#jjkjjjkkk#.....",
		"..#jj#jjjj#S#.....",
		"..#ss#jjjj#s#.....",
		"...##jjjjkk##.....",
		"....#jkbkk#.......",
		"....#ppppp#.......",
		"....#pp#pp#.......",
		"....#pp#pp#.......",
		"...#pp##pp#.......",
		"...###.####.......",
	]

	var states: Array[int] = []
	var rack_limit := Business.HOME_RACK_LIMIT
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
	var celebration := false
	var shift := 0.0
	var tick := 0
	var sprites: Array[ImageTexture] = []

	func _ready() -> void:
		for worker in range(UNIFORMS.size()):
			sprites.append(make_character(worker, false))
			sprites.append(make_character(worker, true))

	func _process(delta: float) -> void:
		shift += delta
		var next_tick := int(shift * 8.0)
		if next_tick != tick:
			tick = next_tick
			queue_redraw()

	func slot_at(point: Vector2) -> int:
		for slot in range(rack_limit - 1, -1, -1):
			var rack: Vector2 = RACKS[slot]
			if slot >= states.size():
				var offset := (point - project(rack + Vector2(0.38, 0.38))).abs()
				if offset.x / 21.0 + offset.y / 11.0 <= 1.0:
					return slot
				continue
			var height := rack_height(slot)
			var top := project(rack + Vector2(0, 0.74), height)
			var bottom := project(rack + Vector2(0.77, 0.74))
			if Rect2(top - Vector2(2, 2), Vector2(37, bottom.y - top.y + 10)).has_point(point):
				return slot
		return -1

	func _draw() -> void:
		if celebration:
			draw_celebration()
			return
		draw_landscape()
		draw_room()
		for slot in range(states.size(), rack_limit):
			draw_rack_plot(slot)
		draw_furnishings()
		for slot in range(mini(3, states.size())):
			draw_rack(slot)
		draw_operator(Vector2(1.7 + 0.72 * sin(shift * 1.1), 3.25), 0)
		if crew > 0:
			draw_operator(Vector2(2.6 + 1.3 * sin(shift * 0.78), 2.0), 1)
		if crew > 1:
			draw_operator(Vector2(5.65, 1.9 + 0.43 * sin(shift * 1.3)), 2)
		for slot in range(3, states.size()):
			draw_rack(slot)
		draw_planter(Vector2(0.37, 4.47), Color("#eaac7f"))
		draw_planter(Vector2(6.76, 4.42), Color("#c47c5f"))
		draw_entrance()
		for x_position in [0.03, 0.64, 1.25, 3.46, 4.13, 4.79, 5.44, 6.10, 6.78, 7.46]:
			draw_shrub(Vector2(x_position, 5.45), 0.76)

	func draw_celebration() -> void:
		var bronze := Color("#aa633a")
		var gold := Color("#ffcf75")
		var wall := Color("#48665f")
		draw_rect(Rect2(-position, get_viewport_rect().size), Color("#203e3a"))
		solid(Vector2(0.0, -0.45), Vector2(8.1, 6.7), 8, Color("#68665d"), -8)
		for x in range(8):
			for y in range(6):
				var shade := Color("#819388") if (x + y) % 2 == 0 else Color("#778b81")
				flat(Vector2(x, y), Vector2(0.95, 0.95), 0, shade)
		solid(Vector2(0.0, -0.4), Vector2(8.1, 0.44), 56, wall)
		solid(Vector2(0.0, 0.04), Vector2(0.38, 3.4), 56, wall)
		for panel in range(6):
			var start := Vector2(0.62 + panel * 1.15, 0.05)
			face(start, Vector2(0.82, 0), 20, 48, Color("#234347"))
			for bar in range(3):
				var offset := Vector2(0.12 + 0.2 * bar, 0.01)
				var height := float(3 + (panel * 7 + bar * 5) % 15)
				face(start + offset, Vector2(0.11, 0), 25, 25 + height, MINT.darkened(0.16))
		solid(Vector2(1.0, 0.53), Vector2(5.65, 3.5), 8, Color("#946749"))
		flat(Vector2(1.25, 0.78), Vector2(5.15, 2.95), 8, Color("#a84d50"))
		solid(Vector2(2.7, 1.1), Vector2(2.21, 1.66), 9, Color("#714b36"), 8)
		var bell := project(Vector2(3.8, 1.95), 17)
		pixels(bell + Vector2(-23, -40), 5, 40, bronze)
		pixels(bell + Vector2(18, -40), 5, 40, bronze)
		pixels(bell + Vector2(-23, -42), 46, 5, gold)
		pixels(bell + Vector2(-2, -40), 4, 8, gold)
		var chime := Vector2(2 * ((tick % 8) - 4) if tick % 24 < 8 else 0, 0)
		polygon(bronze, [bell + chime + Vector2(-16, -8), bell + chime + Vector2(-11, -19), bell + chime + Vector2(-8, -31), bell + chime + Vector2(8, -31), bell + chime + Vector2(11, -19), bell + chime + Vector2(16, -8)])
		pixels(bell + chime + Vector2(-7, -29), 6, 16, gold)
		pixels(bell + chime + Vector2(-16, -10), 32, 4, gold)
		pixels(bell + chime + Vector2(-2, -6), 4, 5, bronze)
		for guest in range(5):
			var at := project(Vector2(1.2 + guest * 1.22, 3.33), 8)
			draw_texture(sprites[2 * (guest % 3)], at - Vector2(9, 26))
		for piece in range(35):
			var at := Vector2(51 + 51 * piece % 244, 24 + (piece * 19 + tick * (1 + piece % 2)) % 143)
			var colors := [gold, MINT, Color("#ed916c")]
			pixels(at, 2 + piece % 2, 2, colors[piece % colors.size()])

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
		var vertices := PackedVector2Array()
		var twice_area := 0.0
		var previous: Vector2 = points.back()
		for point in points:
			if point != previous:
				vertices.append(point)
				twice_area += previous.cross(point)
			previous = point
		if vertices.size() >= 3 and absf(twice_area) > 0.0:
			draw_colored_polygon(vertices, color)

	func pixels(at: Vector2, width: int, height: int, color: Color) -> void:
		draw_rect(Rect2(at.floor(), Vector2(width, height)), color)

	func draw_landscape() -> void:
		var paved := Color("#737d83") if day % 5 == 0 else Color("#8a9290")
		var bounds := get_viewport_rect().size
		draw_rect(Rect2(-position, bounds), paved)
		for speck in range(140):
			var at := Vector2(speck * 131 % int(bounds.x), speck * 43 % int(bounds.y)) - position
			pixels(at, 1 + speck % 2, 1, paved.lightened(0.10) if speck % 3 == 0 else paved.darkened(0.06))

		for marker in range(-6, 9):
			flat(Vector2(marker * 1.35, 7.35), Vector2(0.65, 0.08), 0, Color("#e4e0bb"))
			flat(Vector2(9.45, marker * 1.35), Vector2(0.08, 0.65), 0, Color("#e4e0bb"))
		for stripe in range(6):
			flat(Vector2(7.99, 5.73 + stripe * 0.30), Vector2(2.48, 0.16), 0, Color("#e6e9db"))
		flat(Vector2(-4.5, 5.73), Vector2(12.6, 0.15), 0, Color("#646f74"))
		flat(Vector2(8.03, -5.5), Vector2(0.15, 11.40), 0, Color("#646f74"))
		solid(Vector2(-0.89, -0.79), Vector2(8.93, 6.57), 3, CURB, -3)
		flat(Vector2(-0.75, -0.65), Vector2(8.65, 6.31), 0, PAVEMENT)
		for slab in range(13):
			flat(Vector2(-0.78 + slab * 0.68, 5.02), Vector2(0.025, 0.62), 0, Color("#86918a"))
		for slab in range(9):
			flat(Vector2(7.30, -0.53 + slab * 0.69), Vector2(0.59, 0.027), 0, Color("#86918a"))
		flat(Vector2(-0.71, 5.05), Vector2(2.31, 0.55), 0, LAWN)
		flat(Vector2(3.18, 5.05), Vector2(4.68, 0.55), 0, LAWN)
		flat(Vector2(7.32, 0.15), Vector2(0.49, 4.56), 0, LAWN)

		draw_neighbor(Vector2(-5.55, -0.28), Vector2(2.76, 2.05), Color("#bfaa94"), Color("#855f53"), 47)
		draw_neighbor(Vector2(-3.30, -2.45), Vector2(3.32, 1.45), Color("#adbbb7"), Color("#536d70"))
		draw_neighbor(Vector2(1.24, -5.72), Vector2(3.24, 2.18), Color("#c4b59d"), Color("#746f88"), 48)
		draw_neighbor(Vector2(4.35, -3.93), Vector2(3.05, 2.58), Color("#cec5a7"), Color("#6b8590"))
		draw_neighbor(Vector2(10.82, 0.48), Vector2(3.08, 2.32), Color("#adbec2"), Color("#536f78"), 48)
		var garden := Vector2(0.66, -3.34)
		solid(garden, Vector2(2.9, 1.37), 3, CURB, -3)
		flat(garden + Vector2(0.08, 0.08), Vector2(2.73, 1.20), 0, LAWN)
		flat(garden + Vector2(0.73, 0.12), Vector2(0.70, 1.11), 0, Color("#d6c7a9"))
		draw_tree(garden + Vector2(0.37, 0.91))
		draw_tree(garden + Vector2(2.33, 0.72))
		solid(garden + Vector2(1.58, 0.91), Vector2(0.55, 0.2), 5, Color("#a97856"))
		for stop in [Vector2(-2.12, 0.05), Vector2(-2.12, 1.48), Vector2(-2.12, 2.9)]:
			flat(stop, Vector2(1.25, 0.048), 0, Color("#d9d9bf"))
		draw_vehicle(Vector2(-2.04, 0.23), Color("#d3c9a8"))
		draw_vehicle(Vector2(-2.03, 1.67), Color("#6c9ca7"))
		draw_vehicle(Vector2(4.95, 6.18), Color("#aa7765"))
		draw_vehicle(Vector2(8.54, 2.44), Color("#d1b68f"))
		solid(Vector2(-0.64, -0.67), Vector2(8.37, 0.25), 5, Color("#acb5ac"))
		for x_position in [0.24, 2.46, 4.04, 6.26]:
			draw_shrub(Vector2(x_position, -0.86), 0.65)
		draw_street_light(Vector2(-0.70, 4.19))
		draw_street_light(Vector2(7.65, 0.43))
		draw_street_light(Vector2(10.58, 4.89))
		draw_tree(Vector2(-2.85, 3.04))
		draw_tree(Vector2(10.72, 3.48))
		draw_shrub(Vector2(1.25, 8.01), 0.82)
		draw_shrub(Vector2(4.46, 8.42), 0.84)
		draw_shrub(Vector2(5.18, 8.42), 0.84)
		draw_shop(Vector2(0.29, 8.25), Color("#e0c9a3"), Color("#aa6655"))
		draw_shop(Vector2(11.10, 4.52), Color("#cfd5b1"), Color("#657e68"))
		draw_neighbor(Vector2(4.06, 8.65), Vector2(3.24, 2.15), Color("#c9b79d"), Color("#88736d"), 39)

	func draw_neighbor(origin: Vector2, dimensions: Vector2, plaster: Color, roof: Color, wall_height := 36) -> void:
		solid(origin - Vector2(0.18, 0.12), dimensions + Vector2(0.37, 0.37), 4, CURB, -4)
		solid(origin, dimensions, wall_height, plaster)
		var edge := origin - Vector2(0.10, 0.10)
		var eaves := dimensions + Vector2(0.21, 0.21)
		solid(edge, eaves, 5, roof, wall_height - 1)
		for row in range(1, roundi(eaves.y / 0.16)):
			var offset := float(row) * 0.16
			flat(edge + Vector2(0.05, offset), Vector2(eaves.x - 0.1, 0.05), wall_height + 4, roof.darkened(0.22))
		var front := origin + Vector2(0.22, dimensions.y + 0.01)
		face(front, Vector2(dimensions.x - 0.44, 0), 5, wall_height - 6, plaster.lightened(0.23))
		var window_count := floori((dimensions.x - 0.44) / 0.78)
		for sill in ([9, 28] if wall_height >= 42 else [10]):
			for window in range(window_count):
				var start := front + Vector2(window * 0.78 + 0.12, 0.01)
				face(start, Vector2(0.61, 0), sill, sill + 12, OUTLINE)
				face(start + Vector2(0.06, 0.01), Vector2(0.50, 0), sill + 1, sill + 11, Color("#9ac5cf"))
				face(start + Vector2(0.11, 0.015), Vector2(0.15, 0), sill + 2, sill + 10, Color("#d4e4dc"))
				face(start + Vector2(-0.03, 0.02), Vector2(0.66, 0), sill - 2, sill, Color("#dce3d4"))
		var corner := origin + Vector2(dimensions.x + 0.01, 0.32)
		face(corner, Vector2(0, 0.48), 9, 21, OUTLINE)
		face(corner + Vector2(0.01, 0.05), Vector2(0, 0.38), 10, 20, Color("#82aeb7"))

	func draw_shop(origin: Vector2, plaster: Color, awning: Color) -> void:
		var size := Vector2(2.84, 1.74)
		solid(origin - Vector2(0.27, 0.19), size + Vector2(0.65, 0.78), 3, CURB, -3)
		solid(origin, size, 23, plaster)
		solid(origin - Vector2(0.08, 0.08), size + Vector2(0.16, 0.16), 4, awning.darkened(0.16), 22)
		flat(origin + Vector2(0.09, 0.09), size - Vector2(0.18, 0.18), 26, plaster.darkened(0.24))
		solid(origin + Vector2(0.28, 0.22), Vector2(0.56, 0.52), 5, Color("#87949a"), 26)
		var storefront := origin + Vector2(0.16, size.y + 0.01)
		face(storefront, Vector2(1.56, 0), 4, 15, OUTLINE)
		face(storefront + Vector2(0.07, 0.01), Vector2(1.43, 0), 5, 14, Color("#9ab9b6"))
		face(storefront + Vector2(0.58, 0.02), Vector2(0.05, 0), 5, 15, Color("#e9d3a9"))
		face(storefront + Vector2(1.73, 0.02), Vector2(0.63, 0), 0, 15, OUTLINE)
		face(storefront + Vector2(1.82, 0.03), Vector2(0.44, 0), 3, 14, Color("#88abb2"))
		for stripe in range(9):
			var tint := awning if stripe % 2 == 0 else Color("#f1dcaa")
			var start := storefront + Vector2(stripe * 0.268, 0)
			var end := start + Vector2(0.268, 0)
			polygon(tint, [project(start, 18), project(end, 18), project(end + Vector2(0, 0.36), 14), project(start + Vector2(0, 0.36), 14)])
			face(start + Vector2(0, 0.36), Vector2(0.268, 0), 12, 14, tint.darkened(0.17))
		draw_planter(storefront + Vector2(2.48, 0.13), Color("#ad7d53"))

	func draw_vehicle(origin: Vector2, paint: Color) -> void:
		flat(origin + Vector2(0.05, 0.06), Vector2(1.42, 0.96), 0, Color("#4b555c88"))
		for offset in [Vector2(0.18, 0.02), Vector2(1.06, 0.02), Vector2(0.18, 0.68), Vector2(1.06, 0.68)]:
			solid(origin + offset, Vector2(0.23, 0.18), 4, OUTLINE)
		solid(origin, Vector2(1.43, 0.83), 7, paint, 2)
		solid(origin + Vector2(0.20, 0.04), Vector2(0.78, 0.75), 8, paint, 9)
		var side := origin + Vector2(0.25, 0.798)
		face(side, Vector2(0.62, 0), 10, 15, OUTLINE)
		face(side + Vector2(0.06, 0.007), Vector2(0.19, 0), 11, 14, Color("#b1c6c8"))
		face(side + Vector2(0.34, 0.008), Vector2(0.22, 0), 11, 14, Color("#8eaab0"))
		var windshield := origin + Vector2(1.0, 0.14)
		face(windshield, Vector2(0, 0.55), 10, 15, Color("#667d86"))
		face(origin + Vector2(1.438, 0.09), Vector2(0, 0.18), 4, 7, Color("#fcdf9a"))
		face(origin + Vector2(1.438, 0.57), Vector2(0, 0.18), 4, 7, Color("#fcdf9a"))

	func draw_shrub(origin: Vector2, spread: float) -> void:
		var at := project(origin)
		var radius := roundi(10.0 * spread)
		pixels(at + Vector2(-radius - 1, 1), radius * 2 + 3, 3, Color("#586f5399"))
		pixels(at + Vector2(-radius, -5), radius * 2, 8, Color("#42694d"))
		pixels(at + Vector2(-radius + 2, -8), radius * 2 - 4, 11, Color("#42694d"))
		pixels(at + Vector2(-radius + 1, -4), radius * 2 - 2, 6, Color("#6d9e55"))
		pixels(at + Vector2(-radius + 3, -7), radius * 2 - 6, 7, Color("#80af5e"))
		pixels(at + Vector2(-radius + 4, -6), radius - 2, 3, Color("#a1c673"))
		pixels(at + Vector2(2, -3), 3, 2, Color("#a1c673"))
		pixels(at + Vector2(-radius + 1, 0), 2, 1, Color("#accb7a"))

	func draw_tree(origin: Vector2) -> void:
		var at := project(origin)
		pixels(at + Vector2(-9, 1), 21, 4, Color("#51694e85"))
		pixels(at + Vector2(-3, -13), 6, 17, Color("#675b47"))
		pixels(at + Vector2(-1, -13), 2, 15, Color("#a48b66"))
		pixels(at + Vector2(-12, -26), 25, 15, Color("#48674d"))
		pixels(at + Vector2(-8, -31), 16, 23, Color("#48674d"))
		pixels(at + Vector2(-10, -25), 21, 12, Color("#709b58"))
		pixels(at + Vector2(-7, -29), 15, 13, Color("#85ab64"))
		pixels(at + Vector2(-5, -27), 8, 6, Color("#a4c37a"))
		pixels(at + Vector2(-9, -21), 4, 4, Color("#9bbb70"))
		pixels(at + Vector2(3, -17), 5, 3, Color("#89a75f"))

	func draw_street_light(origin: Vector2) -> void:
		var at := project(origin)
		pixels(at + Vector2(0, 0), 9, 2, Color("#63716b88"))
		pixels(at + Vector2(-2, -23), 3, 25, OUTLINE)
		pixels(at + Vector2(-1, -22), 1, 22, Color("#b9c9c3"))
		pixels(at + Vector2(-1, -24), 9, 3, OUTLINE)
		pixels(at + Vector2(2, -23), 6, 2, Color("#f8e1a4"))

	func draw_room() -> void:
		var home := location == Business.Site.HOME
		var floor_color := Color("#d7ae79") if home else Color("#ccd6c6")
		var wall := Color("#dabe8e") if home else [Color("#aec6c9"), Color("#b8bfdb"), Color("#93aea8"), Color("#b7c68f")][location - 1] as Color
		var timber := Color("#967354") if home else Color("#657e7a")
		flat(Vector2(0.15, 0.14), Vector2(7.42, 5.30), 0, Color("#65766e99"))
		solid(Vector2(-0.1, -0.1), Vector2(7.43, 5.15), 10, timber, -10)
		if home:
			draw_floorboards(floor_color)
		else:
			for x in range(7):
				for y in range(5):
					var tile := Vector2(x, y)
					var shade := floor_color.darkened(0.06) if (x + y) % 2 == 0 else floor_color
					flat(tile, Vector2(1, 1), 0, shade)
					flat(tile, Vector2(1, 0.043), 0, floor_color.darkened(0.20))
					flat(tile, Vector2(0.043, 1), 0, floor_color.darkened(0.20))
		flat(Vector2(7, 0), Vector2(0.23, 5), 0, timber.lightened(0.24))
		flat(Vector2(0, 4.96), Vector2(7.22, 0.11), 0, timber.lightened(0.23))
		solid(Vector2(-0.13, -0.12), Vector2(0.20, 5.18), 30, wall.darkened(0.05))
		solid(Vector2(0.07, -0.12), Vector2(7.25, 0.22), 35, wall)
		var across := Vector2(7.21, 0)
		var along := Vector2(0, 4.91)
		if home:
			face(Vector2(0.10, 0.104), across, 0, 13, Color("#bd9562"))
			face(Vector2(0.074, 0.1), along, 0, 13, Color("#b38658"))
			for board in range(1, 16):
				face(Vector2(board * 0.46, 0.107), Vector2(0.035, 0), 3, 12, Color("#91714f"))
			for board in range(1, 10):
				face(Vector2(0.078, board * 0.47), Vector2(0, 0.035), 3, 12, Color("#8e6c4d"))
			face(Vector2(0.10, 0.111), across, 12, 14, wall.lightened(0.28))
			face(Vector2(0.082, 0.1), along, 12, 14, wall.lightened(0.2))
		face(Vector2(0.10, 0.115), across, 1, 3, timber)
		face(Vector2(0.084, 0.1), along, 1, 3, timber.darkened(0.14))
		face(Vector2(0.10, 0.118), across, 33, 35, timber.lightened(0.4))
		face(Vector2(0.085, 0.1), along, 28, 30, timber.lightened(0.35))
		for index in range(3):
			draw_window(0.49 + index * 2.25, home)
		draw_wall_detail(home)
		if not home:
			flat(Vector2(2.6, 2.12), Vector2(4.49, 0.46), 0, Color("#759a98"))
			flat(Vector2(2.65, 2.29), Vector2(4.38, 0.10), 0, AMBER if location >= 3 else Color("#b7dfb3"))
		if tenant_active:
			flat(Vector2(5.86, 2.68), Vector2(1.14, 2.14), 0, Color("#b4abd1"))

	func draw_floorboards(color: Color) -> void:
		flat(Vector2.ZERO, Vector2(7, 5), 0, color.darkened(0.21))
		for row in range(19):
			var y := float(row) * 0.26
			var offset := float(row % 3) * 0.48
			for plank in range(-1, 5):
				var start := maxf(0, plank * 1.49 + offset)
				var end := minf(7, (plank + 1) * 1.49 + offset - 0.034)
				if end <= start:
					continue
				var board := color.lightened(float(posmod(row * 13 + plank * 7, 8)) * 0.025)
				flat(Vector2(start, y), Vector2(end - start, 0.218), 0, board)
				flat(Vector2(start + 0.04, y + 0.034), Vector2(maxf(0, end - start - 0.07), 0.04), 0, board.lightened(0.31))
				if end - start > 0.54:
					flat(Vector2(start + 0.33, y + 0.13), Vector2(0.16, 0.024), 0, board.darkened(0.11))

	func draw_window(x: float, home: bool) -> void:
		var origin := Vector2(x, 0.125)
		var glass := Color("#91c3cc") if day % 5 else Color("#8196b3")
		var frame := Color("#7c6655") if home else OUTLINE
		face(origin, Vector2(1.61, 0), 13, 31, frame)
		face(origin + Vector2(0.06, 0.004), Vector2(1.49, 0), 14, 30, Color("#dedcc5"))
		face(origin + Vector2(0.13, 0.008), Vector2(1.35, 0), 15, 29, glass)
		face(origin + Vector2(0.29, 0.012), Vector2(0.14, 0), 16, 28, glass.lightened(0.36))
		face(origin + Vector2(0.77, 0.015), Vector2(0.065, 0), 14, 30, frame.lightened(0.34))
		face(origin + Vector2(0.11, 0.019), Vector2(1.4, 0), 18, 19, Color("#dedcc5"))
		face(origin + Vector2(-0.06, 0.026), Vector2(1.72, 0), 12, 14, Color("#ebdfbb"))

	func draw_wall_detail(home: bool) -> void:
		var side := Vector2(0.086, 1.59)
		face(side, Vector2(0, 1.25), 15, 28, Color("#746453"))
		face(side + Vector2(0.004, 0.06), Vector2(0, 1.13), 16, 27, Color("#e5e6d2"))
		var pin_colors := [Color("#aac981"), Color("#e6ad80"), Color("#94b7c4")]
		for paper in range(pin_colors.size()):
			var start := side + Vector2(0.009, 0.17 + 0.33 * paper)
			face(start, Vector2(0, 0.24), 18 + paper % 2, 24, pin_colors[paper])
			face(start + Vector2(0.004, 0.03), Vector2(0, 0.14), 21, 22, Color("#f0e7c8"))
		var clock_at := project(Vector2(0.104, 3.45), 25)
		pixels(clock_at - Vector2(4, 4), 8, 8, Color("#665b4e") if home else OUTLINE)
		pixels(clock_at - Vector2(3, 3), 6, 6, Color("#faf0d2"))
		pixels(clock_at - Vector2(1, 2), 1, 3, OUTLINE)
		pixels(clock_at - Vector2(1, 0), 3, 1, OUTLINE)

	func draw_furnishings() -> void:
		var home := location == Business.Site.HOME
		var wood := Color("#ddc39d") if home else Color("#a2b7b2")
		var rug := Color("#a57966") if home else Color("#879990")
		flat(Vector2(0.46, 1.17), Vector2(2.07, 2.69), 0, rug.darkened(0.32))
		flat(Vector2(0.52, 1.24), Vector2(1.95, 2.55), 0, rug)
		flat(Vector2(0.59, 1.31), Vector2(1.81, 2.41), 0, rug.lightened(0.25))
		flat(Vector2(0.68, 1.40), Vector2(1.62, 2.23), 0, rug)
		for stripe in [1.51, 1.62, 3.39, 3.52]:
			flat(Vector2(0.74, stripe), Vector2(1.51, 0.035), 0, rug.lightened(0.21))
		var desk := Vector2(0.43, 0.63)
		flat(desk + Vector2(0.04, 0.11), Vector2(2.01, 0.86), 0, Color("#524b405e"))
		for leg in [Vector2(0, 0), Vector2(1.83, 0), Vector2(0, 0.68), Vector2(1.83, 0.68)]:
			solid(desk + leg, Vector2(0.12, 0.12), 11, Color("#777b76"))
		solid(desk, Vector2(1.97, 0.82), 3, wood, 10)
		flat(desk + Vector2(0.13, 0.11), Vector2(1.69, 0.6), 13, wood.lightened(0.38))
		draw_terminal(desk + Vector2(0.20, 0.03))
		solid(desk + Vector2(1.15, 0.38), Vector2(0.36, 0.29), 1, Color("#6b9297"), 13)
		flat(desk + Vector2(1.19, 0.41), Vector2(0.31, 0.20), 14, Color("#f9eac5"))
		flat(desk + Vector2(1.22, 0.47), Vector2(0.24, 0.034), 14, Color("#899b99"))
		flat(desk + Vector2(1.24, 0.54), Vector2(0.13, 0.035), 14, Color("#a4aaa0"))
		var lamp := project(desk + Vector2(1.71, 0.23), 13)
		pixels(lamp - Vector2(2, 0), 6, 2, Color("#84786a"))
		pixels(lamp - Vector2(1, 9), 2, 10, OUTLINE)
		pixels(lamp - Vector2(4, 10), 9, 4, Color("#d5aa5d"))
		pixels(lamp - Vector2(3, 7), 7, 2, Color("#ffe3a2"))

		var chair := Vector2(1.05, 1.63)
		flat(chair, Vector2(0.55, 0.55), 0, Color("#635b504f"))
		solid(chair + Vector2(0.20, 0.21), Vector2(0.14, 0.14), 7, OUTLINE)
		solid(chair, Vector2(0.49, 0.49), 3, Color("#77918b"), 7)
		solid(chair + Vector2(0, 0.39), Vector2(0.49, 0.14), 10, Color("#668582"), 9)
		var cabinet := Vector2(0.24, 2.96)
		flat(cabinet, Vector2(0.77, 1.31), 0, Color("#51463966"))
		solid(cabinet, Vector2(0.65, 1.18), 12, wood.darkened(0.28))
		var drawer := cabinet + Vector2(0.04, 1.182)
		for height in [2, 6, 10]:
			face(drawer, Vector2(0.57, 0), height, height + 2, wood.lightened(0.10))
			face(drawer + Vector2(0.20, 0.008), Vector2(0.16, 0), height, height + 1, Color("#595e5b"))
		for book in range(5):
			solid(cabinet + Vector2(0.10 + book * 0.10, 0.16), Vector2(0.085, 0.33), 4 + book % 3, RACK_COLORS[book], 12)
		solid(cabinet + Vector2(0.17, 0.73), Vector2(0.36, 0.29), 2, Color("#ccb887"), 12)
		solid(cabinet + Vector2(0.16, 0.71), Vector2(0.33, 0.27), 1, Color("#e3d7ae"), 14)
		draw_planter(Vector2(0.29, 0.25), Color("#b67652"))
		if location >= Business.Site.PARK:
			solid(Vector2(6.89, 0.39), Vector2(0.29, 1.1), 17, Color("#8299a1"))
			face(Vector2(6.92, 1.50), Vector2(0.22, 0), 10, 14, MINT)
		if construction_active:
			flat(Vector2(2.49, 3.92), Vector2(0.82, 0.67), 0, Color("#eabf6a"))
			solid(Vector2(2.65, 4.03), Vector2(0.46, 0.40), 8, Color("#d99259"))
			solid(Vector2(2.73, 4.08), Vector2(0.22, 0.24), 6, Color("#e6b676"), 8)

	func draw_terminal(origin: Vector2) -> void:
		solid(origin + Vector2(0.10, 0.10), Vector2(0.62, 0.36), 2, Color("#aaa999"), 13)
		solid(origin, Vector2(0.79, 0.40), 12, Color("#dddcc8"), 15)
		var front := origin + Vector2(0.05, 0.406)
		face(front, Vector2(0.69, 0), 17, 26, OUTLINE)
		face(front + Vector2(0.06, 0.008), Vector2(0.57, 0), 18, 25, Color("#669a9e"))
		face(front + Vector2(0.11, 0.012), Vector2(0.32, 0), 22, 23, Color("#b8dfc1"))
		face(front + Vector2(0.11, 0.016), Vector2(0.22, 0), 20, 21, Color("#b8dfc1"))
		solid(origin + Vector2(0.05, 0.49), Vector2(0.68, 0.21), 2, Color("#e3dfce"), 13)
		flat(origin + Vector2(0.11, 0.56), Vector2(0.52, 0.07), 15, Color("#a4aca0"))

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

	func draw_rack_plot(slot: int) -> void:
		var origin: Vector2 = RACKS[slot]
		var highlight := Color("#eee1b5") if slot == hovered_slot else Color("#d6ccb1")
		flat(origin, Vector2(0.76, 0.76), 0, Color("#8c846e"))
		flat(origin + Vector2(0.07, 0.07), Vector2(0.62, 0.62), 0, highlight)
		var at := project(origin + Vector2(0.38, 0.38))
		pixels(at - Vector2(3, 0), 7, 1, OUTLINE)
		pixels(at - Vector2(0, 3), 1, 7, OUTLINE)

	func draw_rack(slot: int) -> void:
		var origin: Vector2 = RACKS[slot]
		var state := states[slot]
		var accent := AMBER if state == RackState.BUSY else MINT if state == RackState.IDLE else OFFLINE
		if state == RackState.RESERVED:
			accent = LAVENDER
		var tint: Color = RACK_COLORS[slot]
		var shell := tint.lerp(Color("#8d9b91"), 0.57) if state == RackState.EMPTY else tint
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
		for grille in range(3):
			flat(origin + Vector2(0.20, 0.22 + grille * 0.09), Vector2(0.29, 0.038), total_height + 0.25, shell.darkened(0.3))
		var side := origin + Vector2(0.774, 0.16)
		for grille in range(3):
			var height := total_height - 5.0 - grille * 2.2
			face(side, Vector2(0, 0.43), height, height + 1.0, shell.darkened(0.46))
		var front := origin + Vector2(0.02, 0.745)
		face(front, Vector2(0.73, 0), 1, total_height - 1, OUTLINE.darkened(0.12))
		face(front + Vector2(0.025, 0.004), Vector2(0.075, 0), 2, total_height - 2, shell.lightened(0.22))
		face(front + Vector2(0.63, 0.004), Vector2(0.075, 0), 2, total_height - 2, shell.lightened(0.09))
		var trays := 0 if state == RackState.EMPTY else 4
		for tray in range(trays):
			var elevation := 3.0 + tray * (total_height - 5.0) / 4.0
			face(front + Vector2(0.04, 0.004), Vector2(0.62, 0), elevation, elevation + 3, shell.lightened(0.13))
			face(front + Vector2(0.09, 0.008), Vector2(0.30, 0), elevation + 0.4, elevation + 1.35, OUTLINE)
			var lit := accent
			if state == RackState.BUSY and (tray + tick) % 4 == 0:
				lit = accent.darkened(0.43)
			face(front + Vector2(0.51, 0.014), Vector2(0.085, 0), elevation + 0.1, elevation + 2, lit)
		var marker := project(origin + Vector2(0.37, 0.89))
		pixels(marker + Vector2(-3, 1), 7, 4, OUTLINE)
		pixels(marker + Vector2(-2, 2), 5, 2, accent)
		if state == RackState.BUSY and not quiet:
			var pulse := (tick + slot * 3) % 12
			if pulse < 8:
				var vapor := project(origin + Vector2(0.35, 0.35), total_height + 4 + pulse)
				pixels(vapor, 3, 2, Color("#fff1b8"))
				pixels(vapor + Vector2(5, -4), 2, 2, Color("#ffe6a8"))

	func make_character(worker: int, striding: bool) -> ImageTexture:
		var width: int = CHARACTER[0].length()
		var image := Image.create_empty(width, CHARACTER.size() + 1, false, Image.FORMAT_RGBA8)
		var hair: Color = HAIR[worker]
		var skin: Color = SKINS[worker]
		var jacket: Color = UNIFORMS[worker]
		var colors := {
			"#": OUTLINE, "H": hair, "h": hair.lightened(0.26),
			"S": skin.darkened(0.23), "s": skin, "l": skin.lightened(0.27),
			"e": Color("#413835"), "w": Color("#eee1c5"),
			"j": jacket, "k": jacket.darkened(0.24), "p": Color("#5b656d"), "b": Color("#d3b38a"),
		}
		for y in range(CHARACTER.size()):
			var row: String = CHARACTER[y]
			for x in range(row.length()):
				if row[x] == ".":
					continue
				var dy := 1 if striding and y > 23 and x >= 8 else 0
				image.set_pixel(x, y + dy, colors[row[x]])
		return ImageTexture.create_from_image(image)

	func draw_operator(origin: Vector2, worker: int) -> void:
		var moving := floori(tick / 2.0) % 2
		var at := project(origin)
		pixels(at + Vector2(-6, 0), 13, 3, Color("#4d514e70"))
		draw_texture(sprites[worker * 2 + moving], at - Vector2(9, 25 + moving))

	func draw_entrance() -> void:
		solid(Vector2(1.75, 4.98), Vector2(1.24, 0.42), 3, Color("#d0b38a"), -4)
		flat(Vector2(1.83, 4.43), Vector2(1.08, 0.44), 0, Color("#7a9c7d"))
		for index in range(mini(traffic, 2)):
			draw_operator(Vector2(2.18 + index * 0.52, 5.54 + index * 0.29), index + 1)
