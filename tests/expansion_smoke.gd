extends SceneTree

const Business = preload("res://scripts/business.gd")
const ModelMarket = preload("res://scripts/model_market.gd")
const HardwareMarket = preload("res://scripts/hardware_market.gd")
const CompanyRules = preload("res://scripts/company_rules.gd")
const Store = preload("res://scripts/save_store.gd")
const CampaignStory = preload("res://scripts/campaign_story.gd")
var failures := 0


func _initialize() -> void:
	var game := Business.new(false)
	game.day = Business.DAYS_PER_MONTH + 1
	expect(game.orders().is_empty(), "Opening market has zero traffic")
	expect(not game.service_open(Business.Service.SINGLE), "Opening business only rents compute")
	expect(game.set_campaign(1).is_empty() and game.orders().size() == 2, "Community ad produces two offers")
	expect(game.set_campaign(3).is_empty() and game.orders().size() == 5, "Full-channel ad offers more choices")
	expect(game.set_campaign(0).is_empty(), "Campaign can be canceled before accepting orders")
	expect(game.set_price(2).is_empty() and game.orders().size() == 2, "Discount works without an ad")
	expect(int(game.orders()[0].reward) < 11_500, "Discount lowers the quote")
	expect(game.borrow(50_000).is_empty() and game.net_worth() == Business.STARTING_CASH, "A loan increases cash and debt equally")
	expect(game.forecast().interest == 300, "Loan accrues interest")
	expect(game.repay(50_000).is_empty() and game.forecast().interest == 0, "A repaid loan no longer accrues interest")
	expect(game.purchase_rack().is_empty() and game.purchase_rack().is_empty(), "Buy two cabinets for the home")
	expect(game.lease(0).is_empty() and game.lease(1).is_empty(), "Home assets can be rented")
	expect(not game.set_model(0, 0).is_empty(), "Model deployment is initially locked")
	var original_noise := int(game.utilities().noise)
	expect(game.set_quiet(true).is_empty(), "Quiet mode can be activated before dispatch")
	expect(int(game.utilities().noise) < original_noise and game.capacity(0) == 75, "Quiet mode trades throughput for noise")
	place(game, 0, 0)
	place(game, 1, 1)
	expect(not game.set_price(0).is_empty(), "Accepted orders keep their price")
	expect(game.forecast().site == 0 and game.forecast().energy > 0, "At home the utility bill has power but no site rent")
	game.settle()

	expect(game.day == Business.DAYS_PER_MONTH + 2 and game.delivered == 2, "Initial rentals delivered")
	expect(game.service_open(Business.Service.SINGLE), "Two rental deliveries unlock model calls")
	expect(not game.sign_location(1).is_empty(), "Colocation requires three deliveries")
	expect(game.set_quiet(false).is_empty() and game.set_price(0).is_empty(), "Market and noise choices reset for the next day")
	expect(game.set_campaign(1).is_empty(), "Advertise for the next batch")
	expect(game.set_model(0, 0).is_empty(), "Deploy DeepSeek Flash")
	place(game, 0, 0)
	place(game, 1, 1)
	game.settle()
	expect(game.day == Business.DAYS_PER_MONTH + 3 and game.delivered == 4, "Eligible to enter colocation")
	expect(game.sign_location(1).is_empty(), "Colocation agreement becomes available")
	expect(game.forecast().site == 5_000 and game.forecast().goodwill == 0, "Colocation charges site rent without neighbor loss")
	expect(game.service_open(Business.Service.MULTI) and not game.service_open(Business.Service.TRAINING), "Colocation unlocks concurrency but not training")
	expect(game.purchase_rack().is_empty() and game.lease(2).is_empty() and game.set_campaign(1).is_empty(), "Add the MI300 with a third cabinet after moving")
	expect(game.set_model(1, 0).is_empty(), "Prepare the H100 for concurrent work")
	place(game, 0, 0)
	place(game, 1, 1)
	place(game, 2, 2)
	game.settle()

	expect(game.set_campaign(1).is_empty(), "Keep traffic high in colocation")
	expect(game.set_model(0, 1).is_empty() and game.set_model(2, 1).is_empty(), "Deploy Qwen for quality guarantees")
	place(game, 0, 0)
	place(game, 2, 1)
	place(game, 1, 2)
	game.settle()
	expect(game.day == Business.DAYS_PER_MONTH + 5 and game.delivered == 10, "Three types of orders counted consistently")
	expect(game.sign_location(2).is_empty(), "Park agreement becomes available")
	expect(float(game.venue().power_mw) > Business.TRAINING_GATE_MW and game.service_open(Business.Service.TRAINING), "Capacity above one GW opens training")
	expect(game.set_model(2, 2).is_empty(), "Deploy Kimi K3.1 Pro")
	place(game, 2, 0)
	expect(game.forecast().training == 0, "A newly queued two-day project does not pay on day one")
	game.settle()
	expect(not game.jobs[2].is_empty() and not game.release(2).is_empty(), "Training occupies its device overnight")
	expect(game.forecast().training == 1, "The completed training job pays on day two")
	game.settle()
	expect(game.trained == 1 and game.jobs[2].is_empty(), "Training milestone records once")
	verify_facility_growth(game)

	var eviction := Business.new(false)
	expect(eviction.purchase_rack().is_empty(), "Prepare a cabinet for a loud home job")
	expect(eviction.lease(2).is_empty() and eviction.set_price(1).is_empty(), "Stage a loud home job")
	eviction.neighbors = 21
	place(eviction, 2, 0)
	expect(eviction.neighbors + int(eviction.forecast().goodwill) <= Business.EVICTION_THRESHOLD, "Estimate warns before eviction")
	eviction.settle()
	expect(eviction.finished and eviction.end_reason == "evicted", "Noise can end the run")
	expect(not eviction.month_closed and eviction.cash == Business.STARTING_CASH - Business.RACK_PRICE, "Early eviction leaves the month bill unpaid")
	expect(eviction.settle().is_empty(), "A finished run cannot settle again")
	verify_racks()
	verify_marketing()
	verify_survival()
	verify_bankruptcy()
	verify_working_capital()
	verify_campaign()
	verify_staff_and_portfolio()
	verify_historical_releases()
	verify_quarterly_deployment()
	verify_quarterly_hardware_market()
	verify_used_hardware()
	verify_historical_contract()
	verify_historical_campaign()
	if failures == 0:
		print("Business simulation smoke test passed.")
	quit(1 if failures > 0 else 0)


func verify_facility_growth(game: Business) -> void:
	expect(not game.start_construction().is_empty(), "1.25 GW park cannot start construction")
	expect(not game.reserve_grid().is_empty(), "Grid expansion requires the delivery milestone")
	expect(not game.sign_location(Business.Site.FULL).is_empty(), "Whole facility lease is a mid-game option")
	expect(game.set_model(1, 1).is_empty() and game.set_model(2, 1).is_empty(), "Prepare expansion orders")
	place(game, 2, 0)
	place(game, 0, 1)
	place(game, 1, 2)
	game.settle()
	expect(game.day == Business.DAYS_PER_MONTH + 8 and game.delivered == Business.EXPANSION_DEALS, "Expansion is reachable by day eight of the second month")
	expect(game.reserve_grid().is_empty() and game.project_power_mw() == 16_000.0, "A separate grid reservation meets the inclusive threshold")
	expect(game.location == Business.Site.PARK, "Reserving project power does not increase the current facility")
	expect(game.borrow(120_000).is_empty(), "A loan bridges upfront expansion costs before monthly income arrives")
	var cash_before := game.cash
	expect(game.start_construction().is_empty() and game.cash == cash_before - Business.BUILD_COST, "Construction charges once")
	expect(not game.start_construction().is_empty() and not game.sign_tenant(0).is_empty(), "No duplicate construction or tenancy before opening")
	game.settle()
	expect(game.construction_days == 1 and game.location == Business.Site.PARK, "Operations continue at the park during construction")
	var opening := game.settle()
	expect(opening.get("facility_opened", false) and game.location == Business.Site.OWNED, "Construction opens after two settlements")
	expect(game.property_value() == Business.FACILITY_BOOK_VALUE and game.forecast().site == 9_000, "Owned facility has book value and maintenance")
	var own_capacity := game.capacity(0)
	var power_bill := int(game.forecast().energy)
	expect(game.sign_tenant(1).is_empty(), "Lease 8 GW of the owned facility")
	expect(game.capacity(0) < own_capacity and game.forecast().energy > power_bill, "Occupancy reduces own throughput and adds power cost")
	expect(not game.sign_tenant(2).is_empty(), "A committed lease cannot be replaced early")
	place(game, 2, 0)
	place(game, 1, 1)
	var first_rent := game.settle()
	expect(first_rent.facility_income == 30_000 and first_rent.revenue > 30_000, "Rent and GPU services can earn on the same day")
	expect(game.set_model(1, 0).is_empty(), "Fit an efficient model during the tenancy")
	place(game, 1, 2)
	game.settle()
	place(game, 2, 0)
	place(game, 0, 1)
	place(game, 1, 2)
	game.settle()
	expect(game.tenant_total == 90_000 and game.tenant_days == 0, "Three-day lease earns exactly three days of rent")
	expect(game.capacity(0) == own_capacity and game.forecast().facility_income == 0, "Expired lease releases capacity and stops billing")
	expect(game.sign_tenant(2).is_empty(), "Additional property income can fund the longer run")
	for slot in range(Business.HARDWARE.size()):
		if game.leased[slot]:
			expect(game.release(slot).is_empty(), "A property operator can stop GPU rental before the final stretch")
	while not game.finished and not game.awaiting_next_month():
		game.settle()
	expect(game.tenant_total == 274_000 and game.day == Business.LONG_CONTRACT_FIRST_DAY - 1 and game.awaiting_next_month(), "Property income can fund the second month")

	var whole_lease := Business.new(false)
	whole_lease.day = Business.DAYS_PER_MONTH + 1
	whole_lease.location = Business.Site.PARK
	whole_lease.delivered = Business.EXPANSION_DEALS
	expect(whole_lease.purchase_rack().is_empty(), "Prepare a cabinet for the whole-facility test")
	expect(whole_lease.lease(0).is_empty(), "Stage whole-facility tenant")
	var earlier_capacity := whole_lease.capacity(0)
	expect(whole_lease.sign_location(Business.Site.FULL).is_empty(), "Whole facility can be rented directly")
	expect(whole_lease.project_power_mw() == 16_000.0 and whole_lease.capacity(0) > earlier_capacity, "Full lease raises the power allocation and job capacity")
	expect(whole_lease.forecast().site == 28_000 and not whole_lease.sign_tenant(0).is_empty(), "Rented property bills full rent and cannot be sublet")


