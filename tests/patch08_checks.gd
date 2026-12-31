extends SceneTree

var checks: int=0
var failures: int=0
const DEMAND_FIELDS=["demand_rules_version","demand_rng_state","visit_plan_day","visit_plan","last_variant_by_customer"]

func expect(ok: bool,message: String) -> void:
	checks+=1
	if not ok: failures+=1;push_error("PATCH08: "+message)

func fixture() -> ShopRunController:
	var game=ShopRunController.new(false);ShopTestFixtures.start_legacy(game,77,2);game.choose_support(game.run().support_offers[0],game.run().action_seq)
	var r: Dictionary=game.run()
	r.day=2;r.management=ShopManagement.state(2);r.condition={"id":"neutral"};r.supports=[];r.stacks={};r.cash=3000;r.next_bonus=0
	r.inventory={"training_bow":1,"fire_arrow":1,"pearl_staff":1,"pebble_charm":1}
	r.sale_offers=["training_bow","fire_arrow","pebble_charm"]
	r.schedule=["hunter","guard","witch","scholar","swordswoman","engineer","herbalist","collector","hunter","collector"]
	r.visit_plan=[];r.visit_plan_day=2;r.last_variant_by_customer={}
	var variants: Array=["hunter_v1","guard_v2","witch_v2","scholar_v1"]
	for i in range(10):
		var cid: String=r.schedule[i];var nid: String=variants[i] if i<4 else cid+"_base"
		r.visit_plan.append({"customer_id":cid,"need_id":nid,"request_id":ShopNeeds.requests(nid)[0].id})
		if i<4: r.last_variant_by_customer[cid]=nid
	return game

func has_delta(rows: Array,kind: String,id: String,delta: int) -> bool:
	return rows.any(func(row: Dictionary):return row.kind==kind and row.id==id and row.delta==delta)

