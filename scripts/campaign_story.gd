extends RefCounted

const Business = preload("res://scripts/business.gd")
const PATH := "res://data/campaign_story.json"

static var scenes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))


static func recap(game: Business, chapter: int) -> String:
	match chapter:
		1:
			return scenes.opening.recap
		2:
			return second_chapter(game)
		3:
			return third_chapter(game)
		4:
			if int(game.park.phases[0].opened_on) > 0:
				return scenes.chapter_four.chengdu
			return scenes.chapter_four.owned if game.location == Business.Site.OWNED else scenes.chapter_four.leased % game.venue().name
		5:
			if game.review_ready():
				return scenes.chapter_five.ready
			return scenes.chapter_five.under_review if game.review_started_on > 0 else scenes.chapter_five.pending
		6:
			if game.won():
				var listing_month := game.month_of_day(int(game.company.listed_on)) if game.listed() else game.month()
				return scenes.finale.listed % [listing_month, Business.LISTING_OFFERS[game.listing_offer].name]
			return scenes.finale.pending
	return ""


static func second_chapter(game: Business) -> String:
	var first_day := game.first_day_of_month(2)
	if game.history.size() >= first_day - 1:
		var site: Variant = game.history[first_day - 2].get("chapter_two_site")
		if site is int:
			if site == Business.Site.HOME:
				return scenes.chapter_two.home
			if site == Business.Site.SHARED:
				return scenes.chapter_two.hosted
	var site: Variant = game.location if game.day == first_day else null
	if game.history.size() >= first_day:
		site = game.history[first_day - 1].get("location")
	if site is int and site >= Business.Site.HOME and site <= Business.Site.OWNED:
		return "第二个月第一天，你在%s经营。首月结算留下的现金和客户跟着你到了这里。" % Business.LOCATIONS[site].name
	return scenes.chapter_two.unknown


static func third_chapter(game: Business) -> String:
	var month := Business.LONG_CONTRACT_MONTH
	var bill := game.monthly_bill(month)
	var delivered := floori(float(bill.long_contract_income) / Business.LONG_CONTRACT_RATE)
	var missed := floori(float(bill.contract_penalty) / Business.LONG_CONTRACT_PENALTY)
	if delivered > 0:
		var story: String = scenes.chapter_three.delivered % delivered
		if missed > 0:
			story += scenes.chapter_three.missed % missed
		return story
	if missed > 0:
		return scenes.chapter_three.missed % missed
	if game.long_contract_signed_day > 0 and game.month_of_day(game.long_contract_signed_day) == month:
		return scenes.chapter_three.signed
	if game.month() == month and not game.finished and not game.month_closed and game.day <= game.contract_last_sign_day(month):
		return scenes.chapter_three.offer
	return scenes.chapter_three.spot