func verify_racks() -> void:
	var game := Business.new(false)
	expect(game.rack_limit() == 2 and game.racks.is_empty() and not game.lease(0).is_empty(), "Home starts with two cabinet positions and no equipment can be rented without a cabinet")
	game.cash = Business.RACK_PRICE - 1
	expect(not game.purchase_rack().is_empty() and game.racks.is_empty() and game.cash == Business.RACK_PRICE - 1, "Insufficient cash leaves both the cabinet count and cash unchanged")
	game.cash = Business.STARTING_CASH
	expect(game.purchase_rack().is_empty() and game.purchase_rack().is_empty(), "Two home cabinets can be purchased")
	var remaining := Business.STARTING_CASH - 2 * Business.RACK_PRICE
	expect(not game.purchase_rack().is_empty() and game.racks.size() == 2 and game.cash == remaining, "The third cabinet is blocked without a charge")
	expect(game.lease(0).is_empty() and game.lease(1).is_empty() and not game.lease(2).is_empty() and game.cash == remaining, "One device per cabinet with rent deferred to month end")
	expect(game.release(0).is_empty() and game.lease(2).is_empty() and game.racks == [2, 1], "Released equipment leaves a reusable cabinet without moving the other device")
	game.day = Business.DAYS_PER_MONTH + 1
	game.delivered = 3
	expect(game.sign_location(Business.Site.SHARED).is_empty() and game.racks == [2, 1], "Cabinets and installed devices move with the operator")
	expect(not game.purchase(3).is_empty() and game.purchase_rack().is_empty() and game.purchase(3).is_empty(), "Direct purchases also require an empty cabinet after expanding")
	var cabinet_count := game.racks.size()
	expect(game.sell(3).is_empty() and game.racks == [2, 1, -1] and game.racks.size() == cabinet_count, "Selling a card leaves its cabinet for reuse")


func verify_marketing() -> void:
	var marketing := Business.new(false)
	expect(marketing.set_price(1).is_empty(), "A moderate discount can attract the first customers")
	var discount := marketing.settle()
	expect(discount.marketing.awareness == 2 and discount.marketing.favor == 53, "A moderate price builds awareness and favor")
	expect(marketing.set_price(0).is_empty() and marketing.set_campaign(3).is_empty(), "Set regular pricing and a large campaign")
	marketing.settle()
	var favor_before := marketing.public_favor
	expect(marketing.set_campaign(3).is_empty(), "Schedule a second consecutive large campaign")
	marketing.settle()
	expect(marketing.awareness == 20 and marketing.public_favor < favor_before, "Heavy repeat campaigns add awareness at a public cost")
	var pressure_before := marketing.ad_pressure
	marketing.settle()
	expect(marketing.ad_pressure < pressure_before, "Pausing campaigns lowers pressure")
	expect(marketing.set_boosting(true).is_empty() and marketing.daily_traffic() >= Business.BOOST_TRAFFIC, "Buying fake traffic adds visits")
	var boosted := marketing.forecast()
	expect(boosted.boost == Business.BOOST_COST and boosted.marketing.favor < marketing.public_favor, "Fake attention costs money and harms public favor")
	marketing.settle()
	expect(not marketing.boosting and marketing.forecast().boost == 0, "Fake attention is billed for one day only")

	var trial := Business.new(false)
	expect(trial.set_trial(true).is_empty() and trial.orders().size() == 1, "A trial can be launched without existing traffic")
	expect(trial.forecast().marketing.awareness == 0, "Posting a trial alone earns no awareness")
	expect(trial.purchase_rack().is_empty(), "Prepare a cabinet for the trial device")
	expect(trial.lease(0).is_empty(), "Rent a card to serve the trial")
	place(trial, 0, 0)
	var trial_result := trial.settle()
	expect(trial_result.trials == 1 and trial_result.revenue == 0 and trial.delivered == 0, "A trial consumes GPU capacity without counting as a paid order")
	expect(trial.awareness == 8 and trial.public_favor == 58 and not trial.trial_offered, "A completed trial builds awareness and public favor")
	trial.awareness = 60
	trial.public_favor = 20
	var low_traffic := trial.organic_traffic()
	trial.public_favor = 80
	expect(trial.organic_traffic() > low_traffic, "Public favor improves conversion of known organic interest")


func verify_survival() -> void:
	var idle := Business.new(false)
	while idle.day < Business.DAYS_PER_MONTH:
		idle.settle()
	expect(idle.cash == Business.STARTING_CASH and not idle.month_closed and not idle.finished, "There is no daily cash deduction or insolvency before the last day")
	expect(idle.monthly_bill().overhead == Business.OPERATING_COST * (Business.DAYS_PER_MONTH - 1), "Fixed overhead accrues on every completed day")
	idle.settle()
	expect(idle.end_reason == "insolvent" and idle.month_closed and idle.cash == Business.STARTING_CASH - Business.OPERATING_COST * Business.DAYS_PER_MONTH, "All 30 days of idle overhead are deducted at month end")
	var revenue := Business.new(false)
	expect(revenue.purchase_rack().is_empty() and revenue.lease(0).is_empty() and revenue.set_campaign(1).is_empty(), "Prepare a day with both revenue and costs")
	place(revenue, 0, 0)
	var upfront := revenue.cash
	var first := revenue.settle()
	expect(first.revenue > 0 and revenue.cash == upfront and revenue.delivered == 1, "Daily delivery accrues revenue and unlocks progress without changing cash")
	expect(revenue.monthly_bill().revenue == first.revenue and revenue.monthly_bill().hardware == first.hardware, "The month ledger includes delivered orders and device rent")
	expect(revenue.release(0).is_empty(), "Stop rental before the remaining days")
	while not revenue.finished:
		revenue.settle()
	var total := revenue.monthly_bill()
	expect(revenue.cash == upfront + int(total.revenue) - int(total.costs) and total.hardware == first.hardware, "Month end pays accrued income and costs together")
	var closing_cash := revenue.cash
	expect(revenue.settle().is_empty() and revenue.cash == closing_cash, "Month end cannot charge twice")
	var final := Business.new(false)
	final.day = Business.DAYS_PER_MONTH * Business.CHAPTER_COUNT
	final.cash = Business.OPERATING_COST + 1
	final.settle()
	expect(not final.won() and final.awaiting_next_month() and final.cash == 1, "A positive balance at month six allows a listing review or continued operation")
	var zero := Business.new(false)
	zero.day = Business.DAYS_PER_MONTH * Business.CHAPTER_COUNT
	zero.cash = Business.OPERATING_COST
	zero.settle()
	expect(zero.cash == 0 and not zero.won() and zero.end_reason == "insolvent", "Zero cash loses even on the last day")


func verify_bankruptcy() -> void:
	var solvent := Business.new()
	var old_loan := solvent.snapshot()
	old_loan.erase("bank_lending")
	old_loan.debt = 50_000
	old_loan.cash += 50_000
	expect(solvent.restore_snapshot(old_loan), "An older historical loan loads on its original terms")
	while not solvent.last_of_month():
		solvent.settle()
	expect(solvent.cash == 250_000 and solvent.debt == 50_000 and solvent.principal_due() == 5_000, "Interest accrues without drawing cash or principal before month end")
	var distressed := Business.new()
	expect(distressed.restore_snapshot(solvent.snapshot()), "Load the same account before month-end settlement")
	var projected := solvent.month_end_cash_forecast(solvent.monthly_bill(), solvent.forecast())
	var closing := solvent.settle()
	expect(closing.month_bill.interest == 9_300 and closing.loan_payment == {"due": 5_000, "paid": 5_000}, "Interest stays in the operating ledger and principal is collected separately")
	expect(solvent.awaiting_next_month() and solvent.cash == projected and solvent.debt == 45_000, "A funded principal payment reduces both cash and debt")
	expect(solvent.settle().is_empty() and not solvent.borrow(50_000).is_empty(), "Month end cannot be billed or financed again after closing")
	var previous_save := solvent.snapshot()
	previous_save.history.back().erase("loan_payment")
	previous_save.cash += 5_000
	previous_save.debt += 5_000
	var older_account := Business.new()
	expect(older_account.restore_snapshot(previous_save) and older_account.advance_month(false).is_empty() and older_account.debt == 50_000, "An old closed ledger loads without retroactive principal charges")
	expect(solvent.advance_month(false).is_empty() and solvent.principal_due() == 4_500 and solvent.settled_loan_payment(1) == closing.loan_payment, "Next month's principal uses the reduced balance while the old bill stays readable")

	expect(distressed.purchase_rack().is_empty() and distressed.purchase_rack().is_empty() and distressed.set_campaign(2).is_empty(), "Create a last-day shortfall with real spending")
	expect(distressed.month_end_cash_forecast(distressed.monthly_bill(), distressed.forecast()) == -3_300 and not distressed.bankrupt(), "The forecast warns of missing principal before bankruptcy occurs")
	distressed.settle()
	expect(distressed.bankrupt() and distressed.cash == 0 and distressed.debt == 48_300, "Partial payment uses available cash and keeps unpaid principal on the books")
	var restored := Business.new()
	var payload: Dictionary = Store.unpack(Store.pack({"game": distressed.snapshot()}))
	expect(restored.restore_snapshot(payload.game) and restored.bankrupt() and restored.settled_loan_payment(1) == {"due": 5_000, "paid": 1_700}, "The saved ending keeps the exact principal due and paid")
	expect(restored.settle().is_empty() and not restored.advance_month(false).is_empty() and not restored.borrow(50_000).is_empty() and restored.debt == 48_300, "A bankrupt company cannot advance or borrow after loading")


