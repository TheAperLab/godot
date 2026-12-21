extends SceneTree

const Business = preload("res://scripts/business.gd")
var failures := 0


func _initialize() -> void:
	var game := Business.new()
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

	expect(game.day == 2 and game.delivered == 2, "Initial rentals delivered")
	expect(game.service_open(Business.Service.SINGLE), "Two rental deliveries unlock model calls")
	expect(not game.sign_location(1).is_empty(), "Colocation requires three deliveries")
	expect(game.set_quiet(false).is_empty() and game.set_price(0).is_empty(), "Market and noise choices reset for the next day")
	expect(game.set_campaign(1).is_empty(), "Advertise for the next batch")
	expect(game.set_model(0, 0).is_empty(), "Deploy DeepSeek Flash")
	place(game, 0, 0)
	place(game, 1, 1)
	game.settle()
	expect(game.day == 3 and game.delivered == 4, "Eligible to enter colocation")
	expect(game.sign_location(1).is_empty(), "Colocation agreement becomes available")
	expect(game.forecast().site == 5_000 and game.forecast().goodwill == 0, "Colocation charges site rent without neighbor loss")
	expect(game.service_open(Business.Service.MULTI) and not game.service_open(Business.Service.TRAINING), "Colocation unlocks concurrency but not training")
	expect(game.lease(2).is_empty() and game.set_campaign(1).is_empty(), "Add the MI300 and fill the order book")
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
	expect(game.day == 5 and game.delivered == 10, "Three types of orders counted consistently")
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

	var eviction := Business.new()
	expect(eviction.lease(2).is_empty() and eviction.set_price(1).is_empty(), "Stage a loud home job")
	eviction.neighbors = 21
	place(eviction, 2, 0)
	expect(eviction.neighbors + int(eviction.forecast().goodwill) <= Business.EVICTION_THRESHOLD, "Estimate warns before eviction")
	eviction.settle()
	expect(eviction.finished and eviction.end_reason == "evicted", "Noise can end the run")
	expect(eviction.settle().is_empty(), "A finished run cannot settle again")
	if failures == 0:
		print("Expansion smoke test passed.")
	quit(1 if failures > 0 else 0)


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
