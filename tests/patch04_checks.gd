extends SceneTree
var checks: int=0
var failures: int=0
const NEUTRAL={"subtype":"unused","like":"unused","dislike":"unused"}
func expect(value: bool, label: String) -> void:
	checks+=1
	if not value: failures+=1;push_error("PATCH04 CHECK: "+label)
func fixture() -> ShopRunController:
	var game=ShopRunController.new(false);ShopTestFixtures.start_legacy(game,42);game.choose_support(game.run().support_offers[0],game.run().action_seq)
	ShopTestFixtures.legacy_customers(game.run())
	var run: Dictionary=game.run();run.supports=[];run.inventory={"apprentice_sword":1};run.stacks={};run.cash=3900;run.condition={"id":"neutral"};run.next_bonus=0
	run.sale_offers=["apprentice_sword"];run.schedule[0]="swordswoman";run.day=2;run.management=ShopManagement.state(2)
	return game
func legacy_v3(data: Dictionary) -> Dictionary:
	var old: Dictionary=data.duplicate(true);old.schema_version=3;old.game_version="0.3.0"
	ShopTestFixtures.strip_demand_fields(old.run)
	old.run.day_summary.erase("build_snapshot");old.run.day_summary.erase("build_inventory")
	old.run.erase("item_rules_version");old.run.erase("goal_item");old.run.erase("support_rules_version");old.run.erase("support_runtime");old.run.result.erase("support_snapshot");old.run.result.erase("build_snapshot")
	for record in old.profile.records: record.erase("support_snapshot");record.erase("build_snapshot")
	return old
func write_fixture(path: String, value: Variant) -> void:
	var f=FileAccess.open(path,FileAccess.WRITE);f.store_string(JSON.stringify(value));f.close()
func has_change(rows: Array, kind: String, delta: int) -> bool:
	return rows.any(func(e: Dictionary): return e.kind==kind and e.delta==delta)