func verify_working_capital() -> void:
	var game := Business.new()
	game.cash = 1_000_000
	var cash_before := game.cash
	var worth_before := game.net_worth()
	expect(game.working_credit_limit() == 80_000 and game.borrow(60_000).is_empty() and not game.borrow(25_000).is_empty(), "Opening working credit honors the approved limit")
	expect(game.cash == cash_before and game.lending.operating_funds == 60_000 and game.net_worth() == worth_before, "Working draw goes into the restricted account and offsets its liability")
	expect(game.forecast().working_interest == 24 and game.principal_due() == 0, "Working interest starts upon actual draw and principal waits until maturity")
	var restored := Business.new()
	expect(restored.restore_snapshot(game.snapshot()), "Working principal and restricted account balance survive loading")
	restored.cash = 0
	expect(not restored.purchase_rack().is_empty(), "The company cannot use working credit for a capital purchase")
	expect(restored.repay_working_loan(20_000).is_empty() and restored.cash == 0 and restored.lending.operating_funds == 40_000 and restored.outstanding_debt() == 40_000, "Unused working funds can be returned early without touching company cash")
	while not game.last_of_month():
		game.settle()
	var forecast := game.month_end_cash_forecast(game.monthly_bill(), game.forecast())
	var first_close := game.settle()
	expect(first_close.working_expenses_paid == 60_000 and first_close.month_bill.working_interest == 744 and game.cash == forecast, "The working account settles operating expenses and excludes undrawn sums from interest")
	while game.month() < 3 or not game.last_of_month():
		if game.awaiting_next_month():
			game.advance_month(false)
		else:
			game.settle()
	var shortfall := Business.new()
	expect(shortfall.restore_snapshot(game.snapshot()), "A credit nearing maturity loads before settlement")
	shortfall.cash = 10_000 - int(shortfall.monthly_bill().net) - int(shortfall.forecast().net)
	var closing := shortfall.settle()
	expect(shortfall.bankrupt() and closing.loan_payment.working == {"due": 60_000, "paid": 10_000, "from_account": 0} and shortfall.outstanding_debt() == 50_000, "A working maturity that cannot be fully paid records the exact unpaid principal")
	expect(restored.restore_snapshot(shortfall.snapshot()) and restored.bankrupt(), "A credit default remains visible after reloading")
	var funded := game.settle()
	expect(funded.loan_payment.working.paid == 60_000 and game.outstanding_debt() == 0, "A funded working loan is collected once at its maturity")


func verify_campaign() -> void:
	var game := Business.new(false)
	expect(game.chapter() == 1 and game.day_of_month() == 1 and game.location == Business.Site.HOME, "Chapter one opens at home")
	expect(game.purchase_rack().is_empty() and game.lease(1).is_empty() and game.set_quiet(true).is_empty(), "Set up a quiet home route")
	for index in range(Business.DAYS_PER_MONTH - 1):
		run_campaign_day(game)
	expect(game.day == Business.DAYS_PER_MONTH and game.location == Business.Site.HOME, "The first month stays at home")
	expect(not game.sign_location(Business.Site.SHARED).is_empty(), "Moving requires closing the first month's ledger")
	var cash_before := game.cash
	var closing := run_campaign_day(game)
	expect(game.awaiting_next_month() and not game.won(), "A profitable first month leads to the chapter choice")
	expect(game.cash == cash_before + int(closing.month_bill.net) and game.settle().is_empty(), "The first bill is applied exactly once")
	expect(not game.customers.is_empty() and game.delivered > 0, "Paid deliveries establish named returning customers")
	var saved: Dictionary = bytes_to_var(var_to_bytes(game.snapshot()))
	var staying := Business.new(false)
	var moving := Business.new(false)
	expect(staying.restore_snapshot(saved) and moving.restore_snapshot(saved), "A saved transition restores both routes")
	expect(staying.awaiting_next_month() and staying.cash == game.cash and staying.settle().is_empty(), "Loading the chapter choice does not pay the same bill again")
	var signing_fee := int(Business.LOCATIONS[Business.Site.SHARED].signing_fee)
	var unfunded := Business.new(false)
	expect(unfunded.restore_snapshot(saved), "Load the saved choice to verify an unaffordable move")
	unfunded.cash = signing_fee - 1
	expect(not unfunded.advance_month(true).is_empty() and unfunded.awaiting_next_month() and unfunded.cash == signing_fee - 1, "A failed move leaves cash and the chapter unchanged")
	expect(staying.advance_month(false).is_empty() and staying.location == Business.Site.HOME and staying.rack_limit() == 2 and staying.quiet, "Staying keeps the household capacity and quiet mode")
	expect(moving.advance_month(true).is_empty() and moving.location == Business.Site.SHARED and moving.rack_limit() == Business.HOSTED_RACK_LIMIT, "Moving opens the hosted capacity")
	expect(staying.cash == game.cash and moving.cash == game.cash - signing_fee, "Only moving pays a signing fee")
	expect(CampaignStory.recap(staying, 2) == CampaignStory.scenes.chapter_two.home and CampaignStory.recap(moving, 2) == CampaignStory.scenes.chapter_two.hosted, "The story records both opening location choices before the first day settles")
	var later_move := Business.new(false)
	expect(later_move.restore_snapshot(staying.snapshot()) and later_move.sign_location(Business.Site.SHARED).is_empty(), "A saved home route can move later")
	expect(CampaignStory.recap(later_move, 2) == CampaignStory.scenes.chapter_two.home, "A later move does not rewrite the original chapter choice")
	for route in [staying, moving]:
		expect(route.chapter() == 2 and route.day_of_month() == 1 and route.monthly_bill().costs == 0 and route.monthly_bill(1) == closing.month_bill, "Chapter two opens a fresh ledger and keeps the first month's bill")
		expect(route.racks == game.racks and route.leased == game.leased and route.installed == game.installed and route.customers == game.customers and route.delivered == game.delivered, "Both routes carry devices, deployment and customers")
		expect(not route.orders().filter(func(order: Dictionary) -> bool: return order.get("returning", false)).is_empty(), "Familiar customers return with new orders")
	expect(moving.forecast().site == 5_000 and staying.forecast().site == 0, "Hosted rent starts only in chapter two")
	expect(moving.purchase_rack().is_empty() and moving.lease(0).is_empty(), "The hosted route can add capacity")
	for route in [staying, moving]:
		for index in range(Business.DAYS_PER_MONTH):
			if route.finished:
				break
			run_campaign_day(route)
		expect(route.awaiting_next_month() and route.day == Business.LONG_CONTRACT_FIRST_DAY - 1, "Either route can reach the third chapter")
		var cash: int = route.cash
		var bill: Dictionary = route.monthly_bill()
		expect(route.settle().is_empty() and not route.advance_month(true).is_empty(), "The second month can neither be billed again nor repeat the first month's move")
		verify_legacy_chapter_end(route)
		expect(route.advance_month(false).is_empty() and route.cash == cash and route.monthly_bill(2) == bill, "Chapter three keeps cash and earlier ledgers")
		expect(route.monthly_bill().revenue == 0 and route.day_of_month() == 1, "Chapter three begins on a fresh ledger")

	var contract_end := Business.DAYS_PER_MONTH * Business.LONG_CONTRACT_MONTH
	moving = verify_long_contract(moving)
	for day in range(Business.LONG_CONTRACT_FIRST_DAY, contract_end + 1):
		if day > Business.LONG_CONTRACT_LAST_SIGN_DAY:
			expect(not staying.sign_long_contract(1).is_empty(), "The offer expires when fewer than 20 days remain")
		else:
			expect(staying.long_contract_slot_issue(1).is_empty(), "The offer remains available through the last eligible day")
		run_campaign_day(staying)
	expect(staying.awaiting_next_month() and staying.monthly_bill().long_contract_income == 0, "Staying home and taking only spot orders can reach chapter four")
	expect(CampaignStory.recap(staying, 3) == CampaignStory.scenes.chapter_three.spot and CampaignStory.recap(moving, 3).contains("20 天按约交付"), "The contract recap reflects the route and actual delivery days")
	verify_legacy_chapter_end(staying)
	verify_listing(staying, false)
	verify_listing(moving, true)
	var corrupt := saved.duplicate(true)
	corrupt["racks"] = [99]
	expect(not Business.new(false).restore_snapshot(corrupt), "An invalid saved cabinet assignment is rejected")


func verify_legacy_chapter_end(route: Business) -> void:
	var legacy := route.snapshot()
	legacy["finished"] = true
	legacy["end_reason"] = "complete"
	legacy.erase("review_started_on")
	legacy.erase("listing_offer")
	for field in Business.HISTORICAL_SAVE_FIELDS:
		legacy.erase(field)
	if route.chapter() == 2:
		legacy.erase("long_contract_slot")
		legacy.erase("long_contract_signed_day")
	for report in legacy.history:
		report.erase("review_fee")
		report.erase("client_revenue")
		if route.chapter() == 2:
			report.erase("long_contract_income")
	var loaded := Business.new(false)
	expect(loaded.restore_snapshot(legacy) and loaded.awaiting_next_month(), "A completed legacy save can continue to the next chapter")
	expect(loaded.settle().is_empty() and loaded.cash == route.cash and loaded.monthly_bill() == route.monthly_bill(), "Migration preserves the closed ledger and cash")


