extends RefCounted

const START_UTC := 1735689600
const DAY_SECONDS := 86_400
const RELEASE_PATH := "res://data/model_releases.json"
const MARKET_WINDOW := 12
const LOCAL_PROFILES := [
	{},
	{"vram": 24, "speed": 5, "parallel_cost": 1, "quality": 1},
	{"vram": 48, "speed": 4, "parallel_cost": 2, "quality": 2},
	{"vram": 76, "speed": 3, "parallel_cost": 3, "quality": 3},
	{"vram": 320, "speed": 2, "parallel_cost": 4, "quality": 3},
]

static var models := {}
static var releases: Array[Dictionary] = []
static var cutoff := ""


static func _static_init() -> void:
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(RELEASE_PATH))
	if not manifest is Dictionary or not manifest.get("models") is Array:
		push_error("Cannot load the historical model release catalog.")
		return
	cutoff = manifest.through
	for record in manifest.models:
		var id := int(record.id)
		var model := {"id": id, "name": String(record.name)}
		for key in ["a", "w"]:
			if not record.has(key):
				continue
			var channel := "api" if key == "a" else "weights"
			var release: Array = record[key]
			var tier := int(release[1])
			var event := {
				"day": day_from_date(release[0]), "date": release[0], "channel": channel,
				"name": model.name, "tier": tier, "source": release[2],
			}
			model[channel] = event
			if int(event.day) > 0:
				releases.append(event)
			if channel == "weights":
				model.merge(LOCAL_PROFILES[tier])
		models[id] = model
	releases.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.day) < int(b.day)
	)


static func day_from_date(date: String) -> int:
	@warning_ignore("integer_division")
	return (Time.get_unix_time_from_datetime_string(date) - START_UTC) / DAY_SECONDS + 1


static func date_at(day: int) -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(START_UTC + (day - 1) * DAY_SECONDS)


static func date_label(day: int) -> String:
	var date := date_at(day)
	return "%04d-%02d-%02d" % [date.year, date.month, date.day]


static func month_start(month: int) -> int:
	var year := 2025 + floori(float(month - 1) / 12.0)
	var month_number := posmod(month - 1, 12) + 1
	return day_from_date("%04d-%02d-01" % [year, month_number])


static func available(id: int, channel: String, day: int) -> bool:
	var model: Dictionary = models.get(id, {})
	return model.has(channel) and int(model[channel].day) <= day


static func available_ids(channel: String, day: int) -> Array[int]:
	var ids: Array[int] = []
	for id in models:
		if available(id, channel, day):
			ids.append(id)
	ids.sort_custom(func(a: int, b: int) -> bool:
		var first := int(models[a][channel].day)
		var second := int(models[b][channel].day)
		return first > second if first != second else a < b
	)
	return ids


static func quarter_start(day: int, offset := 0) -> int:
	var date := date_at(day)
	@warning_ignore("integer_division")
	var first_month := (int(date.month) - 1) / 3 * 3 + 1
	return month_start((int(date.year) - 2025) * 12 + first_month + 3 * offset)


static func deployment_batch(start: int, largest_vram: int) -> Array[int]:
	var batch: Array[int] = []
	var tiers := {}
	var previous_start := quarter_start(start, -1)
	for id in available_ids("weights", start):
		var model: Dictionary = models[id]
		if int(model.vram) > largest_vram:
			continue
		var tier := int(model.quality)
		var recent_release := int(model.weights.day) > previous_start
		# Keep one compatible choice in quieter quarters.
		if recent_release or not tiers.has(tier):
			batch.append(id)
			tiers[tier] = true
	return batch


static func recent(day: int, lookback: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for event in releases:
		if int(event.day) > day:
			break
		if int(event.day) > day - lookback:
			events.append(event)
	events.reverse()
	return events


static func conditions(day: int) -> Dictionary:
	var api := 0
	var weights := 0
	for event in recent(day, MARKET_WINDOW):
		var remaining := MARKET_WINDOW - (day - int(event.day))
		var impact := ceili((1 + int(event.tier)) * remaining / float(MARKET_WINDOW))
		if event.channel == "api":
			api += impact
		else:
			weights += impact
	return {"api": mini(14, api), "weights": mini(15, weights)}