func _initialize() -> void:
	ShopNeeds.initialize();ShopCustomerDialogue.initialize()
	var game=ShopRunController.new(false);ShopTestFixtures.start_legacy(game,314,2)
	expect(game.data.schema_version==9 and ShopNeeds.version(game.run())==2,"new runs use schema 7 / demand 2")
	expect(ShopSaveService.validate(game.data).is_empty(),"initial support without plan valid")
	game.choose_support(game.run().support_offers[0],game.run().action_seq)
	var r: Dictionary=game.run()
	expect(ShopSaveService.validate(game.data).is_empty(),"generated first-day plan valid")
	expect(r.visit_plan.size()==10 and r.visit_plan.all(func(v: Dictionary): return ShopNeeds.get_need(v.need_id).variant==0),"first day baseline only")
	r.day=2;r.management=ShopManagement.state(2)
	var rng_before: String=r.rng_state;var schedule_before: Array=r.schedule.duplicate()
	ShopNeeds.begin_day(r)
	expect(r.rng_state==rng_before and r.schedule==schedule_before,"purpose generation preserves trading RNG and schedule")
	expect(ShopSaveService.validate(game.data).is_empty(),"generated second-day four-variant plan valid")
	var variant_ids: Array=[]
	for row in r.visit_plan:
		if ShopNeeds.get_need(row.need_id).variant>0: variant_ids.append(row.customer_id)
	expect(variant_ids.size()==4,"exactly four variants")
	for cid in variant_ids:expect(variant_ids.count(cid)==1,"distinct variant customer "+cid)
	var previous: Dictionary=r.last_variant_by_customer.duplicate()
	r.day=3;r.management=ShopManagement.state(3);ShopNeeds.begin_day(r)
	for row in r.visit_plan:
		if ShopNeeds.get_need(row.need_id).variant>0 and previous.has(row.customer_id): expect(previous[row.customer_id]!=row.need_id,"alternate on next variant")
	expect(ShopSaveService.validate(game.data).is_empty(),"later-day plan valid")
	# Exhaustive fixed demand/item classification, not a playthrough or seed study.
	var count: int=0;var reachable: int=0
	expect(ShopNeeds.entries.size()==24,"24 authored purposes")
	game=fixture();r=game.run()
	for nid in ShopNeeds.entries:
		var need: Dictionary=ShopNeeds.entries[nid];var customer: Dictionary=ShopCatalog.customers[need.customer_id]
		var lines: Array=ShopNeeds.requests(nid);count+=lines.size()
		var outcomes: Dictionary={}
		for line in lines: expect(not line.text.is_empty() and str(line.text).length()<=60,"bounded authored text "+line.id)
		r.schedule[0]=customer.id;r.visit_plan[0]={"customer_id":customer.id,"need_id":nid,"request_id":lines[0].id}
		var before: String=JSON.stringify(r)
		for id in ShopCatalog.items:
			var item: Dictionary=ShopCatalog.item(id)
			var key: String="perfect" if item.subtype==need.subtype else "like" if item.family==customer.like else "dislike" if item.family==customer.dislike else "neutral"
			var q: Dictionary=ShopPrices.sale(r,id,customer)
			expect(ShopCustomerDialogue.outcome(q)==key,"priority "+nid+" "+id)
			expect(q.taste_percent=={"perfect":140,"like":115,"dislike":55,"neutral":100}[key],"single multiplier "+nid+" "+id)
			expect(q.need_id==nid and not ShopCustomerDialogue.reaction(customer,q).is_empty(),"purpose and reaction "+nid+" "+id)
			outcomes[key]=true
		reachable+=outcomes.size()
		expect(JSON.stringify(r)==before,"quotes cannot mutate purpose or RNG")
	expect(count==56 and reachable==95,"56 requests and 95 reachable outcome combinations")
	game=fixture();r=game.run()
	expect(ShopSaveService.validate(game.data).is_empty(),"fixed variant fixture valid")
	var arrow: Dictionary=ShopPrices.sale(r,"fire_arrow",game.customer())
	expect(arrow.total==1120 and ShopPrices.sale(r,"training_bow",game.customer()).total==391,"arrow versus retained bow example")
	r.condition={"id":"precise"};expect(ShopPrices.sale(r,"fire_arrow",game.customer()).total==1360,"precise request 1.7 only");r.condition={"id":"neutral"}
	var text: String=ShopCustomerDialogue.request_text(r,game.customer())
	var plan: Array=r.visit_plan.duplicate(true);var demand_rng: String=r.demand_rng_state
	game.reroll(r.action_seq)
	expect(r.visit_plan==plan and r.demand_rng_state==demand_rng and ShopCustomerDialogue.request_text(r,game.customer())==text,"reroll preserves request and demand RNG")
	r.sale_offers=["fire_arrow"]
	var cash: int=r.cash;var seq: int=r.action_seq
	expect(game.sell("fire_arrow",seq),"variant sale commits")
	expect(r.cash-cash==1120 and not r.inventory.has("fire_arrow"),"correct money and one consumable removed")
	var reaction: String=ShopCustomerDialogue.panel_text(r,game.customer())
	expect(reaction.contains("화살") and r.last_sale.need_id=="hunter_v1","purpose-specific committed reaction")
	expect(ShopActionPresentation.new(game.last_presentation).value.customer_reaction==reaction,"animation and BUY reaction agree")
	expect(ShopSaveService.validate(game.data).is_empty(),"variant receipt validates")
	var encoded: String=JSON.stringify(game.data)
	expect(not game.sell("fire_arrow",seq) and JSON.stringify(game.data)==encoded,"duplicate sale cannot pay or grow")
	var decoded: Dictionary=ShopSaveService.decode(encoded)
	expect(decoded==game.data and ShopCustomerDialogue.panel_text(decoded.run,game.customer())==reaction,"exact new save and reaction restore")
	decoded.run.inventory={"wood_shield":1};decoded.run.stacks={}
	expect(ShopCustomerDialogue.panel_text(decoded.run,game.customer())==reaction,"later inventory does not rewrite reaction")
	game=fixture();r=game.run();r.customer_index=2;r.sale_offers=["pebble_charm"]
	expect(game.sell("pebble_charm",r.action_seq) and r.stacks.pearl_staff==1,"witch gem request triggers gem growth once")
	expect(ShopSaveService.validate(game.data).is_empty(),"cross-family perfect receipt valid")
	# Corrupt v2 plans must fail; do not silently fall back to old demand.
	for kind in ["id","owner","line","count","day","history","reaction"]:
		var bad: Dictionary=game.data.duplicate(true)
		match kind:
			"id":bad.run.visit_plan[2].need_id="missing"
			"owner":bad.run.visit_plan[2].customer_id="guard"
			"line":bad.run.visit_plan[2].request_id="missing"
			"count":bad.run.visit_plan.pop_back()
			"day":bad.run.visit_plan_day=1
			"history":bad.run.last_variant_by_customer.witch="witch_v1"
			"reaction":bad.run.last_sale.reaction_id="dislike"
		expect(not ShopSaveService.validate(bad).is_empty(),"reject corrupt "+kind)
	# Existing schema 5 is preserved under fixed demand, not retroactively changed.
	var old: Dictionary=fixture().data;old.schema_version=5;old.game_version="0.7.0"
	for field in DEMAND_FIELDS: old.run.erase(field)
	var upgraded: Dictionary=ShopSaveService.decode(JSON.stringify(old))
	expect(upgraded.schema_version==9 and upgraded.run.demand_rules_version==1,"v5 becomes legacy demand")
	var stripped: Dictionary=upgraded.run.duplicate(true)
	for field in DEMAND_FIELDS:stripped.erase(field)
	expect(stripped==old.run and ShopSaveService.validate(upgraded).is_empty(),"old game state preserved exactly")
	# Customer-independent ownership effects, replacement and final boundary.
	game=fixture();r=game.run();r.phase="BUY";r.buy_offers=["fire_arrow"]
	var frozen: String=JSON.stringify(r)
	var p: Dictionary=ShopBuildImpact.buy(r,"fire_arrow")
	expect(has_delta(p.entries,"addend","training_bow",160) and p.cash_after==2780 and p.remaining==39,"arrow purchase adds base synergy and exact cost")
	expect(not p.entries.any(func(e: Dictionary): return e.kind=="price") and not p.has("new_price"),"no customer sale conversion")
	expect(JSON.stringify(r)==frozen,"ownership preview is pure")
	r.schedule[0]="witch";r.visit_plan[0]={"customer_id":"witch","need_id":"witch_v1","request_id":ShopNeeds.requests("witch_v1")[0].id}
	expect(ShopBuildImpact.buy(r,"fire_arrow")==p,"buy impact independent of demand")
	expect(has_delta(ShopBuildImpact.sale_risks(r,"fire_arrow"),"addend","training_bow",-160),"sale exposes lost arrow addend")
	r.inventory={"apprentice_sword":3,"wood_shield":3,"growth_staff":1,"pebble_charm":3,"fire_arrow":3,"health_potion":3,"linen_bandage":2};r.stacks={"growth_staff":7}
	p=ShopBuildImpact.buy(r,"gold_potion");expect(p.needs_replacement and p.entries.is_empty(),"no invented full-capacity net effect")
	p=ShopBuildImpact.buy(r,"gold_potion","growth_staff")
	expect(has_delta(p.entries,"stack_loss","growth_staff",-7) and p.capacity_after==18,"replacement loses last shared stacks")
	r.day=5;r.customer_index=8;expect(ShopBuildImpact.remaining(r)==1,"one sale remaining")
	r.customer_index=9;p=ShopBuildImpact.buy(r,"gold_potion","growth_staff")
	expect(p.final and p.remaining==0 and not p.entries.any(func(e: Dictionary):return e.kind in ["growth","addend","new","price"]),"final purchase does not promote future selling")
	# Explicit boundaries without full automated play.
	game=fixture();r=game.run();r.customer_index=9;r.phase="BUY"
	game.skip_buy(r.action_seq);game.next_day(r.action_seq)
	expect(r.phase=="DAY_START" and r.visit_plan.is_empty() and r.visit_plan_day==0 and ShopSaveService.validate(game.data).is_empty(),"new day clears inactive plan")
	game.abandon(r.action_seq);expect(ShopSaveService.validate(game.data).is_empty() and r.visit_plan.is_empty(),"DAY_START abandonment without fake demand")
	game=ShopRunController.new(false);ShopTestFixtures.start_legacy(game,3,2);game.abandon(game.run().action_seq)
	expect(ShopSaveService.validate(game.data).is_empty() and game.run().visit_plan.is_empty(),"initial support abandonment without fake demand")
	game=fixture();game.run().phase="SELL"
	var file=FileAccess.open("res://build/visit-save.json",FileAccess.WRITE);file.store_string(JSON.stringify(game.data));file.close()
	game.sell("fire_arrow",game.run().action_seq);game.run().buy_offers=["fire_arrow","linen_bandage","wood_shield"]
	expect(ShopSaveService.validate(game.data).is_empty(),"fixed BUY preview save valid")
	file=FileAccess.open("res://build/visit-buy-save.json",FileAccess.WRITE);file.store_string(JSON.stringify(game.data));file.close()
	game=fixture();ShopTestFixtures.legacy_customers(game.run());game.sell("fire_arrow",game.run().action_seq)
	var legacy_buy: Dictionary=game.data.duplicate(true);legacy_buy.schema_version=5;legacy_buy.game_version="0.7.0"
	legacy_buy.run.last_sale.erase("effect_trace")
	for field in DEMAND_FIELDS: legacy_buy.run.erase(field)
	file=FileAccess.open("res://build/legacy-v5-save.json",FileAccess.WRITE);file.store_string(JSON.stringify(legacy_buy));file.close()
	if failures==0:print("PATCH08_CHECKS_PASS: %d fixed demand, receipt, save and ownership assertions" % checks)
	quit(1 if failures else 0)