func verify_long_contract(route: Business) -> Business:
	var first_day := route.day
	var order := {}
	for offer in route.orders():
		if route.assignment_issue(1, offer).is_empty():
			order = offer
			break
	expect(not order.is_empty() and route.assign(1, order).is_empty(), "Stage a compatible spot order on the intended contract card")
	expect(not route.sign_long_contract(1).is_empty() and route.unassign(1).is_empty(), "An in-use card cannot be reserved for the contract")
	var idle_energy := int(route.utilities().energy)
	expect(route.sign_long_contract(1).is_empty(), "An idle hosted card can sign")
	expect(not route.sign_long_contract(0).is_empty() and not route.release(1).is_empty(), "The contract can only be signed once and prevents releasing the card")
	expect(not route.purchase_issue(1).is_empty() and not route.set_model(1, 0).is_empty(), "The contract prevents buyout and configuration")
	expect(route.assign(1, order) == "这张卡已分配给长约客户。" and not route.reserved_for_long_contract(0), "Only the reserved card is unavailable for orders")
	expect(int(route.utilities().energy) > idle_energy, "Contract work consumes energy")
	var resumed := Business.new(false)
	expect(resumed.restore_snapshot(bytes_to_var(var_to_bytes(route.snapshot()))) and resumed.reserved_for_long_contract(1), "The active reservation survives a save and restore")
	var cash := resumed.cash
	var contract_total := Business.LONG_CONTRACT_DAYS * Business.LONG_CONTRACT_RATE
	var contract_end := Business.DAYS_PER_MONTH * Business.LONG_CONTRACT_MONTH
	for day in range(first_day, contract_end + 1):
		var in_term := day < first_day + Business.LONG_CONTRACT_DAYS
		expect(resumed.reserved_for_long_contract(1) == in_term, "The reserved card becomes available on the first day after the term")
		var report := run_campaign_day(resumed)
		expect(int(report.get("long_contract_income", -1)) == (Business.LONG_CONTRACT_RATE if in_term else 0), "Contract income accrues only on days in the term")
		if day < contract_end:
			expect(resumed.cash == cash, "Daily income does not change cash before month end")
	var bill := resumed.monthly_bill()
	expect(resumed.awaiting_next_month() and resumed.history.size() == contract_end, "The hosted route reaches chapter four with a long contract")
	expect(bill.long_contract_income == contract_total and bill.revenue > contract_total, "The ledger includes exactly 20 contract days and separate spot income")
	expect(resumed.cash == cash + int(bill.net) and resumed.settle().is_empty(), "The entire month is paid exactly once")
	return resumed


func verify_listing(route: Business, expand: bool) -> void:
	expect(route.advance_month(false).is_empty() and route.chapter() == 4, "Third-month books carry into the expansion chapter")
	expect(not route.start_listing_review().is_empty(), "Review cannot begin before chapter five")
	if expand:
		expect(route.sign_location(Business.Site.PARK).is_empty() and route.reserve_grid().is_empty(), "A hosted player can grow into the park")
		expect(route.start_construction().is_empty(), "Chapter four permits construction using campaign cash")
		run_campaign_day(route)
		run_campaign_day(route)
		expect(route.location == Business.Site.OWNED and route.sign_tenant(0).is_empty(), "Construction finishes and the company can sign a tenant")
	while not route.awaiting_next_month() and not route.finished:
		run_campaign_day(route)
	expect(route.advance_month(false).is_empty() and route.chapter() == 5, "Both site strategies reach review")
	var opening_cash := route.cash
	expect(route.start_listing_review().is_empty() and not route.start_listing_review().is_empty(), "Review can only be scheduled once")
	expect(route.cash == opening_cash and int(route.forecast().review_fee) == Business.REVIEW_FEE, "The review fee is billed with operations")
	run_campaign_day(route)
	expect(not route.review_ready() and route.cash == opening_cash, "The review takes time while the company continues to operate")
	var loaded := Business.new(false)
	expect(loaded.restore_snapshot(route.snapshot()) and loaded.review_started_on == route.review_started_on, "An active review survives reload")
	for index in range(Business.REVIEW_DAYS - 1):
		run_campaign_day(loaded)
	expect(loaded.review_ready() and loaded.monthly_bill().review_fee == Business.REVIEW_FEE, "The review completes and accrues its fee once")
	route = loaded
	while not route.awaiting_next_month() and not route.finished:
		run_campaign_day(route)
	expect(not route.listing_issue(0).is_empty(), "No offering before the final month")
	expect(route.advance_month(false).is_empty() and route.chapter() == Business.CHAPTER_COUNT, "The final chapter carries the completed review")
	for index in range(Business.DAYS_PER_MONTH):
		run_campaign_day(route)
	expect(route.awaiting_next_month() and not route.finished, "Month six closes without filing an offering automatically")
	expect(route.restore_snapshot(route.snapshot()), "A settled final month can be reloaded")
	var healthy_cash := route.cash
	route.cash = 100_000
	expect(not route.complete_listing(0).is_empty() and route.cash == 100_000 and route.listing_offer == -1, "A failed offering does not change cash or close the campaign")
	route.cash = healthy_cash
	if not expand:
		expect(route.advance_month(false).is_empty() and route.month() == 7 and route.chapter() == Business.CHAPTER_COUNT, "Deferring opens month seven without leaving the finale")
		for index in range(Business.DAYS_PER_MONTH):
			run_campaign_day(route)
		expect(route.monthly_bill(5).review_fee == Business.REVIEW_FEE and route.monthly_bill().review_fee == 0, "Later reviews keep old accounts without rebilling")
	var selection := 1 if expand else 0
	var issue := route.listing_issue(selection)
	expect(issue.is_empty(), "Operating route qualifies for the offering: %s %s" % [issue, route.listing_metrics()])
	var cash_before := route.cash
	expect(route.complete_listing(selection).is_empty() and route.won(), "A qualifying company can ring the listing bell")
	var proceeds := int(Business.LISTING_OFFERS[selection].proceeds)
	expect(route.cash == cash_before + proceeds and not route.complete_listing(selection).is_empty(), "Proceeds are paid exactly once")
	expect(loaded.restore_snapshot(route.snapshot()) and loaded.won() and loaded.listing_offer == selection, "The listing ending and chosen offer survive reload")


func run_campaign_day(game: Business) -> Dictionary:
	if game.orders().is_empty():
		game.set_campaign(1)
	var local_models := game.open_models()
	for slot in range(Business.HARDWARE.size()):
		if not game.device_active(slot):
			continue
		var best_order := {}
		var best_model := Business.CURRENT_MODEL
		var best_score := 0.0
		for order in game.orders():
			var score := float(order.reward)
			if game.chapter() >= Business.REVIEW_CHAPTER:
				score /= 1.0 + int(game.customers.get(order.customer, 0))
			if score <= best_score:
				continue
			if game.chapter() == Business.CHAPTER_COUNT and game.day_of_month() >= 28 and order.type == Business.Service.TRAINING:
				continue
			var models: Array = [Business.CURRENT_MODEL] if order.type == Business.Service.RENTAL else local_models
			for model in models:
				if game.assignment_issue(slot, order, model).is_empty():
					best_order = order
					best_model = model
					best_score = score
					break
		if not best_order.is_empty():
			expect(game.assign(slot, best_order, best_model).is_empty(), "A checked campaign order can be assigned")
	return game.settle()


func verify_historical_releases() -> void:
	var game := Business.new()
	expect(ModelMarket.date_label(game.day) == "2025-01-01" and game.days_in_month() == 31, "Historical games start on January 1, 2025")
	expect(game.first_day_of_month(3) - game.first_day_of_month(2) == 28, "February 2025 uses its actual length")
	var months := {}
	for event in ModelMarket.releases:
		months[String(event.date).left(7)] = true
	expect(months.size() == 24 and ModelMarket.date_label(730) == "2026-12-31", "Dated release events span all 24 campaign months")
	var r1 := market_model_id("DeepSeek-R1")
	var distill := market_model_id("DeepSeek-R1-Distill-Qwen-32B")
	var m4 := market_model_id("MiniMax M4")
	var qwen4 := market_model_id("Qwen4-35B-A3B")
	var jan20 := ModelMarket.day_from_date("2025-01-20")
	var m4_day := ModelMarket.day_from_date("2026-12-03")
	expect(not ModelMarket.available(r1, "api", jan20 - 1) and ModelMarket.available(r1, "api", jan20), "DeepSeek-R1 API opens on the historical day")
	expect(not ModelMarket.available(distill, "weights", jan20 - 1) and ModelMarket.available(distill, "weights", jan20), "The distilled weights release is recorded on its historical date")
	expect(not ModelMarket.available(m4, "api", m4_day - 1) and ModelMarket.available(m4, "api", m4_day), "MiniMax M4 opens on its API date")
	expect(not ModelMarket.available(m4, "weights", 730) and not ModelMarket.available(qwen4, "weights", m4_day) and ModelMarket.available(qwen4, "weights", m4_day + 1), "Unknown M4 weight dates stay locked and Qwen4 follows its independent weight date")
	game.day = jan20 - 1
	game.delivered = 8
	game.awareness = 50
	expect(game.purchase_rack().is_empty() and game.lease(1).is_empty(), "Prepare a GPU for the channel test")
	expect(not game.set_model(1, distill).is_empty(), "An unreleased checkpoint cannot be installed")
	var before := game.quote_order(Business.Service.SINGLE, 0, 0)
	game.day = jan20
	var after := game.quote_order(Business.Service.SINGLE, 0, 0)
	expect(int(after.reward) < int(before.reward) and int(after.work) > int(before.work), "API launch reduces the price of a matching new quote and increases its load")
	expect(not game.set_model(1, distill).is_empty(), "Weight release does not disrupt the current quarter batch")
	var offer := {}
	for order in game.orders():
		if game.eligible_for_api(order) and game.api_order_issue(order, r1).is_empty():
			offer = order
			break
	expect(not offer.is_empty(), "A released API can service a matching paid order")
	var cash := game.cash
	expect(game.assign_api(offer, r1).is_empty() and not game.assign_api(offer, r1).is_empty(), "API work queues once")
	expect(game.device_utilization(1) == 0 and not game.assignment_issue(1, offer).is_empty(), "API delivery consumes no GPU hours and prevents duplicate local dispatch")
	var report := game.settle()
	expect(int(report.api_cost) > 0 and int(report.completed) == 1 and game.cash == cash and game.api_orders.is_empty(), "API work is delivered with a monthly expense and cleared from the queue")


