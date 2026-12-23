extends SceneTree
var checks: int=0
var failures: int=0
func expect(ok: bool,message: String) -> void:
	checks+=1
	if not ok: failures+=1;push_error("PATCH09: "+message)
func fixture() -> ShopRunController:
	var game=ShopRunController.new(false)
	game.data=ShopSaveService.decode(FileAccess.get_file_as_string("res://build/visit-save.json"))
	game.run().goal_item="training_bow"
	return game
func save_fixture(path: String,data: Dictionary) -> void:
	expect(ShopSaveService.validate(data).is_empty(),"valid fixture "+path)
	var file=FileAccess.open("res://build/"+path,FileAccess.WRITE);file.store_string(JSON.stringify(data));file.close()
func _initialize() -> void:
	ShopCatalog.initialize();ShopNeeds.initialize()
	var game=fixture();var r: Dictionary=game.run()
	var frozen: String=JSON.stringify(game.data)
	expect(ShopSynergies.goal(r).text.contains("160G"),"owned bow remains a strengthening goal")
	expect(ShopBuildGoals.candidate(r,"fire_arrow").contains("160→320G"),"duplicate arrow strengthens bow")
	expect(ShopBuildGoals.candidate(r,"wood_shield").is_empty(),"unrelated purchase not a goal recommendation")
	expect(JSON.stringify(game.data)==frozen,"goal inspection preserves both RNGs and game")
	r.inventory={"tri_crystal":1,"pebble_charm":1};r.goal_item="tri_crystal"
	expect(ShopBuildGoals.inspect(r,"tri_crystal").state=="조건 모으기","two distinct gems incomplete")
	expect(ShopBuildGoals.candidate(r,"pebble_charm").is_empty(),"duplicate gem does not complete types")
	expect(ShopBuildGoals.candidate(r,"amber").contains("2→3/3"),"new gem completes three types")
	r.inventory={"apprentice_sword":1,"iron_axe":1};r.goal_item="iron_axe"
	expect(ShopBuildGoals.inspect(r,"iron_axe").text.contains("개수 2"),"group goal shows actual item count")
	expect(ShopBuildGoals.candidate(r,"wood_shield").contains("0→90G"),"third melee completes a group")
	r.inventory.wood_shield=1
	expect(ShopBuildGoals.candidate(r,"wood_shield")=="다음 묶음까지 2개","fourth melee records progress without inventing cash")
	r.inventory={"growth_staff":1};r.goal_item="growth_staff"
	expect(ShopBuildGoals.candidate(r,"growth_staff").contains("1→2"),"growth copy changes event rate")
	r.inventory={"training_bow":1,"fire_arrow":1,"twin_crossbow":1,"green_bow":1};r.goal_item="training_bow"
	var quote: Dictionary=ShopPrices.sale(r,"training_bow",game.customer())
	expect(quote.synergy==192 and quote.effect_rows.any(func(e: Dictionary):return e.kind=="amplifier" and e.amount==32),"amplifier attribution is only 32 base G")
	r.item_rules_version=1;quote=ShopPrices.sale(r,"training_bow",game.customer())
	expect(quote.synergy==160 and not quote.effect_rows.any(func(e: Dictionary):return e.kind=="amplifier"),"legacy rules never gain new amplifier")
	r.day=1
	expect(ShopBuildGoals.availability(r,"thunder_bow").contains("등급 제한"),"rare item unavailable in day-one pool")
	r.inventory.fire_arrow=3
	expect(ShopBuildGoals.availability(r,"fire_arrow").contains("상한"),"copy cap unavailable")
	game=fixture();r=game.run();r.supports=["variety_sign"];r.goal_item="rainbow_crystal"
	r.inventory={"rainbow_crystal":1,"pebble_charm":1,"amber":1,"ember_wand":1,"branch_wand":1,"health_potion":1,"linen_bandage":1,"apprentice_sword":1,"training_bow":1}
	expect(ShopBuildGoals.candidate(r,"fire_arrow").contains("0→120G"),"goal includes actual owned-support threshold")
	expect("\n".join(ShopBuildGoals.inspect(r,"rainbow_crystal").lines).contains("종류 9/10"),"support missing condition explained")
	game=fixture();r=game.run();r.phase="BUY"
	var management: Array=ShopManagement.preview(r,game.customer(),"fire_arrow").entries
	expect(management.any(func(e: Dictionary):return e.kind=="addend" and e.id=="training_bow" and e.delta==-160),"clear uses actual bow loss")
	expect(not management.any(func(e: Dictionary):return e.kind=="price"),"management has no obsolete customer quote")
	expect(ShopManagement.preview(r,ShopCatalog.customers.witch,"fire_arrow").entries==management,"management independent of customer")
	r.inventory={"training_bow":1,"fire_arrow":3,"wood_shield":3,"pebble_charm":3,"health_potion":3,"linen_bandage":3,"growth_staff":2};r.goal_item="training_bow"
	expect(ShopBuildGoals.candidate(r,"iron_bolt").contains("교체품"),"full capacity defers net recommendation")
	expect(ShopBuildGoals.candidate(r,"iron_bolt","fire_arrow").is_empty(),"arrow replacing arrow has no extra bow addend")
	r.day=5;r.customer_index=9
	expect(ShopBuildGoals.candidate(r,"iron_bolt","wood_shield").is_empty(),"last buy cannot promote future sale")
	game=fixture();r=game.run()
	save_fixture("evidence-sell-save.json",game.data)
	var before: Dictionary=r.duplicate(true);var seq: int=r.action_seq
	expect(game.sell("fire_arrow",seq),"fixed sale")
	var trace: Dictionary=r.last_sale.effect_trace
	expect(trace.total==1120 and r.cash-before.cash==1120,"same committed receipt")
	expect(trace.rows.any(func(e: Dictionary):return e.kind=="mult" and e.amount==250 and e.sources==["training_bow"]),"actual bow source of arrow multiplier")
	expect(trace.rows.any(func(e: Dictionary):return e.kind=="addend" and e.amount==-160 and e.target=="training_bow" and e.sources==["fire_arrow"]),"consumption weakens actual connected bow")
	expect(trace.rows.all(func(e: Dictionary):return not e.text.contains("좋아함") and not e.text.contains("취향 적중 ×")),"evidence does not restore verdict table")
	expect(ShopSaveService.validate(game.data).is_empty(),"schema 7 receipt validates")
	expect(ShopSaveService.decode(JSON.stringify(game.data))==game.data,"exact evidence round trip")
	var saved: String=JSON.stringify(game.data)
	expect(not game.sell("fire_arrow",seq) and JSON.stringify(game.data)==saved,"duplicate action does not change trace or economy")
	var event=ShopActionPresentation.new(game.last_presentation)
	expect(event.value.evidence==trace.rows and event.duration({})==1.05,"immutable evidence preserves original duration")
	expect(event.value.evidence.is_read_only(),"presentation freezes evidence")
	var old: Dictionary=game.data.duplicate(true);old.schema_version=6;old.game_version="0.8.0";old.run.last_sale.erase("effect_trace")
	var migrated: Dictionary=ShopSaveService.decode(JSON.stringify(old))
	expect(migrated.schema_version==7 and migrated.run.last_sale.effect_trace==null and ShopSaveService.validate(migrated).is_empty(),"schema6 BUY has honest null history")
	for key in ["inventory","stacks","cash","rng_state","demand_rng_state","visit_plan","buy_offers","supports","item_rules_version","support_rules_version","demand_rules_version"]:
		expect(old.run[key]==migrated.run[key],"migration preserves "+key)
	var file=FileAccess.open("res://build/legacy-v6-save.json",FileAccess.WRITE);file.store_string(JSON.stringify(old));file.close()
	for kind in ["total","item","seq","day","source","support","amount","rows"]:
		var bad: Dictionary=game.data.duplicate(true);var t: Dictionary=bad.run.last_sale.effect_trace
		match kind:
			"total":t.total+=1
			"item":t.item="wood_shield"
			"seq":t.seq=int(bad.run.action_seq)+1
			"day":t.day=1
			"source":t.rows[0].sources=["missing"]
			"support":t.rows[0].support="missing"
			"amount":t.rows[0].amount=-1
			"rows":t.rows.resize(65)
		expect(not ShopSaveService.validate(bad).is_empty(),"reject malformed evidence "+kind)
	r.buy_offers=["fire_arrow","linen_bandage","wood_shield"]
	save_fixture("evidence-buy-save.json",game.data)
	var frozen_trace: Dictionary=trace.duplicate(true)
	expect(game.reroll(r.action_seq) and r.last_sale.effect_trace==frozen_trace,"reroll preserves receipt")
	expect(game.place_order("ranged",r.action_seq) and r.last_sale.effect_trace==frozen_trace,"order preserves receipt")
	expect(game.clear_stock("pebble_charm",r.action_seq) and r.last_sale.effect_trace==frozen_trace,"clear preserves receipt")
	expect(ShopSaveService.validate(game.data).is_empty(),"receipt valid after several BUY actions")
	game=fixture();r=game.run();r.supports=["life_chain","perfect_copy"];r.inventory.growth_staff=1;r.stacks.growth_staff=0
	r.next_bonus=35;r.support_runtime.reserved_cash=120
	game.sell("fire_arrow",r.action_seq);trace=r.last_sale.effect_trace
	expect(trace.rows.any(func(e: Dictionary):return e.kind=="reserved_base" and e.amount==35),"base reservation consumed")
	expect(trace.rows.any(func(e: Dictionary):return e.kind=="reserved_cash" and e.amount==120),"fixed reservation separated")
	expect(trace.rows.any(func(e: Dictionary):return e.kind=="growth" and e.target=="growth_staff" and e.after==2 and e.stage=="after"),"sale growth not mislabelled as current receipt")
	game=fixture();r=game.run();r.visit_plan[0]={"customer_id":"hunter","need_id":"hunter_base","request_id":ShopNeeds.requests("hunter_base")[0].id}
	quote=ShopPrices.sale(r,"training_bow",game.customer());expect(quote.total==476,"unamplified bow example exact 476G")
	# Fixed data coverage: each effect rule can be explained without changing state.
	for id in ShopCatalog.items:
		var g: Dictionary=ShopBuildGoals.inspect(r,id)
		expect(not g.lines.is_empty(),"goal has real condition/effect "+id)
		var q: Dictionary=ShopPrices.sale(r,id,game.customer())
		expect(q.effect_rows.size()<=64 and q.effect_rows[0].amount==ShopCatalog.item(id).sell,"bounded quote evidence "+id)
	if failures==0: print("PATCH09_CHECKS_PASS: %d goal, evidence, ownership and migration assertions" % checks)
	quit(1 if failures else 0)
