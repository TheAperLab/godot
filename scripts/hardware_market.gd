extends RefCounted

const ModelMarket = preload("res://scripts/model_market.gd")

# Earlier cards were already in circulation when the historical calendar begins.
const OPENING_USED := ["a100", "h100", "mi300", "h800"]
const STOCK := [
	["a100", "h100", "mi300"],
	["a100", "rtx5090", "rx9070xt"],
	["h800", "rtx5060ti", "rtx5090", "b200"],
	["r9700", "rtxpro6000", "mi350x", "b300"],
	["r9700", "h100", "rtxpro5000", "mi355x", "b200"],
	["rtx5060ti", "rtxpro6000server", "mi350x", "b300"],
	["arcb70", "rtxpro6000", "mi355x"],
	["rtx5090", "r9700", "mi350p", "rtxpro5000", "b300"],
]
const STOCK_REPEAT_START := 4
const PRODUCT_DATES := {
	"a100": "2025-01-01", "h100": "2025-01-01", "mi300": "2025-01-01", "h800": "2025-01-01",
	"rtx5090": "2025-01-30", "rx9070xt": "2025-03-06", "rtx5060ti": "2025-04-16",
	"b200": "2025-05-23", "rtxpro6000": "2025-03-18",
	"r9700": "2025-07-23", "b300": "2025-08-15",
	"mi350x": "2025-09-30", "mi355x": "2025-10-27", "rtxpro5000": "2025-10-21",
	"rtxpro6000server": "2026-01-29", "arcb70": "2026-04-30", "mi350p": "2026-09-14",
}
# Replacement supply is compared among cards bought for similar jobs.
const SEGMENTS := {
	"a100": 0, "rtx5090": 0, "rx9070xt": 0, "rtx5060ti": 0, "r9700": 0, "arcb70": 0,
	"h100": 1, "h800": 1, "rtxpro6000": 1, "rtxpro6000server": 1, "rtxpro5000": 1,
	"mi300": 2, "b200": 2, "mi350p": 2,
	"b300": 3, "mi350x": 3, "mi355x": 3,
}


static func quarter_index(day: int) -> int:
	var date := ModelMarket.date_at(day)
	@warning_ignore("integer_division")
	return (int(date.year) - 2025) * 4 + (int(date.month) - 1) / 3


static func stock_on(day: int) -> Array:
	var quarter := quarter_index(day)
	if quarter < 0:
		return []
	if quarter >= STOCK.size():
		quarter = STOCK_REPEAT_START + (quarter - STOCK_REPEAT_START) % (STOCK.size() - STOCK_REPEAT_START)
	var start := ModelMarket.date_label(ModelMarket.quarter_start(day))
	return STOCK[quarter].filter(func(key: String) -> bool: return String(PRODUCT_DATES[key]) <= start)


static func used_available(key: String, day: int) -> bool:
	return OPENING_USED.has(key) or first_stock_quarter(key) < quarter_index(day)


static func first_stock_quarter(key: String) -> int:
	for quarter in range(STOCK.size()):
		if STOCK[quarter].has(key) and String(PRODUCT_DATES[key]) <= ModelMarket.date_label(ModelMarket.month_start(3 * quarter + 1)):
			return quarter
	return STOCK.size()


static func used_price(key: String, reference_price: int, day: int) -> int:
	var stock := stock_on(day)
	var age := maxi(0, quarter_index(day) - first_stock_quarter(key))
	var reference_date: String = PRODUCT_DATES[key]
	var new_substitutes := 0
	for newcomer: String in stock:
		if SEGMENTS[newcomer] == SEGMENTS[key] and String(PRODUCT_DATES[newcomer]) > reference_date:
			new_substitutes += 1
	var scarcity := 0 if stock.has(key) else 12
	var rate := clampi(80 - mini(19, age * 3) + scarcity - mini(18, new_substitutes * 8), 52, 94)
	return roundi(reference_price * rate / 100.0)