func verify_quarterly_deployment() -> void:
	var game := Business.new()
	var old_model := market_model_id("Qwen2.5-32B-Instruct")
	var new_model := market_model_id("DeepSeek-R1-Distill-Qwen-32B")
	expect(game.purchase_rack().is_empty() and game.lease(1).is_empty() and game.set_quiet(true).is_empty(), "Prepare the quarterly deployment route")
	var opening_batch := game.open_models().duplicate()
	while game.month() <= 3 and not game.finished:
		if game.month() == 3 and game.last_of_month():
			break
		run_campaign_day(game)
		if game.awaiting_next_month() and game.month() < 3:
			game.advance_month(false)
	expect(game.day == ModelMarket.day_from_date("2025-03-31") and game.open_models() == opening_batch, "The active deployment catalogue is fixed throughout the quarter")
	expect(game.set_model(1, old_model).is_empty(), "An opening model can still be deployed at the first quarter boundary")
	game.settle()
	expect(game.advance_month(false).is_empty(), "Change the quarter at the month transition")
	expect(ModelMarket.quarter_start(game.day) == game.day and ModelMarket.date_label(game.day) == "2025-04-01", "Quarter rotation uses the real calendar")
	expect(game.can_install_model(new_model) and not game.can_install_model(old_model), "The new quarter adds released weights and retires the old choice")
	var order := game.quote_order(Business.Service.SINGLE, 0, 0)
	expect(game.assignment_issue(1, order).is_empty() and game.installed[1] == old_model, "A retired deployment can still accept compatible orders")
	var restored := Business.new()
	expect(restored.restore_snapshot(game.snapshot()) and restored.installed[1] == old_model and restored.open_models() == game.open_models(), "An active deployment and its current catalogue survive loading")
	expect(restored.set_model(1, new_model).is_empty() and not restored.set_model(1, old_model).is_empty(), "Switching away from an old deployment respects the current catalogue")
	for period in range(1, 25, 3):
		game.day = game.first_day_of_month(period)
		var tiers := {}
		for id in game.open_models():
			var model := game.model_data(id)
			expect(int(model.weights.day) <= game.day, "Quarterly deployments never precede their real weights release")
			tiers[model.quality] = true
		expect(tiers.size() == 3, "Every quarter keeps light, medium and high quality choices")


func verify_quarterly_hardware_market() -> void:
	var game := Business.new()
	var categories := {}
	for card in Business.HARDWARE:
		var sprite := "res://assets/gpu_%s.png" % card.key
		expect(ResourceLoader.exists(sprite, "Texture2D"), "Every market SKU has an importable sprite: %s" % card.name)
		var first := HardwareMarket.first_stock_day(card.key)
		expect(first > 0 and ModelMarket.date_label(first) >= card.in_market_since and HardwareMarket.stock_on(first).has(card.key), "Every catalogue model has a stock batch after its source date: %s" % card.name)
		categories[card.category] = int(categories.get(card.category, 0)) + 1
	expect(categories.keys().size() == 3 and categories.gaming >= 18 and categories.workstation >= 13 and categories.compute >= 15, "The market covers games, workstations and data center compute")
	var a100 := hardware_slot("a100")
	var h100 := hardware_slot("h100")
	var rtx5090 := hardware_slot("rtx5090")
	var b300 := hardware_slot("b300")
	var mi350p := hardware_slot("mi350p")
	var rtx5050 := hardware_slot("rtx5050")
	expect(game.stock_available(a100) and game.stock_available(h100) and game.used_available(h100), "The January catalogue includes established cards and a used channel")
	expect(not game.stock_available(rtx5090) and not game.used_available(rtx5090) and not game.stock_available(b300), "Future cards are unavailable at the start")
	expect(game.purchase_rack().is_empty(), "A GPU purchase needs a physical cabinet")
	var new_price := game.purchase_price(a100)
	var start_cash := game.cash
	expect(game.purchase(a100).is_empty() and game.cash == start_cash - new_price and game.owned[a100], "A January new-stock purchase uses its displayed price and occupies the cabinet")
	var old_snapshot := game.snapshot()
	for field in ["leased", "owned", "bought_on", "installed", "jobs"]:
		old_snapshot[field].resize(Business.CLASSIC_CARD_COUNT)
	var restored := Business.new()
	expect(restored.restore_snapshot(old_snapshot) and restored.owned[a100] and restored.owned.size() == Business.HARDWARE.size(), "Old six-SKU saves retain equipment and gain the larger catalogue")
	var first_historical_catalogue := game.snapshot()
	for field in ["leased", "owned", "bought_on", "installed", "jobs"]:
		first_historical_catalogue[field].resize(17)
	expect(restored.restore_snapshot(first_historical_catalogue) and restored.owned[a100] and restored.racks.has(a100), "Earlier historical saves with 17 SKUs retain installed hardware")
	var march31 := ModelMarket.day_from_date("2025-03-31")
	var april1 := march31 + 1
	game.day = march31
	var march_a100 := game.purchase_price(a100, true)
	var march_h100 := game.purchase_price(h100, true)
	var march_resale := game.resale_value(a100)
	expect(not game.stock_available(rtx5090) and game.stock_available(h100), "A first-quarter inventory is stable through March 31")
	game.day = april1
	expect(game.stock_available(rtx5090) and not game.stock_available(h100) and game.used_available(h100), "On April 1 new stock rotates while the retired H100 can still be purchased used")
	expect(not game.stock_available(rtx5050) and not game.used_available(rtx5050), "A catalogue entry cannot be purchased before its scheduled first batch")
	expect(game.owned[a100] and game.device_active(a100) and game.racks.has(a100), "Stock rotation does not remove or move previously installed hardware")
	expect(game.purchase_price(a100, true) < march_a100 and game.purchase_price(h100, true) > march_h100, "Substitute supply lowers the A100 price and scarce H100 stock raises its used quote")
	expect(game.resale_value(a100) < march_resale, "The same market adjustment is reflected in the owned card's resale value")
	start_cash = game.cash
	var used_price := game.purchase_price(a100, true)
	var proceeds := game.resale_value(a100)
	expect(game.sell(a100).is_empty() and game.cash == start_cash + proceeds and game.racks.has(-1), "Selling pays the current resale value and frees the cabinet")
	expect(game.purchase(a100, true).is_empty() and game.cash == start_cash + proceeds - used_price, "Used re-purchase charges the current ask")
	expect(game.resale_value(a100) < used_price, "The spread prevents a same-day resale profit")
	expect(not game.purchase_issue(h100).is_empty(), "A withdrawn SKU cannot be bought through the new-stock path")
	game.location = Business.Site.SHARED
	expect(game.rack_limit() == Business.HOSTED_RACK_LIMIT, "Adding new SKUs does not change six-cabinet site capacity")
	expect(game.purchase_rack().is_empty(), "Add a second cabinet for used hardware")
	game.cash = 300_000
	expect(game.purchase(h100, true).is_empty() and game.owned[h100], "The H100 can be bought used at the appropriate facility")
	expect(not game.used_available(rtx5090), "A newly introduced SKU does not immediately enter the used channel")
	game.day = ModelMarket.day_from_date("2025-07-01")
	expect(game.used_available(rtx5090), "A previously stocked card enters the used channel next quarter")
	expect(game.stock_available(rtx5050) and not game.used_available(rtx5050), "A released new SKU becomes purchasable in its first batch")
	game.day = ModelMarket.day_from_date("2025-10-01")
	expect(game.stock_available(b300) and not game.stock_available(mi350p), "Only sourced contemporary high-end stock enters the autumn catalogue")
	game.day = ModelMarket.day_from_date("2026-10-01")
	expect(game.stock_available(mi350p), "MI350P enters after its documented commercial configuration")
	for month in range(1, 34, 3):
		var start := game.first_day_of_month(month)
		var current := HardwareMarket.stock_on(start)
		expect(not current.is_empty() and current == HardwareMarket.stock_on(game.first_day_of_month(month + 3) - 1), "The same stock is offered for the entire quarter")
		if month > 1:
			expect(current != HardwareMarket.stock_on(start - 1), "The stock list changes at every boundary, including extended campaigns")


func verify_used_hardware() -> void:
	var game := Business.new()
	var a100 := hardware_slot("a100")
	var offers := game.used_offers(a100)
	var standard: Dictionary = offers[1]
	var heavy: Dictionary = offers[2]
	expect(offers.size() == 3 and heavy.price < standard.price and heavy.maintenance > standard.maintenance, "A lower-condition offer trades a lower upfront price for higher daily maintenance")
	expect(heavy.remaining == 1 and game.purchase_rack().is_empty(), "The first batch has one heavy-use A100 and purchases still require a cabinet")
	var cash_before := game.cash
	expect(game.purchase(a100, true, "heavy").is_empty() and game.cash == cash_before - int(heavy.price), "Purchasing a used offer charges that grade and consumes one unit")
	var condition_before := game.used_hardware.condition(a100)
	expect(game.used_offers(a100)[2].remaining == 0 and condition_before == heavy.condition, "Purchased stock and equipment retain the selected condition")
	expect(game.resale_value(a100) < int(heavy.price) and game.forecast().maintenance == heavy.maintenance, "Condition changes the resale quote and goes into the operating bill")
	expect(game.set_campaign(1).is_empty() and game.set_quiet(true).is_empty(), "A used card can take normal work")
	place(game, a100, 0)
	expect(not game.service_equipment(a100).is_empty(), "An active job blocks refurbishment")
	game.forecast()
	expect(game.used_hardware.condition(a100) == condition_before, "Reading a forecast does not cause wear")
	var worked := game.settle()
	expect(game.used_hardware.condition(a100) < condition_before and worked.maintenance == heavy.maintenance, "Settling work records wear once and charges the quoted maintenance for that day")
	while not game.jobs[a100].is_empty() and not game.finished:
		game.settle()
	var restored := Business.new()
	expect(restored.restore_snapshot(game.snapshot()) and restored.snapshot() == game.snapshot(), "An owned card and sold-out grade survive saving and loading")
	var legacy := game.snapshot()
	legacy.erase("used_hardware")
	var migrated := Business.new()
	expect(migrated.restore_snapshot(legacy) and migrated.owned[a100] and migrated.used_hardware.condition(a100) == HardwareMarket.FULL_CONDITION, "Saves without condition records keep their equipment and start at full condition")
	var setup_cost := restored.equipment_service_cost(a100)
	var service_cash := restored.cash
	var earlier_quote := restored.resale_value(a100)
	expect(restored.service_equipment(a100).is_empty() and restored.cash == service_cash - setup_cost and restored.resale_value(a100) > earlier_quote, "Refurbishment restores condition and deducts the displayed fee once")
	expect(restored.device_maintenance(a100) == int(Business.HARDWARE[a100].maintenance) and not restored.service_equipment(a100).is_empty(), "Refurbishment restores base maintenance and cannot be repeatedly charged")
	expect(restored.sell(a100).is_empty() and not restored.purchase(a100, true, "heavy").is_empty(), "Reselling does not recreate a sold-out lot")
	var restock := HardwareMarket.used_week(restored.day) + 7
	while restored.day < restock and not restored.finished:
		restored.settle()
	expect(restored.used_offers(a100)[2].remaining > 0 and restored.purchase(a100, true, "heavy").is_empty(), "Monday restocks permit a newly available purchase")


