class_name ShopTestFixtures
extends RefCounted

# Historical tests manually construct different days/customers. Preserve their
# original fixed-demand scenarios; PATCH08 independently covers real v2 visits.
static func legacy_customers(run: Dictionary) -> void:
	ShopBusiness.install(run)
	run.demand_rules_version=1;run.demand_rng_state="0"
	run.visit_plan=[];run.visit_plan_day=0;run.last_variant_by_customer={}

static func strip_demand_fields(run: Dictionary) -> void:
	for key in ["demand_rules_version","demand_rng_state","visit_plan_day","visit_plan","last_variant_by_customer"]: run.erase(key)

# Historical migration/control cases must actually use the old item pool. The
# PATCH11 suite tests the new initial draft and v3 transactions independently.
static func start_legacy(game: ShopRunController, seed_value: int, item_version: int = 1) -> void:
	game.data.run=ShopRunState.new_run(seed_value)
	ShopBusiness.install(game.run())
	game.run().item_rules_version=item_version
	game._random_restore()
	game.run().support_offers=ShopItemRules.initial_offers(game.run(),game.rng)
	game._commit()
