extends SceneTree
var checks: int=0
var failures: int=0
const NEUTRAL={"subtype":"none","like":"none","dislike":"none"}
func expect(ok: bool, message: String) -> void:
	checks+=1
	if not ok: failures+=1;push_error("PATCH11: "+message)
func fixture(items: Dictionary, phase: String = "SELL") -> ShopRunController:
	var g=ShopRunController.new(false);g.start(117);g.choose_support(g.run().support_offers[0],g.run().action_seq)
	var r: Dictionary=g.run();ShopTestFixtures.legacy_customers(r)
	r.inventory={};r.stacks={};r.item_runtime={};r.phase=phase;r.cash=5000;r.supports=[];r.condition={"id":"neutral"};r.next_bonus=0
	for id in items:
		for i in range(int(items[id])): ShopRunState.add_copy(r,id)
	r.sale_offers=r.inventory.keys().slice(0,3);r.buy_offers=[];r.schedule[0]="swordswoman"
	return g
func write_fixture(name: String, data: Dictionary) -> void:
	var f=FileAccess.open("res://build/"+name,FileAccess.WRITE);f.store_string(JSON.stringify(data));f.close()
func _initialize() -> void:
	ShopCatalog.initialize()
	var legacy: Dictionary=ShopSaveService.normalize(JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/patch11_legacy_offers.json")))
	for version in [1,2]:
		for day in [2,5]:
			var r: Dictionary=ShopRunState.new_run(117);r.item_rules_version=version;r.day=day
			var rng=RandomNumberGenerator.new();rng.seed=110117
			var rows: Array=[]
			for ordered in [false,false,true,true]: rows.append({"offers":ShopOffers.ordered(r,"magic",rng) if ordered else ShopOffers.buy(r,rng),"rng":str(rng.state)})
			expect(rows==legacy[str(version)+"-"+str(day)],"pre-patch offers and RNG: normal/reroll/order/ordered reroll v%d day%d" % [version,day])
			expect(ShopItemRules.pool(r).size()==36,"old exact 36 pool")
	var g=ShopRunController.new(false);g.start(117)
	var r: Dictionary=g.run();var frozen: Dictionary=g.data.duplicate(true)
	expect(r.item_rules_version==3 and g.data.schema_version==9 and r.support_rules_version==2 and r.demand_rules_version==2,"independent new rule versions")
	expect(r.support_offers[0] not in ShopItemRules.NEW_INITIAL and r.support_offers[1] in ShopItemRules.NEW_INITIAL and r.support_offers.size()==3 and r.support_offers[0]!=r.support_offers[2] and r.support_offers[1]!=r.support_offers[2],"one legacy one new one remaining initial draft")
	var a=RandomNumberGenerator.new();a.seed=117
	var old_ids: Array=[]
	for s in ShopCatalog.supports.initial:
		if s.id not in ShopItemRules.NEW_INITIAL: old_ids.append(s.id)
	var expected: Array=[old_ids[a.randi_range(0,5)],ShopItemRules.NEW_INITIAL[a.randi_range(0,2)]]
	var rest: Array=old_ids+ShopItemRules.NEW_INITIAL
	for id in expected: rest.erase(id)
	expected.append(rest[a.randi_range(0,6)])
	expect(expected==r.support_offers and str(a.state)==r.rng_state,"uniform slot sampler has exact bounded draws")
	expect(ShopSaveService.decode(JSON.stringify(g.data))==frozen,"initial draft persists without redraw")
	write_fixture("patch11-initial-save.json",g.data)
	for support in ShopItemRules.NEW_INITIAL:
		g=ShopRunController.new(false);g.start(117);g.run().support_offers=[support,"start_cash","start_magic"]
		expect(g.choose_support(support,g.run().action_seq),"grant "+support)
		expect(g.run().cash==400 and ShopRunState.total(g.run())==8,"baseline six plus two goods, same 400G")
		for id in ShopCatalog.support(support).items: expect(g.run().inventory.has(id),"support paired item "+id)
		expect(g.run().stacks.is_empty() and ShopItemGrowth.remainder(g.run())==0,"free grant neither spending nor growth")
		expect(ShopSaveService.validate(g.data).is_empty(),"support runtime valid "+support)
	# Independent sale snapshots, including nonmatching and matching requests.
	for copies in [1,2,3]:
		for perfect in [false,true]:
			g=fixture({"regulars_sword":copies,"apprentice_sword":1});r=g.run();r.sale_offers=["regulars_sword"]
			r.schedule[0]="swordswoman" if perfect else "witch"
			r.stacks.regulars_sword=4
			var q: Dictionary=ShopPrices.sale(r,"regulars_sword",g.customer());var before: Dictionary=r.duplicate(true)
			expect(q.perfect==perfect,"test request classification")
			var preview: Array=ShopPreview.sale_growth(r,"regulars_sword",g.customer())
			expect(r==before and preview[0].after==5,"sword clone preview")
			var seq: int=r.action_seq
			expect(g.sell("regulars_sword",seq),"sword sale")
			expect(r.cash==before.cash+q.total and r.stacks.regulars_sword==5 and r.inventory.regulars_sword==copies,"quote before one shared sword growth")
			expect(r.action_seq==seq+1,"one action only")
			frozen=g.data.duplicate(true);expect(not g.sell("regulars_sword",seq) and g.data==frozen,"duplicate sword rejected")
			expect(ShopSaveService.decode(JSON.stringify(frozen))==frozen,"sword reload no growth")
	g=fixture({"regulars_sword":1,"apprentice_sword":1});r=g.run();r.stacks.regulars_sword=12;r.sale_offers=["regulars_sword"]
	g.sell("regulars_sword",r.action_seq);expect(r.stacks.regulars_sword==12,"sword cap")
	g=fixture({"regulars_sword":1,"apprentice_sword":1});r=g.run();r.stacks.regulars_sword=4;r.sale_offers=["apprentice_sword"]
	g.sell("apprentice_sword",r.action_seq);expect(r.stacks.regulars_sword==4,"unrelated sale neither resets nor grows sword")
	for consumable in ["fire_arrow","iron_bolt","violet_elixir"]:
		for copies in [1,3]:
			g=fixture({"salvage_crossbow":copies,"training_bow":1,consumable:1});r=g.run();r.sale_offers=[consumable];r.stacks.salvage_crossbow=3
			var q: Dictionary=ShopPrices.sale(r,consumable,g.customer());var before: Dictionary=r.duplicate(true)
			var preview: Array=ShopPreview.sale_growth(r,consumable,g.customer())
			expect(preview.any(func(row: Dictionary): return row.id=="salvage_crossbow" and row.after==4) and r==before,"any consumable preview "+consumable)
			expect(g.sell(consumable,r.action_seq),"consumable sale")
			expect(r.stacks.salvage_crossbow==4 and not r.inventory.has(consumable) and r.cash==before.cash+q.total,"one growth and one consumption "+consumable)
			if consumable=="fire_arrow":
				var evidence: Array=r.last_sale.effect_trace.rows
				expect(evidence.any(func(row: Dictionary): return row.target=="training_bow" and row.kind=="addend" and row.amount==-160),"bow loss separate")
				expect(evidence.any(func(row: Dictionary): return row.target=="salvage_crossbow" and row.kind=="growth" and row.amount==1),"crossbow growth separate")
	g=fixture({"salvage_crossbow":1,"fire_arrow":1});r=g.run();r.stacks.salvage_crossbow=10;r.sale_offers=["fire_arrow"]
	g.sell("fire_arrow",r.action_seq);expect(r.stacks.salvage_crossbow==10,"crossbow cap")
	# Ledger arithmetic and continuous ownership. These are fixed transactions.
	for pair in [[220,180,1,100],[250,700,3,50],[0,299,0,299],[299,1,1,0],[0,300,1,0]]:
		g=fixture({"merchant_ledger":1,"apprentice_sword":1},"BUY");r=g.run();r.item_runtime.merchant_ledger.remainder=pair[0]
		var after: Dictionary=r.duplicate(true);ShopItemGrowth.purchase(r,after,pair[1])
		expect(int(after.stacks.get("merchant_ledger",0))==pair[2] and ShopItemGrowth.remainder(after)==pair[3],"ledger division/remainder "+str(pair))
	g=fixture({"merchant_ledger":3,"apprentice_sword":1},"BUY");r=g.run();r.stacks.merchant_ledger=11;r.item_runtime.merchant_ledger.remainder=250
	var after: Dictionary=r.duplicate(true);ShopItemGrowth.purchase(r,after,700)
	expect(after.stacks.merchant_ledger==12 and ShopItemGrowth.remainder(after)==0,"cap clamps multiple thresholds and clears remainder")
	ShopItemGrowth.purchase(after,after,299);expect(ShopItemGrowth.remainder(after)==0,"cap stops accumulation")
	g=fixture({"apprentice_sword":1},"BUY");r=g.run();r.buy_offers=["merchant_ledger"]
	g.buy("merchant_ledger",r.action_seq);expect(int(r.stacks.get("merchant_ledger",0))==0 and ShopItemGrowth.remainder(r)==0,"first purchase excluded")
	g=fixture({"merchant_ledger":1,"apprentice_sword":1},"BUY");r=g.run();r.buy_offers=["merchant_ledger"]
	g.buy("merchant_ledger",r.action_seq);expect(r.stacks.merchant_ledger==1 and ShopItemGrowth.remainder(r)==180,"duplicate purchase once")
	g=fixture({"merchant_ledger":1,"linen_bandage":3,"growth_staff":1},"BUY");r=g.run();r.buy_offers=["training_bow"];r.supports=["discount"];r.condition={"id":"inflation"};r.item_runtime.merchant_ledger.remainder=250;r.stacks.growth_staff=7
	var cost: int=ShopPrices.buy(r,"training_bow");var before: Dictionary=r.duplicate(true)
	var impact: Dictionary=ShopBuildImpact.buy(r,"training_bow");var clone: Dictionary=r.duplicate(true);ShopRunState.add_copy(clone,"training_bow");clone.cash-=cost;ShopItemGrowth.purchase(r,clone,cost)
	expect(r==before and impact.entries==ShopBuildImpact.compare(r,clone)+[ShopPreview.entry("new","training_bow","새 판매품 · 훈련활",0,55)],"preview same growth rules no RNG mutation")
	g.buy("training_bow",r.action_seq)
	expect(r.cash==before.cash-cost and ShopItemGrowth.remainder(r)==(250+cost)%300 and r.stacks.merchant_ledger==(250+cost)/300,"discount/inflation actual cost counts")
	expect(g.last_presentation.transaction.stacks.growth_staff==7 and r.stacks.growth_staff==8,"trade snapshot before next visit growth")
	expect(g.last_presentation.transaction.item_runtime==r.item_runtime,"ledger recorded in transaction snapshot")
	var event=ShopActionPresentation.new(g.last_presentation)
	expect(event.value.trade_growth.any(func(row: Dictionary): return row.id=="merchant_ledger") and event.value.visit_growth.any(func(row: Dictionary): return row.id=="growth_staff"),"trade and visit evidence distinct")
	expect(event.duration({})==0.95 and event.duration({"fast":true})==0.45 and event.duration({"reduce_motion":true})==0.20,"existing buy pace unchanged")
	# Last-copy same-type replacement resets both counters and excludes its cost.
	g=fixture({"merchant_ledger":1,"apprentice_sword":3,"wood_shield":3,"ember_wand":3,"training_bow":3,"health_potion":3,"pebble_charm":2},"BUY");r=g.run();r.stacks.merchant_ledger=5;r.item_runtime.merchant_ledger.remainder=250;r.buy_offers=["merchant_ledger"]
	impact=ShopBuildImpact.buy(r,"merchant_ledger","merchant_ledger")
	expect(impact.entries.any(func(row: Dictionary): return row.kind=="trade_growth" and row.delta==-5),"same-type replacement loss visible")
	expect(g.buy("merchant_ledger",r.action_seq,"merchant_ledger") and int(r.stacks.get("merchant_ledger",0))==0 and ShopItemGrowth.remainder(r)==0,"last replacement new ownership")
	g=fixture({"merchant_ledger":2,"apprentice_sword":3,"wood_shield":3,"ember_wand":3,"training_bow":3,"health_potion":3,"pebble_charm":1},"BUY");r=g.run();r.stacks.merchant_ledger=5;r.item_runtime.merchant_ledger.remainder=250;r.buy_offers=["merchant_ledger"]
	cost=ShopPrices.buy(r,"merchant_ledger");g.buy("merchant_ledger",r.action_seq,"merchant_ledger")
	expect(r.stacks.merchant_ledger==5+(250+cost)/300 and ShopItemGrowth.remainder(r)==(250+cost)%300,"surviving duplicate preserves and counts cost")
	for action in ["reroll","order","clear","skip"]:
		g=fixture({"merchant_ledger":1,"salvage_crossbow":1,"fire_arrow":1},"BUY");r=g.run();r.day=2;r.management=ShopManagement.state(2);r.item_runtime.merchant_ledger.remainder=250;r.stacks.salvage_crossbow=3
		match action:
			"reroll":g.reroll(r.action_seq)
			"order":g.place_order("magic",r.action_seq)
			"clear":g.clear_stock("fire_arrow",r.action_seq)
			"skip":g.skip_buy(r.action_seq)
		expect(ShopItemGrowth.remainder(r)==250 and int(r.stacks.get("merchant_ledger",0))==0 and r.stacks.salvage_crossbow==3,"no false growth from "+action)
	g=fixture({"merchant_ledger":1,"apprentice_sword":1},"BUY");r=g.run();r.day=5;r.customer_index=9;r.management=ShopManagement.state(5);r.buy_offers=["iron_axe"];r.item_runtime.merchant_ledger.remainder=250
	impact=ShopBuildImpact.buy(r,"iron_axe");cost=impact.cost;var cash: int=r.cash
	expect(impact.final and impact.entries.any(func(row: Dictionary): return "이후 판매 없음" in row.text),"final growth warning")
	g.buy("iron_axe",r.action_seq)
	expect(r.phase=="RESULT" and r.cash==cash-cost and r.result.build_snapshot.stacks.merchant_ledger==1,"final snapshot grows without liquidation")
	expect(ShopSaveService.validate(g.data).is_empty(),"new result and archive valid")
	# Pure relations never recommend every purchase simply for ledger spend.
	g=fixture({"merchant_ledger":1,"salvage_crossbow":1,"apprentice_sword":1},"BUY");r=g.run();r.goal_item="merchant_ledger"
	for id in ["wood_shield","fire_arrow","iron_axe"]:expect(not ShopSynergies.helps_goal(r,id),"ledger not universal recommendation "+id)
	r.goal_item="salvage_crossbow";expect("판매하면" in ShopBuildGoals.candidate(r,"violet_elixir"),"prospective consumable relation")
	expect(ShopSynergies.influences(r,"violet_elixir","salvage_crossbow") and ShopSynergies.BUILDS.size()==6,"cross-family consumable relation, six builds")
	# v7 -> v8 is additive, exact saved candidates and old rule versions survive.
	for v in [1,2]:
		g=ShopRunController.new(false);ShopTestFixtures.start_legacy(g,117,v)
		var old: Dictionary=g.data.duplicate(true);old.schema_version=7;old.game_version="0.10.0";old.run.erase("item_runtime")
		var migrated: Dictionary=ShopSaveService.decode(JSON.stringify(old));var stripped: Dictionary=migrated.run.duplicate(true);stripped.erase("item_runtime")
		expect(stripped==old.run and migrated.run.item_runtime=={} and ShopSaveService.validate(migrated).is_empty(),"v7 exact run migration "+str(v))
		migrated.profile.discovered.append("merchant_ledger");expect(ShopSaveService.validate(migrated).is_empty(),"global discovery independent of legacy run")
		for kind in ["inventory","buy_offers","initial","candidate"]:
			var bad: Dictionary=migrated.duplicate(true)
			match kind:
				"inventory":bad.run.inventory.regulars_sword=1
				"buy_offers":bad.run.buy_offers=["regulars_sword"]
				"initial":bad.run.initial_support="start_regulars"
				"candidate":bad.run.support_offers[0]="start_regulars"
			expect(not ShopSaveService.validate(bad).is_empty(),"legacy rejects new "+kind)
	var blank: Dictionary=ShopSaveService.blank();blank.schema_version=7;blank.game_version="0.10.0"
	expect(ShopSaveService.decode(JSON.stringify(blank)).run=={},"blank migration remains blank")
	g=fixture({"merchant_ledger":1,"regulars_sword":1});r=g.run()
	for kind in ["negative","fraction","overflow","unknown","unowned","missing","cap_remainder","stack_cap"]:
		var bad: Dictionary=g.data.duplicate(true)
		match kind:
			"negative":bad.run.item_runtime.merchant_ledger.remainder=-1
			"fraction":bad.run.item_runtime.merchant_ledger.remainder=1.5
			"overflow":bad.run.item_runtime.merchant_ledger.remainder=300
			"unknown":bad.run.item_runtime.unknown={"remainder":0}
			"unowned":bad.run.inventory.erase("merchant_ledger")
			"missing":bad.run.item_runtime={}
			"cap_remainder":bad.run.stacks.merchant_ledger=12;bad.run.item_runtime.merchant_ledger.remainder=1
			"stack_cap":bad.run.stacks.regulars_sword=13
		expect(not ShopSaveService.validate(bad).is_empty(),"reject malformed runtime "+kind)
	ShopRunState.remove_copy(r,"merchant_ledger");expect(r.item_runtime=={} and not r.stacks.has("merchant_ledger"),"last ledger clears runtime")
	for id in ShopItemRules.NEW_ITEMS:
		g=fixture({id:1});r=g.run();r.stacks[id]=ShopItemGrowth.cap(id)
		expect("최대 성장" in ShopInsights.short_effect(r,id) and ShopBuildGoals.inspect(r,id).state=="최대 성장", "capped growth is not advertised as increasing "+id)
	# Remaining approved boundaries, independently constructed rather than replayed.
	for pair in [[0,1],[11,12],[12,12]]:
		g=fixture({"regulars_sword":2,"apprentice_sword":1});r=g.run();r.stacks.regulars_sword=pair[0];r.sale_offers=["regulars_sword"];r.supports=["stock_bundle"]
		var quote: Dictionary=ShopPrices.sale(r,"regulars_sword",g.customer());var before_cash: int=r.cash
		g.sell("regulars_sword",r.action_seq)
		expect(r.stacks.regulars_sword==pair[1] and r.cash==before_cash+quote.total and quote.support_cash==160,"sword boundaries plus one bundle award "+str(pair))
	g=fixture({"salvage_crossbow":3,"violet_elixir":1});r=g.run();r.schedule[0]="herbalist";r.sale_offers=["violet_elixir"]
	expect(ShopPrices.sale(r,"violet_elixir",g.customer()).perfect,"matching consumable case")
	g.sell("violet_elixir",r.action_seq);expect(r.stacks.salvage_crossbow==1,"matching consumable grows once")
	g=fixture({"salvage_crossbow":1,"health_potion":1});r=g.run();r.stacks.salvage_crossbow=3;r.sale_offers=["health_potion"]
	g.sell("health_potion",r.action_seq);expect(r.stacks.salvage_crossbow==3,"permanent potion not consumable growth")
	g=fixture({"merchant_ledger":1,"apprentice_sword":1},"BUY");r=g.run();r.item_runtime.merchant_ledger.remainder=290
	after=r.duplicate(true);ShopItemGrowth.purchase(r,after,20)
	expect(ShopCatalog.balance.buy_floor==20 and after.stacks.merchant_ledger==1 and ShopItemGrowth.remainder(after)==10,"20G floor spend boundary")
	# The price floor itself is defensive: legal 3-copy discounts do not currently
	# reach it. Excess-discount raw input tests only the calculator, never a save.
	var price_input: Dictionary=r.duplicate(true);price_input.inventory.linen_bandage=30
	expect(ShopPrices.buy(price_input,"health_potion")==20,"price floor remains 20 under excess discount")
	g=fixture({"merchant_ledger":1,"apprentice_sword":1},"BUY");r=g.run();r.day=2;r.management=ShopManagement.state(2);r.item_runtime.merchant_ledger.remainder=250
	g.place_order("magic",r.action_seq);var ordered_id: String=r.buy_offers[0];cost=ShopPrices.buy(r,ordered_id)
	g.buy(ordered_id,r.action_seq);expect(int(r.stacks.get("merchant_ledger",0))==(250+cost)/300 and ShopItemGrowth.remainder(r)==(250+cost)%300,"ordered goods count, order fee excluded")
	g=fixture({"merchant_ledger":1,"apprentice_sword":1},"BUY");r=g.run();r.day=2;r.management=ShopManagement.state(2);r.stacks.merchant_ledger=5;r.item_runtime.merchant_ledger.remainder=250
	g.clear_stock("merchant_ledger",r.action_seq);r.buy_offers=["merchant_ledger"];g.buy("merchant_ledger",r.action_seq)
	expect(int(r.stacks.get("merchant_ledger",0))==0 and ShopItemGrowth.remainder(r)==0,"reacquisition starts from zero and excludes acquisition cost")
	# Browser/native UI fixtures are isolated cases, not successive play.
	g=fixture({"regulars_sword":1,"wood_shield":1,"apprentice_sword":1});g.run().stacks.regulars_sword=4;g.run().sale_offers=["regulars_sword","wood_shield","apprentice_sword"];g.run().goal_item="regulars_sword";write_fixture("patch11-sword-save.json",g.data)
	g=fixture({"salvage_crossbow":1,"fire_arrow":1,"training_bow":1});g.run().stacks.salvage_crossbow=3;g.run().sale_offers=["fire_arrow","salvage_crossbow","training_bow"];g.run().goal_item="salvage_crossbow";write_fixture("patch11-salvage-save.json",g.data)
	g=fixture({"merchant_ledger":1,"linen_bandage":1,"growth_staff":1},"BUY");g.run().stacks={"merchant_ledger":2,"growth_staff":7};g.run().item_runtime.merchant_ledger.remainder=250;g.run().buy_offers=["training_bow","merchant_ledger","iron_axe"];g.run().goal_item="merchant_ledger";write_fixture("patch11-ledger-save.json",g.data)
	for name in ["sword","salvage","ledger"]:
		var data: Dictionary=ShopSaveService.decode(FileAccess.get_file_as_string("res://build/patch11-"+name+"-save.json"));expect(ShopSaveService.validate(data).is_empty(),"web fixture "+name)
	if failures==0:print("PATCH11_CHECKS_PASS: %d fixed boundary, legacy RNG, preview and save assertions" % checks)
	quit(1 if failures else 0)