func hardware_slot(key: String) -> int:
	for slot in range(Business.HARDWARE.size()):
		if Business.HARDWARE[slot].key == key:
			return slot
	return -1


func verify_historical_contract() -> void:
	var game := Business.new()
	game.day = ModelMarket.day_from_date("2025-03-12")
	expect(game.purchase_rack().is_empty() and game.lease(0).is_empty(), "Prepare the lower-throughput contract card")
	expect(game.sign_long_contract(0).is_empty(), "Early work fits the contract card")
	var signed_day := game.long_contract_signed_day
	game.day = ModelMarket.day_from_date("2025-03-23")
	expect(int(game.forecast().contract_penalty) == 0 and game.device_utilization(0) < 1.0, "Earlier workloads fit without maxing out the card")
	game.day += 1
	expect(game.contract_work() > game.capacity(0) and game.device_utilization(0) == 1.0, "The March 24 release surge fills the reserved card beyond its capacity")
	var failed := game.forecast()
	expect(int(failed.long_contract_income) == 0 and int(failed.contract_penalty) == Business.LONG_CONTRACT_PENALTY, "An uncovered shortfall loses the daily fee and accrues a penalty")
	var future_api := market_model_id("GPT-6.3 Astra")
	expect(not game.set_contract_backup(future_api).is_empty(), "A future API cannot be selected as backup")
	expect(game.set_contract_backup(market_model_id("DeepSeek V3 0324")).is_empty(), "The newly available API can cover the shortfall")
	var covered := game.settle()
	expect(int(covered.long_contract_income) == Business.LONG_CONTRACT_RATE and int(covered.api_cost) > 0 and int(covered.contract_penalty) == 0, "Backup preserves the signed price and books only the overflow expense")
	expect(game.long_contract_signed_day == signed_day, "Covering a shortage does not restart the contract")
	expect(not game.sign_long_contract(0).is_empty(), "One historical contract can be signed in a given month")
	game.day = ModelMarket.day_from_date("2025-04-01")
	expect(game.sign_long_contract(0).is_empty() and game.contract_backup == -1, "Another contract can be signed next month with fresh backup terms")


func verify_historical_campaign() -> void:
	var route := Business.new()
	expect(route.purchase_rack().is_empty() and route.lease(1).is_empty() and route.set_quiet(true).is_empty(), "Prepare the historical main campaign")
	var january_end := route.first_day_of_month(2) - 1
	while route.day < january_end:
		run_campaign_day(route)
	expect(not route.month_closed and route.history.size() == 30 and route.last_of_month(), "January 30 does not close the calendar month")
	run_campaign_day(route)
	expect(route.awaiting_next_month() and route.monthly_bill().overhead == 31 * Business.OPERATING_COST, "January bills every calendar day once")
	expect(route.advance_month(true).is_empty() and route.chapter() == 2, "The first transition and shared facility remain reachable")
	expect(route.purchase_rack().is_empty() and route.lease(0).is_empty(), "Expand the hosted fleet")
	for period in range(2, 25):
		if period == 4:
			var developer := Business.new()
			expect(developer.restore_snapshot(route.snapshot()), "Chapter four can branch into park development from a normal save")
			verify_chengdu_park(developer)
		if period == Business.HISTORICAL_CHAPTER_STARTS[Business.REVIEW_CHAPTER - 1]:
			expect(route.start_listing_review().is_empty(), "Listing preparation starts in January 2026")
		while not route.awaiting_next_month() and not route.finished:
			run_campaign_day(route)
		expect(route.awaiting_next_month() and route.month() == period, "A historical period closes at the expected month")
		if period < Business.HISTORICAL_LISTING_MONTH:
			expect(not route.complete_listing(0).is_empty(), "The whole historical timeline precedes an offering")
			if not route.advance_month(false).is_empty():
				return
	expect(route.day == 730 and route.history.size() == 730, "The campaign reaches December 31, 2026 in calendar order")
	var raw := var_to_bytes({"version": Store.VERSION, "game": route.snapshot(), "ui": {}})
	var packed := Store.pack({"version": Store.VERSION, "game": route.snapshot(), "ui": {}})
	expect(packed.size() < Store.MAX_SAVE_BYTES and packed.size() < raw.size(), "The complete two-year operating record fits the save budget")
	var restored := Business.new()
	expect(restored.restore_snapshot(Store.unpack(packed).game), "The full historical ledger can be restored")
	expect(not restored.listing_issue(0).is_empty() and restored.submit_financials().is_empty(), "A current financial filing is required for the historical IPO")
	var listing_check := restored.listing_issue(0)
	expect(listing_check.is_empty(), "The historical campaign remains winnable: %s %s" % [listing_check, restored.listing_metrics()])
	var before_ipo := restored.cash
	expect(restored.complete_listing(0).is_empty() and restored.listed() and not restored.finished, "A qualified company can keep operating after its IPO")
	expect(not restored.complete_listing(0).is_empty() and restored.cash == before_ipo + Business.LISTING_OFFERS[0].proceeds, "The IPO deposits funds only once")
	verify_public_company(restored)


func verify_public_company(game: Business) -> void:
	var legacy := game.snapshot()
	legacy.erase("company")
	legacy.end_reason = "listed"
	legacy.finished = true
	var migrated := Business.new()
	expect(migrated.restore_snapshot(legacy) and migrated.listed() and migrated.cash == game.cash and not migrated.finished, "An old IPO ending opens post-listing play without paying again")
	var opening_day := int(migrated.company.listed_on)
	var sample_day := ModelMarket.day_from_date("2025-01-03")
	var recorded := CompanyRules.sector_quote(sample_day)
	var replay := CompanyRules.sector_quote(opening_day + 1, opening_day)
	expect(CompanyRules.quote_days.size() == 412 and recorded.sample_day == sample_day, "The bundled CSV can be queried by its original trading dates")
	expect(replay.sample_day == sample_day and replay.bps == recorded.bps, "The first post-coverage session replays the first recorded NVDA return")
	expect(CompanyRules.sector_quote(opening_day + 2, opening_day).sample_day == 0 and CompanyRules.sector_quote(opening_day + 4, opening_day).sample_day == ModelMarket.day_from_date("2025-01-06"), "The replay skips weekends without skipping a historical return")
	var issue_price := int(migrated.company.close)
	expect(migrated.advance_month(false).is_empty(), "The migrated IPO can reach a replay session")
	var replayed_close := run_campaign_day(migrated)
	var weighted_return := roundi(int(recorded.bps) * float(CompanyRules.stock.nvda_weight))
	expect(replayed_close.sector_quote == replay and migrated.company.close == roundi(issue_price * (1.0 + weighted_return / 10_000.0)), "The applied sample and stock move are saved with the trading session")
	var saved_quotes := CompanyRules.quotes
	var saved_days := CompanyRules.quote_days
	var saved_source := CompanyRules.quote_source
	var saved_source_name := CompanyRules.quote_source_name
	var saved_cutoff := CompanyRules.last_quote_day
	CompanyRules.load_quotes({"source": "Smoke test fixture", "closes": [["2026-12-31", 10000.0], ["2027-01-04", 11000.0]]})
	expect(CompanyRules.sector_quote(ModelMarket.day_from_date("2027-01-03")).bps == 0, "Missing closes between dated trading sessions do not consume later prices")
	expect(game.advance_month(false).is_empty(), "Proceed from the IPO to January 2027")
	game.awareness = 100
	game.public_favor = 100
	var site: Dictionary = CompanyRules.centers.singapore
	verify_regional_parks(game)
	var cash := game.cash
	game.cash -= int(site.land)
	game.company.centers.singapore = 0
	expect(game.invest_center("singapore").is_empty() and not game.invest_center("singapore").is_empty(), "A legacy overseas plot can complete its old investment once")
	expect(game.cash == cash - int(site.land) - int(site.build) and game.forecast().center_income == 0, "No capacity is rented before the center opens")
	var model := market_model_id("Grok 4")
	var call := {"work": 100}
	var base_cost := game.api_cost(call, model)
	expect(game.negotiate_provider("xai").is_empty() and not game.negotiate_provider("xai").is_empty(), "A reputable company can negotiate an API discount once per partner")
	expect(game.forecast().partner_fee == int(CompanyRules.providers.xai.fee) and game.api_cost(call, model) == base_cost, "Negotiation accrues its fee before the discount starts")
	var quote_day := ModelMarket.day_from_date("2027-01-04")
	while game.day < quote_day:
		run_campaign_day(game)
	var previous_price := int(game.company.close)
	run_campaign_day(game)
	expect(int(game.company.close) == roundi(previous_price * 1.065), "The fictional company price reacts to the dated NVDA return")
	while game.api_cost(call, model) == base_cost and not game.finished:
		run_campaign_day(game)
	expect(game.api_cost(call, model) == roundi(base_cost * 0.84), "The negotiated API price applies after activation")
	expect(game.hire_accountant().is_empty() and game.forecast().accountant_wages == int(CompanyRules.accounting.daily), "A senior accountant adds payroll and opens financing")
	var advance := game.receivable_offer()
	var before_advance := game.cash
	expect(advance > 0 and game.factor_receivables().is_empty() and game.cash == before_advance + advance, "Factoring raises cash against past deliveries only once")
	expect(not game.factor_receivables().is_empty() and game.forecast().factoring_fee > 0, "Factoring books its fee and cannot double-finance the same month")
	var restored := Business.new()
	expect(restored.restore_snapshot(game.snapshot()) and restored.snapshot() == game.snapshot(), "Post-IPO deals, prices, projects and factoring survive loading")
	while not game.month_closed and not game.finished:
		run_campaign_day(game)
	var bill := game.monthly_bill()
	expect(game.cash == before_advance + int(bill.net) and game.history.back().receivable_advance == advance, "Monthly receipts are reduced by the cash already advanced")
	expect(game.company.filed_month == game.month(), "The accountant files the monthly statement automatically")
	expect(bill.center_income > 0 and bill.center_cost > 0, "An operating center accrues regional income and costs")
	CompanyRules.quotes = saved_quotes
	CompanyRules.quote_days = saved_days
	CompanyRules.quote_source = saved_source
	CompanyRules.quote_source_name = saved_source_name
	CompanyRules.last_quote_day = saved_cutoff
	verify_treasury(game)


