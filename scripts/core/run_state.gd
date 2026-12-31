class_name ShopRunState
extends RefCounted

static func new_run(seed_value: int) -> Dictionary:
	ShopCatalog.initialize()
	var inventory: Dictionary = {}
	for id in ShopCatalog.balance.starting_items: inventory[id] = 1
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	var run: Dictionary={
		"id":str(Time.get_unix_time_from_system()) + "-" + str(seed_value),
		"phase":"INITIAL_SUPPORT", "day":1, "customer_index":0,
		"cash":int(ShopCatalog.balance.starting_cash), "inventory":inventory,
		"stacks":{}, "supports":[], "initial_support":"", "support_offers":[],
		"condition":{"id":"neutral"}, "schedule":[], "sale_offers":[], "buy_offers":[],
		"sale_rerolls":1, "buy_rerolls":1, "rng_state":str(rng.state), "action_seq":0,
		"item_rules_version":3, "goal_item":"", "item_runtime":{},
		"demand_rules_version":2, "demand_rng_state":str(rng.state), "visit_plan_day":0, "visit_plan":[], "last_variant_by_customer":{},
		"support_rules_version":2, "support_runtime":ShopSupportRules.runtime(),
		"next_bonus":0, "stats":{"sales":0,"buys":0,"rerolls":0,"bonuses":0,"perfect":0,"services":0},
		"management":ShopManagement.state(1), "service_stats":ShopManagement.stats(), "day_service_baseline":ShopManagement.stats(),
		"ledger":ShopLedger.blank(), "day_ledger":ShopLedger.blank(),
		"day_baseline":{}, "day_summary":{}, "last_sale":{}, "result":{}, "abandoned":false
	}

	ShopBusiness.install(run,seed_value,1)
	return run

static func capacity(run: Dictionary) -> int:
	return int(ShopCatalog.balance.capacity) + (6 if "capacity" in run.supports else 0)

static func total(run: Dictionary) -> int:
	var count: int = 0
	for quantity in run.inventory.values(): count += int(quantity)
	return count

static func permanent_count(run: Dictionary) -> int:
	var count: int = 0
	for id in run.inventory:
		if not ShopCatalog.item(id).consumable: count += int(run.inventory[id])
	return count

static func removable(run: Dictionary, id: String) -> bool:
	if int(run.inventory.get(id, 0)) < 1: return false
	return ShopCatalog.item(id).consumable or permanent_count(run) > 1

static func remove_copy(run: Dictionary, id: String) -> void:
	run.inventory[id] = int(run.inventory[id]) - 1
	if int(run.inventory[id]) <= 0:
		run.inventory.erase(id)
		run.stacks.erase(id)
		run.get("item_runtime",{}).erase(id)

static func add_copy(run: Dictionary, id: String) -> void:
	run.inventory[id] = int(run.inventory.get(id, 0)) + 1
	if id=="merchant_ledger" and not run.get("item_runtime",{}).has(id):
		run.item_runtime[id]={"remainder":0}