func _initialize() -> void:
	ShopCatalog.initialize()
	expect(ShopCatalog.supports.daily.size()==14 and ShopCatalog.supports.initial.size()==9,"14 daily and nine initial; v1 pool remains six")
	var game=fixture();var run: Dictionary=game.run()
	expect(ShopSaveService.validate(game.data).is_empty(),"new fixture valid")
	run.supports=["stock_bundle"]
	for pair in [[1,0],[2,160],[3,240]]:
		run.inventory={"apprentice_sword":pair[0],"wood_shield":1}
		var q: Dictionary=ShopPrices.sale(run,"apprentice_sword",ShopCatalog.customers.swordswoman)
		expect(q.support_cash==pair[1],"bundle same ID count "+str(pair[0]))
		expect(ShopPrices.sale(run,"wood_shield",NEUTRAL).support_cash==0,"other melee copies do not qualify")
	expect(ShopPrices.sale(run,"apprentice_sword",ShopCatalog.customers.swordswoman).total==674,"434 market + 240 flat")
	run.inventory={"ember_wand":3};expect(ShopPrices.sale(run,"ember_wand",NEUTRAL).support_cash==0,"non melee excluded")
	game=fixture();run=game.run();run.supports=["consumable_wrap"];run.inventory={"training_bow":1,"fire_arrow":1}
	expect(ShopPrices.sale(run,"fire_arrow",NEUTRAL).total==1050,"consumable flat after multiplier")
	for id in ["fire_arrow","iron_bolt","violet_elixir","health_potion","gold_potion"]:
		expect(ShopPrices.sale(run,id,NEUTRAL).support_cash==(250 if id in ["fire_arrow","iron_bolt","violet_elixir"] else 0),"explicit consumable flag "+id)
	game=fixture();run=game.run();run.supports=["gem_display"]
	var gems: Array=["pebble_charm","tri_crystal","ledger_stone","amber","moon_crystal"]
	for count in [2,3,4,5]:
		run.inventory={"apprentice_sword":1}
		for id in gems.slice(0,count):run.inventory[id]=3 if id=="pebble_charm" else 1
		expect(ShopPrices.sale(run,"pebble_charm",NEUTRAL).support_cash==(0 if count==2 else 300 if count==5 else 180),"gem distinct threshold "+str(count))
		expect(ShopPrices.sale(run,"apprentice_sword",NEUTRAL).support_cash==0,"gem bonus only gem")
	game=fixture();run=game.run();run.supports=["variety_sign"]
	run.inventory={"apprentice_sword":1,"wood_shield":1,"iron_axe":1,"ember_wand":1,"branch_wand":1,"training_bow":1,"fire_arrow":1,"health_potion":1,"linen_bandage":1,"pebble_charm":1}
	expect(ShopPrices.sale(run,"fire_arrow",NEUTRAL).support_cash==120,"10 types and 5 families active before consumption")
	var rows: Array=ShopPreview.sale_risks(run,"fire_arrow",NEUTRAL)
	expect(has_change(rows,"support_condition",-120),"consumption shows sign condition loss")
	run.inventory.erase("pebble_charm");run.inventory.honey_bottle=1
	expect(ShopPrices.sale(run,"apprentice_sword",NEUTRAL).support_cash==0,"10 types but 4 families inactive")
	run.inventory.pebble_charm=1;run.inventory.erase("honey_bottle");run.inventory.erase("wood_shield");run.inventory.apprentice_sword=3
	expect(ShopPrices.sale(run,"apprentice_sword",NEUTRAL).support_cash==0,"9 types with duplicate copies inactive")
	game=fixture();run=game.run();run.supports=["family_relay"]
	expect(ShopPrices.sale(run,"apprentice_sword",NEUTRAL).support_cash==0,"first sale no relay")
	run.support_runtime.previous_family="melee"
	expect(ShopPrices.sale(run,"wood_shield",NEUTRAL).support_cash==0,"different item same family no relay")
	run.support_runtime.previous_family="life"
	expect(ShopPrices.sale(run,"apprentice_sword",NEUTRAL).support_cash==120,"different family relay")
	# Fixed life-chain sale, preserving independent base and flat reservations.
	game=fixture();run=game.run();run.supports=["life_chain","family_relay"];run.inventory={"honey_bottle":1,"training_bow":1};run.sale_offers=["honey_bottle"]
	var cash: int=run.cash;var q: Dictionary=ShopPrices.sale(run,"honey_bottle",game.customer());var seq: int=run.action_seq
	expect(game.sell("honey_bottle",seq) and run.cash-cash==q.total,"honey current receipt has no retroactive reservation")
	expect(run.next_bonus==35 and run.support_runtime.reserved_cash==120 and run.support_runtime.previous_family=="life","two reservations and previous family saved")
	expect(ShopPrices.sale(run,"training_bow",NEUTRAL).total==455,"separate base 35, flat 120, relay 120")
	var frozen: String=JSON.stringify(game.data)
	expect(not game.sell("honey_bottle",seq) and JSON.stringify(game.data)==frozen,"duplicate sale cannot reserve or pay again")
	ShopManagement.preview(run,game.customer(),"honey_bottle");ShopPreview.buy(run,"wood_shield",game.customer())
	expect(JSON.stringify(game.data)==frozen,"previews never consume reservations or RNG")
	var rng_state: String=run.rng_state
	expect(game.clear_stock("honey_bottle",run.action_seq) and run.next_bonus==35 and run.support_runtime.reserved_cash==120,"removing reservation source preserves earned reservation")
	expect(run.rng_state==rng_state and run.support_runtime.previous_family=="life","clear changes neither RNG nor previous family")
	expect(game.place_order("melee",run.action_seq) and run.support_runtime.reserved_cash==120,"order retains reservation")
	expect(game.skip_buy(run.action_seq) and run.support_runtime.reserved_cash==120,"skip buy retains reservation")
	# Consuming an existing reservation, then re-reserving once on another life sale.
	game=fixture();run=game.run();run.supports=["life_chain"];run.inventory={"health_potion":1};run.sale_offers=["health_potion"];run.support_runtime.reserved_cash=120
	q=ShopPrices.sale(run,"health_potion",game.customer());cash=run.cash;game.sell("health_potion",run.action_seq)
	expect(run.cash-cash==q.total and q.reserved_cash==120 and run.support_runtime.reserved_cash==120,"life repeat pays 120 and reserves 120 not 240")
	expect(ShopSupportRules.future_reservation(run,"violet_elixir")==0,"consumable life cannot reserve")
	# Fixed neutral arrow sale: hand-calculated 888 + 250 + 120 + 120 = 1378.
	game=fixture();run=game.run();run.supports=["life_chain","family_relay","consumable_wrap"];run.inventory={"training_bow":1,"fire_arrow":1,"health_potion":1};run.sale_offers=["fire_arrow","training_bow","health_potion"];run.next_bonus=35;run.support_runtime={"previous_family":"life","reserved_cash":120}
	write_fixture("res://build/support-chain-save.json",game.data)
	q=ShopPrices.sale(run,"fire_arrow",game.customer());cash=run.cash
	expect(q.total==1378 and q.market_price==888 and q.support_cash==370,"flat additions not multiplied")
	var restored=ShopRunController.new(false);restored.data=ShopSaveService.decode(JSON.stringify(game.data))
	game.sell("fire_arrow",run.action_seq);restored.sell("fire_arrow",restored.run().action_seq)
	expect(JSON.stringify(game.data)==JSON.stringify(restored.data),"chain restored sale deterministic")
	expect(run.cash-cash==1378 and run.ledger.receipts.fire_arrow==1378 and run.stats.sales==1378 and run.stats.bonuses==0,"receipt cash ledger and stats agree")
	expect(not run.inventory.has("fire_arrow") and run.support_runtime.reserved_cash==0 and run.next_bonus==0 and run.support_runtime.previous_family=="ranged","consume last arrow and reservations then remember family")
	# Perfect copy applies after the sale and exactly once per owned type.
	game=fixture();run=game.run();run.supports=["perfect_copy","growth","perfect_bonus"];run.inventory={"apprentice_sword":1,"growth_staff":3,"cosmic_staff":1,"oracle_tome":1,"ledger_stone":2};run.stacks={"growth_staff":7,"cosmic_staff":5,"oracle_tome":0,"ledger_stone":0}
	q=ShopPrices.sale(run,"apprentice_sword",game.customer());cash=run.cash;game.sell("apprentice_sword",run.action_seq)
	expect(run.cash-cash==q.total and q.bonus==100,"perfect support bonus counted once")
	expect(run.stacks.growth_staff==9 and run.stacks.cosmic_staff==7,"copy +2 per type independent of quantity")
	expect(run.stacks.oracle_tome==1 and run.stacks.ledger_stone==2,"existing perfect growth unchanged")
	ShopEffects.trigger(run,"customer_start")
	expect(run.stacks.growth_staff==13 and run.stacks.cosmic_staff==11,"visit growth still original metric plus note, no perfect retrigger")
	var before: Dictionary=run.duplicate(true);ShopRunState.remove_copy(run,"cosmic_staff")
	expect(has_change(ShopPreview.compare(before,run,NEUTRAL),"support_condition",-2),"last target loss visible")
	game=fixture();run=game.run();run.supports=["perfect_copy"];run.inventory={"wood_shield":1,"growth_staff":1};run.sale_offers=["wood_shield"];run.stacks={"growth_staff":7};game.sell("wood_shield",run.action_seq)
	expect(run.stacks.growth_staff==7,"liked family without exact subtype does not copy")
	game=fixture();run=game.run();run.supports=["perfect_copy"];game.sell("apprentice_sword",run.action_seq);ShopRunState.add_copy(run,"growth_staff")
	expect(int(run.stacks.get("growth_staff",0))==0,"later purchase cannot receive past perfect events")
	# Cash safe: frozen pre-payout money, boundaries and direct closing.
	game=fixture();run=game.run();run.supports=["cash_safe","day_bonus"]
	for pair in [[999,0],[1000,60],[9999,540],[10000,600],[20000,600]]:
		run.cash=pair[0];expect(ShopSupportRules.safe_cash(run)==pair[1],"safe boundary "+str(pair[0]))
	run.cash=3900;run.phase="BUY";run.customer_index=9
	game.skip_buy(run.action_seq)
	expect(run.cash==4430 and run.day_summary.day_bonus==530,"other 350 closing cash excluded from safe basis")
	frozen=JSON.stringify(game.data);expect(not game.skip_buy(run.action_seq) and JSON.stringify(game.data)==frozen,"closing cannot replay")
	run.support_runtime.previous_family="life";game.next_day(run.action_seq)
	expect(run.support_runtime.previous_family=="life","day change retains previous family")
	game=fixture();run=game.run();run.supports=["cash_safe"];run.cash=1050;run.phase="BUY";run.buy_offers=["linen_bandage"]
	expect(has_change(ShopPreview.buy(run,"linen_bandage",NEUTRAL).entries,"safe_cash",-60),"purchase cash threshold shown")
	expect(has_change(ShopManagement.preview(run,NEUTRAL).entries,"safe_cash",-60),"order cash threshold shown")
	expect(has_change(ShopManagement.preview(run,NEUTRAL,"apprentice_sword").entries,"safe_cash",-60),"clear cash threshold shown")
	game=fixture();run=game.run();run.day=5;run.customer_index=9;run.management=ShopManagement.state(5);run.phase="BUY";run.supports=["cash_safe","life_chain"];run.support_runtime.reserved_cash=120
	game.skip_buy(run.action_seq)
	expect(run.result.cash==4080 and run.result.stats.bonuses==180,"fifth day safe paid but leftover reservation not liquidated")
	expect(run.result.support_snapshot.supports==["cash_safe","life_chain"] and ShopSaveService.validate(game.data).is_empty(),"result support snapshot valid")
	game=fixture();run=game.run();run.supports=["cash_safe"];game.abandon(run.action_seq);expect(run.cash==3900,"abandon never pays safe")
	# Purchase and clear previews reflect dynamic support conditions, not cached flags.
	game=fixture();run=game.run();run.phase="BUY";run.supports=["stock_bundle"];run.inventory={"apprentice_sword":2,"wood_shield":1}
	expect(has_change(ShopPreview.buy(run,"apprentice_sword",NEUTRAL).entries,"support_condition",80),"bundle purchase 2 to 3 adds only 80")
	expect(has_change(ShopManagement.preview(run,NEUTRAL,"apprentice_sword").entries,"support_condition",-160),"bundle clear 2 to 1 loses 160")
	run.supports=["gem_display"];run.inventory={"apprentice_sword":1,"pebble_charm":1,"tri_crystal":1,"ledger_stone":1,"amber":1}
	expect(has_change(ShopPreview.buy(run,"moon_crystal",NEUTRAL).entries,"support_condition",120),"gem purchase 4 to 5 adds 120")
	expect(not ShopSaveService.valid_support_snapshot({"initial_support":"start_magic","supports":["life_chain","life_chain"]}),"duplicate support record invalid")
	expect(not ShopSaveService.valid_support_snapshot({"initial_support":"discount","supports":[]}),"daily support cannot be initial record")
	expect(ShopSaveService.valid_support_snapshot(null),"unknown historic record retained")
	# Contextual draft and exact legacy pool sequence, all fixed RNG states.
	game=fixture();run=game.run();run.inventory={"apprentice_sword":2};run.cash=1000
	var a=RandomNumberGenerator.new();a.seed=77
	var offers: Array=ShopSupportOffers.daily(run,a)
	expect(offers[0]=="stock_bundle" and offers[1] in ShopSupportRules.LEGACY and offers.size()==3,"only connected new support plus legacy slot")
	expect(offers[0]!=offers[1] and offers[0]!=offers[2] and offers[1]!=offers[2],"distinct draft")
	run.supports=["stock_bundle"];a.seed=77;offers=ShopSupportOffers.daily(run,a)
	expect(offers[0] in ShopSupportRules.NEW and not "stock_bundle" in offers,"empty connected pool falls back to unowned new")
	run.supports=["discount","growth"];run.support_rules_version=1
	a.seed=77;var b=RandomNumberGenerator.new();b.seed=77
	expect(ShopSupportOffers.daily(run,a)==ShopOffers.sample_unique(["perfect_bonus","reroll","capacity","day_bonus"],3,b) and a.state==b.state,"legacy original order and exact RNG consumption")
	# Save migration: preserve all pre-existing run fields in every persisted phase.
	for phase in ["INITIAL_SUPPORT","DAY_START","SELL","BUY","DAY_END","RESULT"]:
		game=fixture();run=game.run()
		if phase=="INITIAL_SUPPORT":ShopTestFixtures.start_legacy(game,42);run=game.run()
		elif phase=="DAY_START":run.phase=phase;run.support_offers=["discount","growth","capacity"]
		elif phase=="BUY":run.phase=phase;run.buy_offers=["wood_shield"]
		elif phase=="DAY_END":run.phase="BUY";run.customer_index=9;game.skip_buy(run.action_seq)
		elif phase=="RESULT":game.abandon(run.action_seq)
		var old: Dictionary=legacy_v3(game.data)
		var migrated: Dictionary=ShopSaveService.decode(JSON.stringify(old))
		expect(ShopSaveService.validate(migrated).is_empty() and migrated.schema_version==9 and migrated.run.support_rules_version==1,"v3 migration "+phase)
		for key in old.run:
			if key=="result":continue
			expect(migrated.run[key]==old.run[key],"v3 preserved "+phase+" "+key)
		expect(migrated.run.support_runtime=={"previous_family":"","reserved_cash":0},"v3 new effects neutral "+phase)
		if phase=="SELL":write_fixture("res://build/legacy-v3-save.json",old)
		if phase=="RESULT":expect(migrated.profile.records[0].support_snapshot==null,"past support records unknown")
		if phase=="DAY_END":
			var original_rng=RandomNumberGenerator.new();original_rng.state=int(old.run.rng_state)
			var condition: Dictionary=ShopCatalog.conditions[original_rng.randi_range(0,ShopCatalog.conditions.size()-1)]
			if condition.id in ["hype","shortage"]:original_rng.randi_range(0,4)
			var expected: Array=ShopOffers.sample_unique(ShopSupportRules.LEGACY.duplicate(),3,original_rng)
			restored=ShopRunController.new(false);restored.data=migrated;restored.next_day(restored.run().action_seq)
			expect(restored.run().support_offers==expected and restored.run().rng_state==str(original_rng.state),"migrated next day preserves full old draw")
	game=fixture();run=game.run();run.phase="DAY_START";run.support_offers=["life_chain","discount","stock_bundle"]
	write_fixture("res://build/support-save.json",game.data)
	expect(ShopSaveService.decode(JSON.stringify(game.data))==game.data,"unselected daily candidates restore without redraw")
	frozen=JSON.stringify(game.data);seq=run.action_seq
	expect(not game.choose_support("cash_safe",seq) and JSON.stringify(game.data)==frozen,"noncandidate cannot be selected")
	expect(game.choose_support("life_chain",seq) and run.supports==["life_chain"],"daily selection commit")
	frozen=JSON.stringify(game.data);expect(not game.choose_support("discount",seq) and JSON.stringify(game.data)==frozen,"double selection rejected")
	for values in [["reserved_cash",119],["reserved_cash",120.5],["previous_family","bad"]]:
		var bad: Dictionary=game.data.duplicate(true);bad.run.support_runtime[values[0]]=values[1]
		expect(not game.import_backup(JSON.stringify(bad)).is_empty() and JSON.stringify(game.data)==frozen,"invalid runtime rejected "+str(values))
	var bad: Dictionary=game.data.duplicate(true);bad.run.supports=[];bad.run.support_runtime.reserved_cash=120
	expect(not ShopSaveService.validate(bad).is_empty(),"reservation needs support")
	bad=game.data.duplicate(true);bad.run.support_rules_version=1
	expect(not ShopSaveService.validate(bad).is_empty(),"legacy cannot contain new support")
	game=fixture();game.start(12);game.abandon(game.run().action_seq)
	expect(ShopSaveService.validate(game.data).is_empty() and game.run().result.support_snapshot.initial_support=="","abandon before initial selection valid")
	if failures==0:print("PATCH04_CHECKS_PASS: %d fixed-state assertions; no automated full playthrough" % checks)
	quit(1 if failures else 0)