func verify_treasury(game: Business) -> void:
	expect(game.treasury.share_count() == 150_000 and game.treasury.funds.public_shares == 30_000, "The standard IPO adds 30,000 public shares and tracks founder ownership")
	var prior_save := game.snapshot()
	prior_save.erase("treasury")
	var migrated := Business.new()
	expect(migrated.restore_snapshot(prior_save) and migrated.treasury.snapshot() == game.treasury.snapshot(), "Old listed saves rebuild share ownership and settled earnings without paying past dividends")
	expect(not game.declare_dividend(1).is_empty(), "A non-quarter month cannot approve dividends")
	var cash_before := game.cash
	var worth_before := game.net_worth()
	expect(game.place_deposit(50_000).is_empty() and game.cash == cash_before - 50_000 and game.net_worth() == worth_before, "Term deposit moves cash to an asset and preserves company net worth")
	expect(not game.place_deposit(50_000).is_empty() and game.treasury_flows(game.month()).deposit_principal_placed == 50_000, "One active deposit is recorded outside operating profit")
	var early := Business.new()
	expect(early.restore_snapshot(game.snapshot()), "An active term deposit survives loading")
	expect(early.withdraw_deposit().is_empty() and not early.withdraw_deposit().is_empty() and early.cash == cash_before and early.treasury_flows(early.month()).deposit_interest == 0, "Early withdrawal returns principal only and cannot pay twice")

	var matures_on := int(game.treasury.funds.deposit.matures_on)
	var interest := int(game.treasury.funds.deposit.interest)
	while game.day < matures_on - 1:
		if game.awaiting_next_month():
			game.advance_month(false)
		else:
			run_campaign_day(game)
	var before_maturity := game.cash
	run_campaign_day(game)
	expect(game.day == matures_on and game.cash == before_maturity + 50_000 + interest, "Term maturity returns principal and interest on the saved date")
	expect(game.treasury_flows(game.month()).deposit_interest == interest and game.treasury.funds.deposit.is_empty(), "Deposit interest appears separately in the monthly cash flows")

	while not game.month_closed:
		run_campaign_day(game)
	var amount := 150_000
	expect(game.month() % 3 == 0 and game.dividend_limit() >= amount, "A funded and disclosed quarter has a dividend budget")
	var before_dividend := game.cash
	var retained := int(game.treasury.funds.retained)
	var opening_price := int(game.company.close)
	expect(game.declare_dividend(amount).is_empty() and not game.declare_dividend(amount).is_empty(), "One dividend can be approved per disclosed quarter")
	expect(game.cash == before_dividend and game.spendable_cash() == before_dividend - amount and game.treasury.funds.retained == retained - amount, "Approval reserves the cash without paying it and reduces distributable earnings")
	var restored := Business.new()
	expect(restored.restore_snapshot(game.snapshot()) and restored.advance_month(false).is_empty(), "Pending dividends can be loaded before the ex-date")
	expect(restored.company.close == maxi(1, opening_price - 100) and restored.cash == before_dividend, "Ex-dividend reduces the reference price by one yuan before paying shareholders")
	var report := run_campaign_day(restored)
	expect(restored.cash == before_dividend - amount and restored.treasury.funds.founder_cash == 120_000, "Payment deducts the full distribution from the company and credits only the founder's share")
	expect(restored.treasury_flows(restored.month()).dividends_paid == amount and report.net == report.revenue - report.costs, "The cash dividend is reported separately from operating profit")
	var paid := Business.new()
	expect(paid.restore_snapshot(restored.snapshot()), "A paid distribution remains paid after loading")
	run_campaign_day(paid)
	expect(paid.cash == restored.cash and paid.treasury.funds.founder_cash == 120_000, "Loading and advancing cannot pay the same dividend twice")
	verify_construction_lending(paid)


func verify_construction_lending(game: Business) -> void:
	var id := "guiyang"
	game.awareness = 100
	expect(not game.invest_center(id, true).is_empty() and not game.invest_center(id).is_empty(), "New projects must use the city selection workflow")
	game.cash -= int(CompanyRules.centers[id].land)
	game.company.centers[id] = 0
	var cash_before := game.cash
	var value_before := game.property_value()
	var principal := game.construction_credit(id)
	expect(game.invest_center(id, true).is_empty() and not game.invest_center(id, true).is_empty(), "A single loan is approved against the project once")
	var loan: Dictionary = game.lending.projects[id]
	var start_drawn := int(loan.drawn)
	var own_funds := int(CompanyRules.centers[id].build) - principal
	expect(principal == 432_000 and start_drawn == 216_000 and game.cash == cash_before - own_funds, "The player pays 40 percent and the bank pays the contractor directly in stages")
	expect(game.property_value() == value_before + own_funds + start_drawn and game.forecast().construction_interest == 53 and game.principal_due() == 0, "Work in progress includes amounts actually paid and accrues interest on the first draw only")
	var restored := Business.new()
	expect(restored.restore_snapshot(game.snapshot()) and restored.lending.projects[id] == loan, "Funded construction and its tranche dates survive loading")
	while restored.day < int(loan.second_draw_on):
		run_campaign_day(restored)
	expect(restored.cash == cash_before - own_funds and restored.lending.construction_balance() == principal, "The second draw pays only the contractor and does not increase unrestricted cash")
	expect(restored.forecast().construction_interest == 105 and restored.property_value() == value_before + int(CompanyRules.centers[id].build), "Both actual draws accrue interest and are capitalized")
	while restored.month() < int(loan.first_due_month) or not restored.month_closed:
		if restored.awaiting_next_month():
			expect(restored.settled_loan_payment(restored.month()).is_empty(), "No project principal is charged before the scheduled operating month")
			restored.advance_month(false)
		else:
			run_campaign_day(restored)
	var payment := restored.settled_loan_payment(restored.month())
	expect(payment.construction == {"due": 36_000, "paid": 36_000} and restored.outstanding_debt() == principal - 36_000, "Project principal is collected on the first operating installment date")
	expect(restored.restore_snapshot(restored.snapshot()) and restored.settle().is_empty(), "Reloading a paid project installment cannot duplicate it")


func verify_chengdu_park(game: Business) -> void:
	game.awareness = 100
	var previous := game.snapshot()
	previous.erase("data_center_parks")
	previous.company.centers.chengdu = 0
	var earlier := Business.new()
	expect(earlier.restore_snapshot(previous) and earlier.parks["chengdu"].site_id == "east" and earlier.parks["chengdu"].land_paid == 180_000, "An existing unbuilt land purchase can enter the new site workflow without buying land again")
	expect(earlier.take_park_action("grid", 0).is_empty() and not earlier.take_park_action("design", 0, "liquid").is_empty(), "The smaller grid connection cannot support the higher density plan")
	var starting_cash := game.cash
	expect(not game.take_park_action("grid", 0).is_empty() and game.take_park_action("reserve", 0, "west").is_empty(), "Land must be controlled before the connection decision")
	expect(game.take_park_action("buy", 0, "west").is_empty() and game.cash == starting_cash - 135_000, "The land deposit is credited exactly once")
	expect(game.take_park_action("grid", 0).is_empty() and game.take_park_action("design", 0, "liquid").is_empty(), "West supports the higher density plan")
	expect(game.take_park_action("prelease", 0, "studio").is_empty() and not game.take_park_action("loan", 0).is_empty(), "Preleasing can run alongside review, but financing waits for the review")
	var project := game.parks["chengdu"].phases[0]
	operate_park_until(game, project.review_on)
	expect(game.take_park_action("loan", 0).is_empty(), "Construction starts with the approved phase and first tranche")
	var loan_id := game.parks["chengdu"].loan_id(0)
	var loan: Dictionary = game.lending.projects[loan_id]
	var approved := game.park_construction_credit(0)
	expect(loan.drawn == roundi(approved * 0.30) and game.principal_due() == 0, "The loan draws 30 percent at groundbreaking and remains interest-only")
	var restored := Business.new()
	var chengdu_save := game.snapshot()
	chengdu_save["chengdu_park"] = chengdu_save.data_center_parks.chengdu
	chengdu_save.erase("data_center_parks")
	expect(restored.restore_snapshot(chengdu_save), "A Chengdu-only save migrates without losing staged loans or preleases")
	operate_park_until(restored, project.civil_on)
	expect(restored.lending.projects[loan_id].drawn == approved - roundi(approved * 0.30), "Civil completion releases the middle tranche once")
	expect(not restored.take_park_action("accept", 0).is_empty(), "Civil completion alone cannot trigger handover")
	operate_park_until(restored, project.test_on)
	var bill := restored.forecast()
	expect(bill.park_prelease_penalty > 0 and bill.center_income == 0, "A late energization delays rental income and causes a prelease penalty before handover")
	var negotiated := Business.new()
	expect(negotiated.restore_snapshot(restored.snapshot()) and negotiated.take_park_action("extend", 0).is_empty(), "A delayed phase can trade rent for an extended delivery deadline before the customer walks away")
	expect(negotiated.forecast().park_prelease_penalty == 0 and not negotiated.take_park_action("extend", 0).is_empty(), "A revised contract stops new penalties and cannot be revised repeatedly")
	expect(restored.take_park_action("accept", 0).is_empty() and not restored.take_park_action("accept", 0).is_empty(), "Completed power, equipment and commissioning enable one handover")
	expect(restored.lending.projects[loan_id].drawn == approved and restored.lending.projects[loan_id].first_due_month == restored.month() + 1, "The final tranche lands at handover and starts principal in the next operating month")
	expect(restored.forecast().park_prelease_penalty == 0 and restored.forecast().center_income > 0 and restored.parks["chengdu"].operations(0, restored.day).prelease > 0, "An operating hall earns prelease and incremental spot revenue")
	expect(not restored.take_park_action("grid", 1).is_empty() and not restored.take_park_action("buy", 0, "park", "singapore").is_empty(), "Both expansion paths require listing")
	while (restored.month() < restored.listing_month() or not restored.month_closed) and not restored.finished:
		if restored.awaiting_next_month():
			restored.advance_month(false)
		elif restored.chapter() >= Business.REVIEW_CHAPTER and restored.review_started_on == 0:
			restored.start_listing_review()
		else:
			run_campaign_day(restored)
	expect(restored.submit_financials().is_empty() and restored.complete_listing(0).is_empty() and restored.advance_month(false).is_empty(), "The park route can continue through the real IPO and reach post-listing investment")
	var expansion_cash := restored.cash
	expect(restored.park_phase_issue(0, "singapore").is_empty() and restored.take_park_action("grid", 1).is_empty() and restored.cash < expansion_cash, "After listing the player can choose an overseas plot or spend the same cash on phase-two power")
	expect(restored.restore_snapshot(restored.snapshot()) and restored.take_park_action("design", 1, "liquid").is_empty(), "Phase two tracks the shared land without charging for it again and preserves both timelines")
	var first_opening := int(restored.parks["chengdu"].phases[0].opened_on)
	var expansion := restored.parks["chengdu"].phases[1]
	operate_park_until(restored, expansion.review_on)
	expect(restored.take_park_action("loan", 1).is_empty() and restored.lending.projects.has(restored.parks["chengdu"].loan_id(1)), "Phase two can draw its own construction loan")
	if int(expansion.started_on) > 0:
		operate_park_until(restored, expansion.test_on)
		expect(restored.take_park_action("accept", 1).is_empty() and int(restored.parks["chengdu"].phases[0].opened_on) == first_opening, "Phase two opens without interrupting phase one")


