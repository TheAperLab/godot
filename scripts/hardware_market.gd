extends RefCounted

const ModelMarket = preload("res://scripts/model_market.gd")
const CATALOGUE_PATH := "res://data/hardware_stock.json"
const CATEGORIES := ["gaming", "workstation", "compute"]
const STANDARD_GRADE := "standard"
const FULL_CONDITION := 1000

static var cards: Array[Dictionary] = []
static var cards_by_key := {}
static var stock: Array = []
static var first_stock := {}
static var repeat_from_quarter := -1
static var used_pricing := {}


static func _static_init() -> void:
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOGUE_PATH))
	if not manifest is Dictionary or not _load_catalogue(manifest):
		push_error("Cannot load the hardware market catalogue: " + CATALOGUE_PATH)


static func _load_catalogue(manifest: Dictionary) -> bool:
	if not manifest.get("cards") is Array or not manifest.get("stock") is Array or not manifest.get("used_pricing") is Dictionary:
		return false
	for card in manifest.cards:
		if not card is Dictionary or not card.get("key") is String or card.get("slot") != cards.size() or cards_by_key.has(card.key) or not card.get("category") in CATEGORIES:
			return false
		for field in ["vram", "speed", "parallel", "rent", "price", "maintenance", "idle_db", "load_db"]:
			if not card.get(field) is float:
				return false
			card[field] = int(card[field])
		cards.append(card)
		cards_by_key[card.key] = card

	for batch in manifest.stock:
		var quarter := stock.size()
		var start := ModelMarket.date_label(ModelMarket.month_start(3 * quarter + 1))
		if not batch is Dictionary or batch.get("start") != start or not batch.get("cards") is Array:
			return false
		var available: Array[String] = []
		for key in batch.cards:
			if not cards_by_key.has(key) or available.has(key):
				return false
			if String(cards_by_key[key].in_market_since) <= start:
				available.append(key)
				if not first_stock.has(key):
					first_stock[key] = quarter
		stock.append(available)
		if start == manifest.get("repeat_from"):
			repeat_from_quarter = quarter
	used_pricing = manifest.used_pricing
	return not cards.is_empty() and repeat_from_quarter >= 0 and float(used_pricing.get("resale_days_per_point", 0)) > 0


static func quarter_index(day: int) -> int:
	var date := ModelMarket.date_at(day)
	@warning_ignore("integer_division")
	return (int(date.year) - 2025) * 4 + (int(date.month) - 1) / 3


static func stock_on(day: int) -> Array:
	var quarter := quarter_index(day)
	if quarter < 0 or repeat_from_quarter < 0:
		return []
	if quarter >= stock.size():
		quarter = repeat_from_quarter + (quarter - repeat_from_quarter) % (stock.size() - repeat_from_quarter)
	return stock[quarter]


static func first_stock_day(key: String) -> int:
	var quarter := int(first_stock.get(key, -1))
	return ModelMarket.month_start(3 * quarter + 1) if quarter >= 0 else 0


static func used_available(key: String, day: int) -> bool:
	return bool(cards_by_key[key].get("used_at_opening", false)) or int(first_stock.get(key, stock.size())) < quarter_index(day)


static func used_price(key: String, reference_price: int, day: int) -> int:
	var current_stock := stock_on(day)
	var age := maxi(0, quarter_index(day) - int(first_stock.get(key, stock.size())))
	var card: Dictionary = cards_by_key[key]
	var new_substitutes := 0
	for newcomer: String in current_stock:
		var competing_card: Dictionary = cards_by_key[newcomer]
		if competing_card.segment == card.segment and String(competing_card.in_market_since) > String(card.in_market_since):
			new_substitutes += 1
	var scarcity := 0 if current_stock.has(key) else int(used_pricing.scarcity_premium)
	var age_discount := mini(int(used_pricing.max_age_discount), age * int(used_pricing.age_discount_per_quarter))
	var substitute_discount := mini(int(used_pricing.max_substitute_discount), new_substitutes * int(used_pricing.substitute_discount_per_card))
	var rate := clampi(int(used_pricing.base_percent) - age_discount + scarcity - substitute_discount, int(used_pricing.min_quote_percent), int(used_pricing.max_quote_percent))
	return roundi(reference_price * rate / 100.0)


static func used_week(day: int) -> int:
	return day - posmod(int(ModelMarket.date_at(day).weekday) - 1, 7)


static func graded_price(base: int, grade: String) -> int:
	var offer: Dictionary = used_pricing.grades.get(grade, {})
	return roundi(base * float(offer.get("price_percent", 100)) / 100.0)


static func used_supply(key: String, grade: String, day: int) -> int:
	if not used_available(key, day):
		return 0
	var week := used_week(day)
	var rotation := posmod(int(cards_by_key[key].slot) + floori(float(week + 1) / 7.0), 6)
	var first_day := maxi(1, week)
	if not used_available(key, first_day):
		first_day = ModelMarket.quarter_start(day)
	match grade:
		"refurbished":
			return 1 if rotation in [0, 2, 4] else 0
		STANDARD_GRADE:
			return 2 if rotation in [1, 4] and stock_on(first_day).has(key) else 1
		"heavy":
			return 0 if rotation == 2 else (2 if rotation == 5 else 1)
	return 0


static func maintenance_cost(base: int, condition: int) -> int:
	var surcharge := maxi(0, int(used_pricing.maintenance_threshold) - condition)
	return base + ceili(base * surcharge / float(FULL_CONDITION))


static func resale_price(used_quote: int, age: int, condition := FULL_CONDITION) -> int:
	var duration_discount := maxf(float(used_pricing.resale_min_percent), float(used_pricing.resale_start_percent) - maxi(0, age) / float(used_pricing.resale_days_per_point))
	var condition_factor := (FULL_CONDITION + condition) / (2.0 * FULL_CONDITION)
	return floori(used_quote * duration_discount * condition_factor / 100.0)
