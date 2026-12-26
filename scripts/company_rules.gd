extends RefCounted

const ModelMarket = preload("res://scripts/model_market.gd")
const RULES_PATH := "res://data/company_expansion.json"
const REGIONS_PATH := "res://data/data_center_regions.json"
const QUOTES_PATH := "res://data/nvda_prices.json"

static var stock: Dictionary
static var accounting: Dictionary
static var treasury: Dictionary
static var lending: Dictionary
static var park_construction: Dictionary
static var park_regions: Array
static var park_cities := {}
static var centers := {}
static var providers := {}
static var providers_by_model := {}
static var quotes := {}
static var quote_days: Array[int] = []
static var quote_source := ""
static var quote_source_name := ""
static var last_quote_day := 0


static func _static_init() -> void:
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RULES_PATH))
	stock = rules.stock
	accounting = rules.accounting
	treasury = rules.treasury
	lending = rules.lending
	park_construction = rules.park_construction
	var regions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REGIONS_PATH))
	park_regions = regions.regions
	for region in park_regions:
		for city in region.cities:
			city["region"] = region.name
			city["overseas"] = region.overseas
			var sites := {}
			if city.id == "chengdu":
				for id in park_construction.sites:
					sites[id] = price_park_site(park_construction.sites[id])
			else:
				sites["park"] = price_park_site(city)
			city["sites"] = sites
			park_cities[city.id] = city
	for center in rules.centers:
		centers[center.id] = center
	for provider in rules.providers:
		providers[provider.id] = provider
		for model_id in ModelMarket.models:
			var model: Dictionary = ModelMarket.models[model_id]
			if not model.has("api") or model.has("weights"):
				continue
			for prefix in provider.prefixes:
				if String(model.name).begins_with(prefix):
					providers_by_model[model_id] = provider.id
					break
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(QUOTES_PATH))
	if manifest is Dictionary and manifest.get("symbol") == "NVDA" and manifest.get("currency") == "USD" and manifest.get("closes") is Array and manifest.get("source") is String:
		load_quotes(manifest)
	else:
		push_error("Cannot load NVDA quotes from " + QUOTES_PATH)


static func price_park_site(profile: Dictionary) -> Dictionary:
	var site := profile.duplicate()
	site["land"] = int(site.area_sqm) * int(site.land_per_sqm)
	site["deposit"] = roundi(int(site.land) * float(park_construction.land_hold_percent) / 100.0)
	site["hold_days"] = int(site.get("hold_days", park_construction.land_hold_days))
	site["power_cost"] = roundi(int(site.tariff_per_mwh) * float(park_construction.billable_hours))
	return site


static func load_quotes(manifest: Dictionary) -> void:
	var previous := 0
	var loaded := {}
	var loaded_days: Array[int] = []
	for row in manifest.closes:
		if not row is Array or row.size() != 2 or not row[0] is String or not row[1] is float:
			push_error("Invalid NVDA quote record.")
			return
		var day := ModelMarket.day_from_date(row[0])
		var cents := int(row[1])
		if day <= previous or ModelMarket.date_label(day) != row[0] or cents <= 0 or cents != row[1]:
			push_error("NVDA quotes need ascending dates and positive USD cents.")
			return
		var bps := roundi(10_000.0 * (cents - loaded[previous].cents) / loaded[previous].cents) if previous > 0 else 0
		loaded[day] = {"cents": cents, "bps": bps}
		loaded_days.append(day)
		previous = day
	if not loaded.is_empty() and String(manifest.source).strip_edges().is_empty():
		push_error("NVDA quotes need a source.")
		return
	quotes = loaded
	quote_days = loaded_days
	quote_source = manifest.source
	quote_source_name = String(manifest.get("source_name", "NVDA 历史数据"))
	last_quote_day = previous


static func sector_quote(day: int, listed_on := 0) -> Dictionary:
	if quotes.has(day):
		var quote: Dictionary = quotes[day]
		return {"basis": "NVDA 实际收盘", "cents": quote.cents, "bps": quote.bps, "sample_day": day}
	if day <= last_quote_day:
		return {"basis": "当日暂无收盘价", "cents": 0, "bps": 0, "sample_day": 0}
	var weekday := int(ModelMarket.date_at(day).weekday)
	if quote_days.size() > 1:
		var replay_start := maxi(last_quote_day, listed_on)
		if day <= replay_start or weekday in [0, 6]:
			return {"basis": "NVDA 历史回放", "cents": 0, "bps": 0, "sample_day": 0}
		var sessions := weekdays_through(day) - weekdays_through(replay_start)
		var sample_day := quote_days[1 + posmod(sessions - 1, quote_days.size() - 1)]
		var quote: Dictionary = quotes[sample_day]
		return {"basis": "NVDA 历史回放", "cents": quote.cents, "bps": quote.bps, "sample_day": sample_day}
	var changes: Array = stock.simulated_sector_bps
	var move := 0 if weekday in [0, 6] else int(changes[posmod(day, changes.size())])
	return {"basis": "模拟行业行情", "cents": 0, "bps": move, "sample_day": 0}


static func weekdays_through(day: int) -> int:
	var offset := day + int(ModelMarket.date_at(1).weekday) - 1
	return floori(offset / 7.0) * 5 + mini(posmod(offset, 7), 5)