func verify_regional_parks(listed_game: Business) -> void:
	var game := Business.new()
	expect(game.restore_snapshot(listed_game.snapshot()), "Regional projects can branch from a real listed company")
	game.cash = 12_000_000
	expect(game.parks.size() == 27 and CompanyRules.park_regions.size() == 8, "The location catalog includes all requested regions and the existing Frankfurt option")
	var guiyang := game.parks["guiyang"]
	var beijing := game.parks["beijing"]
	var inland: Dictionary = guiyang.profile.sites.park
	var capital: Dictionary = beijing.profile.sites.park
	expect(int(inland.land) == int(inland.area_sqm) * int(inland.land_per_sqm) and inland.power_cost < capital.power_cost, "Land unit price and electricity tariffs feed the actual project costs")
	expect(guiyang.build_cost(0, "air") == 404_544 and guiyang.estimated_duration(inland) < beijing.estimated_duration(capital), "Policy changes the build quote and earliest delivery date")
	var cash_before := game.cash
	for city in ["guiyang", "singapore"]:
		expect(game.take_park_action("buy", 0, "park", city).is_empty() and game.take_park_action("grid", 0, "", city).is_empty(), "Distinct parks share the bank balance and track their own power agreements")
		expect(game.take_park_action("design", 0, "air", city).is_empty() and game.take_park_action("prelease", 0, "lab", city).is_empty(), "Domestic and overseas projects can sign local tenants")
	var singapore := game.parks["singapore"]
	var domestic := guiyang.phases[0]
	var overseas := singapore.phases[0]
	expect(game.cash == cash_before - guiyang.land_paid - singapore.land_paid - int(domestic.grid_paid) - int(overseas.grid_paid), "Project expenses deduct from the same cash once")
	expect(domestic.review_on < overseas.review_on and domestic.grid_on < overseas.grid_on, "City selection gives each project different dates")
	operate_park_until(game, domestic.review_on)
	expect(game.take_park_action("loan", 0, "", "guiyang").is_empty() and not game.take_park_action("loan", 0, "", "singapore").is_empty(), "The faster review authorizes only its matching loan")
	operate_park_until(game, overseas.review_on)
	expect(game.take_park_action("loan", 0, "", "singapore").is_empty(), "A company can finance an overseas build while a domestic project is active")
	var saved := Business.new()
	expect(saved.restore_snapshot(game.snapshot()) and saved.snapshot() == game.snapshot(), "Independent locations and staged loans round-trip together")
	operate_park_until(saved, domestic.test_on)
	expect(saved.take_park_action("accept", 0, "", "guiyang").is_empty() and not saved.take_park_action("accept", 0, "", "singapore").is_empty(), "Only completed projects can release bank funds at acceptance")
	var domestic_loan: Dictionary = saved.lending.projects[guiyang.loan_id(0)]
	expect(domestic_loan.drawn == domestic_loan.total and saved.lending.projects[singapore.loan_id(0)].first_due_month == 0, "Financing stays with its own project")
	operate_park_until(saved, overseas.test_on)
	expect(saved.take_park_action("accept", 0, "", "singapore").is_empty(), "The overseas build reaches acceptance on its own schedule")
	var regional_bill := saved.forecast()
	expect(regional_bill.center_income > 0 and regional_bill.client_revenue.has("贵阳模型服务商") and regional_bill.client_revenue.has("新加坡模型服务商"), "Both online sites pay local rent into the company books")


func operate_park_until(game: Business, end_day: int) -> void:
	while game.day < end_day and not game.finished:
		if game.awaiting_next_month():
			game.advance_month(false)
		else:
			run_campaign_day(game)


func market_model_id(name: String) -> int:
	for id in ModelMarket.models:
		if ModelMarket.models[id].name == name:
			return id
	return -1


func verify_staff_and_portfolio() -> void:
	var company := Business.new(false)
	expect(not company.purchase(1).is_empty() and not company.set_crew(1).is_empty(), "Opening company has no GPU procurement or staff unlocked")
	company.location = Business.Site.PARK
	company.delivered = 10
	company.day = Business.DAYS_PER_MONTH + 6
	company.cash = 650_000
	expect(company.purchase_rack().is_empty() and company.purchase_rack().is_empty(), "Two cabinets can hold the rental and the purchased device")
	expect(company.lease(1).is_empty() and company.set_model(1, 1).is_empty(), "Prepare a rented H100")
	var before_buy := company.cash
	expect(company.purchase(1).is_empty() and company.cash == before_buy - int(Business.HARDWARE[1].price), "Buy out a leased H100")
	expect(company.owned[1] and not company.leased[1] and company.installed[1] == 1, "Buyout keeps the model and ends the device rent")
	expect(company.purchase_issue(3).is_empty() and company.purchase(4).is_empty(), "H800 and B200 become available at the appropriate site")
	expect(company.forecast().hardware == 0 and company.forecast().maintenance == 2_650, "Purchased cards pay maintenance instead of rent")
	expect(company.set_crew(1).is_empty() and company.auto_dispatch, "An engineer can be delegated dispatch")
	var opening_quote := company.resale_value(1)
	place(company, 1, 1)
	expect(company.dispatch_by_crew() == 1 and company.jobs[1].order.id == company.orders()[1].id, "The engineer fills an idle card and preserves the manual assignment")
	expect(int(company.jobs[4].order.type) == Business.Service.MULTI, "The engineer chooses a compatible model and excludes fine-tuning")
	expect(not company.sell(1).is_empty(), "A live workload prevents selling its card")
	expect(company.set_crew(0).is_empty() and company.forecast().wages == 3_500, "Dismissal cannot erase wages already owed for the day")
	var junior_day := company.settle()
	expect(junior_day.crew_orders == 1 and junior_day.wages == 3_500 and company.forecast().wages == 0, "Wages and delegated work appear in the report exactly once")
	var resale := company.resale_value(1)
	var before_sell := company.cash
	expect(resale < opening_quote and company.sell(1).is_empty() and company.cash == before_sell + resale, "An idle H100 can be sold for its depreciated cash value")
	expect(not company.device_active(1) and company.installed[1] == -1, "Selling removes the device and its deployment")
	expect(company.set_crew(2).is_empty() and company.auto_dispatch, "The operations team can run automatically")
	var senior_day := company.settle()
	expect(senior_day.training == 1 and senior_day.crew_orders == 1 and company.installed[4] == 1, "The team deploys the promised base model and dispatches fine-tuning at settlement")
	expect(senior_day.wages == 7_500 and company.crew_dispatched == 0, "Senior payroll and daily assignment capacity settle separately")

	var fleet := Business.new(false)
	fleet.day = Business.DAYS_PER_MONTH + 1
	fleet.location = Business.Site.PARK
	fleet.delivered = Business.EXPANSION_DEALS
	fleet.cash = 650_000
	expect(not fleet.purchase(5).is_empty(), "B300 requires a full facility")
	expect(fleet.sign_location(Business.Site.FULL).is_empty() and fleet.purchase_rack().is_empty() and fleet.purchase(5).is_empty(), "A full facility opens the B300 market")
	expect(fleet.active_slots() == 1 and fleet.equipment_value() == fleet.resale_value(5), "The portfolio contributes its resale value to net worth")

	var noisy := Business.new(false)
	noisy.neighbors = 21
	noisy.delivered = 3
	expect(noisy.purchase_rack().is_empty(), "Prepare a cabinet for the noise check")
	expect(noisy.lease(2).is_empty() and noisy.set_crew(1).is_empty(), "An engineer is available in a noisy home")
	expect(noisy.dispatch_by_crew() == 0, "Auto-dispatch does not knowingly trigger home eviction")


func place(game: Business, slot: int, offer: int) -> void:
	var orders: Array[Dictionary] = game.orders()
	if offer >= orders.size():
		expect(false, "Expected order %d on day %d" % [offer, game.day])
		return
	var issue: String = game.assign(slot, orders[offer])
	expect(issue.is_empty(), "Day %d can assign %s to slot %d: %s" % [game.day, orders[offer].title, slot, issue])


func expect(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)
