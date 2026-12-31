extends SceneTree
var checks: int=0
var failures: int=0
class MemorySave extends ShopSaveService:
	var fail: bool=false
	var writes: int=0
	var written: Dictionary={}
	func save_data(value: Dictionary) -> bool:
		writes+=1
		if fail: last_error="저장 실패 검사";return false
		written=value.duplicate(true);last_error="";return true
func expect(ok: bool,message: String) -> void:
	checks+=1
	if not ok: failures+=1;push_error("PATCH12: "+message)
func fixture(day: int = 2) -> ShopRunController:
	var g=ShopRunController.new(false);g.start(1212);g.choose_support(g.run().support_offers[0],g.run().action_seq)
	var r: Dictionary=g.run()
	# Fixed day states, not an automated run. Earlier contract days were declined.
	r.cash=5000;r.supports=[];r.inventory={"regulars_sword":1,"wood_shield":1,"training_bow":1,"fire_arrow":1,"salvage_crossbow":1,"merchant_ledger":1,"health_potion":1,"pebble_charm":1}
	r.stacks={};r.item_runtime={"merchant_ledger":{"remainder":250}};r.action_seq=30;r.condition={"id":"neutral"};r.next_bonus=0
	ShopBusiness.install(r,1212,1)
	for prior in [2,4]:
		if prior<day: r.day=prior;ShopBusiness.begin_day(r);ShopBusiness.skip(r)
	r.day=day;r.customer_index=0;r.management=ShopManagement.state(day)
	g._random_restore();g._begin_day();r.rng_state=str(g.rng.state)
	r.sale_offers=["wood_shield","training_bow","health_potion"]
	# Fix the authored target without consulting hidden needs.
	if day in [2,4]: ShopBusiness.current(r).offers[0].target="regulars_sword"
	return g
func history(g: ShopRunController,id: String,items: Array) -> void:
	var r: Dictionary=g.run();g.accept_contract(id,r.action_seq,r.id)
	var c: Dictionary=ShopBusiness.current(r)
	c.events=[]
	for i in range(items.size()): c.events.append({"item":items[i],"index":i,"seq":10+i})
	r.customer_index=items.size();r.action_seq=40;r.phase="SELL"
func save_fixture(name: String,g: ShopRunController) -> void:
	expect(ShopSaveService.validate(g.data).is_empty(),"valid browser fixture "+name+": "+ShopSaveService.validate(g.data))
	var f=FileAccess.open("res://build/patch12-"+name+".json",FileAccess.WRITE);f.store_string(JSON.stringify(g.data));f.close()
func _initialize() -> void:
	ShopCatalog.initialize()
	var g=fixture();var r: Dictionary=g.run()
	expect(ShopSaveService.validate(g.data).is_empty(),"fresh day fixture: "+ShopSaveService.validate(g.data))
	expect(g.data.schema_version==9 and r.business_rules_version==1 and r.item_rules_version==3 and r.demand_rules_version==2 and r.support_rules_version==2,"independent versions")
	expect(ShopBusiness.current(r).offers.size()==3,"three eligible routes")
	var frozen: Dictionary=g.data.duplicate(true);var rng: String=r.rng_state;var demand: String=r.demand_rng_state
	ShopBusiness.begin_day(r);expect(g.data==frozen,"same day cannot redraw")
	expect(not g.accept_contract("unknown",r.action_seq,r.id) and g.data==frozen,"unknown contract immutable")
	expect(not g.accept_contract("repeat_goods",r.action_seq,"other-run") and g.data==frozen,"run identity guard")
	var seq: int=r.action_seq
	expect(g.accept_contract("repeat_goods",seq,r.id),"accept")
	expect(r.cash==4880 and r.business_stats.deposit_paid==120 and ShopBusiness.current(r).escrow==120,"one deposit")
	expect(r.rng_state==rng and r.demand_rng_state==demand and ShopItemGrowth.remainder(r)==250,"accept no RNG or ledger growth")
	frozen=g.data.duplicate(true)
	expect(not g.accept_contract("repeat_goods",seq,r.id) and not g.accept_contract("supply_demo",r.action_seq,r.id) and frozen==g.data,"duplicate and switch rejected")
	for cash in [119,120]:
		g=fixture();r=g.run();r.cash=cash
		expect(g.accept_contract("repeat_goods",r.action_seq,r.id)==(cash==120),"deposit exact cash boundary "+str(cash))
	for day in [2,4]:
		g=fixture(day);r=g.run();history(g,"repeat_goods",["regulars_sword"]);r.sale_offers=["regulars_sword","wood_shield","training_bow"]
		var before: Dictionary=g.data.duplicate(true);var quote: Dictionary=ShopPrices.sale(r,"regulars_sword",g.customer());var preview: Dictionary=ShopBusiness.preview(r,"regulars_sword")
		expect(g.data==before and preview.status=="completed","pure completion preview")
		expect(g.sell("regulars_sword",r.action_seq),"complete repeat day "+str(day)+": "+g.business_error)
		expect(r.cash==before.run.cash+quote.total+ShopBusiness.deposit(day)+ShopBusiness.reward(day),"exact separated total cash")
		expect(r.stacks.regulars_sword==1 and r.inventory.regulars_sword==1 and ShopItemGrowth.remainder(r)==250,"one growth, no refund purchase")
		expect(r.last_sale.total==quote.total and r.ledger.best.amount==quote.total,"sale ledger excludes commission/refund")
		expect(r.business_stats.reward_earned==ShopBusiness.reward(day) and r.business_stats.deposit_returned==ShopBusiness.deposit(day),"business entries exact")
		expect(r.last_sale.business_event==preview and ShopSaveService.validate(g.data).is_empty(),"preview and committed receipt match")
		frozen=g.data.duplicate(true);expect(ShopSaveService.decode(JSON.stringify(frozen))==frozen,"completion reload exact")
		expect(not g.sell("regulars_sword",int(r.action_seq)-1) and frozen==g.data,"completion duplicate rejected")
	# Independent fifth-sale boundaries, not a five-customer playthrough.
	for success in [true,false]:
		g=fixture();r=g.run();history(g,"repeat_goods",["wood_shield","regulars_sword","training_bow","health_potion"])
		r.sale_offers=["regulars_sword","wood_shield","fire_arrow"]
		var id: String="regulars_sword" if success else "wood_shield"
		var q: Dictionary=ShopPrices.sale(r,id,g.customer());var cash: int=r.cash
		expect(g.sell(id,r.action_seq),"fifth sale "+str(success)+": "+g.business_error)
		expect(ShopBusiness.current(r).status==("completed" if success else "failed"),"completion before deadline")
		expect(r.cash==cash+q.total+(570 if success else 0),"failure never charges twice")
		expect(r.business_stats.deposit_forfeited==(0 if success else 120),"escrow disposal")
		expect(ShopSaveService.validate(g.data).is_empty(),"deadline save valid")
	for order in [["fire_arrow","regulars_sword"],["regulars_sword","fire_arrow"]]:
		g=fixture();r=g.run();history(g,"supply_demo",[order[0]]);r.sale_offers=[order[1]]
		var expected_growth: int=1 if order[1]=="fire_arrow" else 0
		expect(g.sell(order[1],r.action_seq),"supply either order")
		expect(ShopBusiness.current(r).status=="completed" and int(r.stacks.get("salvage_crossbow",0))==expected_growth,"supply true consumption and growth")
		if expected_growth: expect(not r.inventory.has("fire_arrow"),"last arrow consumed once")
	g=fixture();r=g.run();history(g,"family_tour",["regulars_sword","training_bow"]);r.sale_offers=["wood_shield","pebble_charm","health_potion"]
	expect(ShopBusiness.preview(r,"wood_shield").count==2 and ShopBusiness.preview(r,"pebble_charm").count==3,"distinct families not item names")
	g.sell("pebble_charm",r.action_seq);expect(ShopBusiness.current(r).status=="completed","family complete")
	# Eligibility cannot invent unavailable rare requirements.
	g=fixture();r=g.run();ShopBusiness.install(r,3,1);r.inventory={"wood_shield":1};ShopBusiness.begin_day(r)
	expect(ShopBusiness.current(r).offers.size()==1 and ShopBusiness.current(r).offers[0].target=="wood_shield","only eligible route")
	g=fixture();r=g.run();seq=r.action_seq;r.cash=80;r.supports=["reroll","discount"];r.condition={"id":"reroll_fee"}
	frozen=g.data.duplicate(true)
	expect(not g.feature_item("wood_shield",seq,r.id) and frozen==g.data,"already offered no spend")
	expect(g.feature_item("regulars_sword",seq,r.id),"feature exact cash boundary")
	expect(r.cash==0 and r.business_stats.display_spent==80 and r.business_display.left==0,"fixed fee no support discount")
	expect(r.sale_offers==["wood_shield","training_bow","regulars_sword"] and r.rng_state==frozen.run.rng_state,"first two preserved no RNG")
	expect(ShopItemGrowth.remainder(r)==250,"display not ledger purchase")
	frozen=g.data.duplicate(true);expect(not g.feature_item("fire_arrow",r.action_seq,r.id) and frozen==g.data,"one display each day")
	# Original sampler consumption, including a naturally selected reserved item.
	g=fixture();r=g.run();g.feature_item("regulars_sword",r.action_seq,r.id)
	var a=RandomNumberGenerator.new();a.state=int(r.rng_state)
	var raw: Array=ShopOffers.sale(r,a);var expected: Array=ShopFeaturedDisplay.overlay(r,raw)
	expect(g.reroll(r.action_seq),"reroll after display")
	expect(r.sale_offers==expected and str(a.state)==r.rng_state and r.sale_offers.back()=="regulars_sword" and r.sale_offers.count("regulars_sword")==1,"pinned reroll same original RNG")
	var other: String=r.sale_offers[0];g.sell(other,r.action_seq)
	expect(r.business_display.item=="" and r.business_display.left==0 and r.business_stats.display_spent==80,"other sale consumes daily opportunity")
	g=fixture();r=g.run();g.decline_contract(r.action_seq,r.id);g.feature_item("regulars_sword",r.action_seq,r.id)
	expect(ShopBusiness.current(r).status=="skipped","display works without contract")
	# Exact rollback for each new decision and the entire sale/consumption/RNG.
	for action in ["accept","display","sale"]:
		g=fixture();r=g.run()
		if action=="sale": history(g,"supply_demo",["regulars_sword"]);r.sale_offers=["fire_arrow","wood_shield","training_bow"]
		var memory=MemorySave.new();memory.fail=true;g.saver=memory;g.persist_enabled=true
		frozen=g.data.duplicate(true);var engine_rng: int=g.rng.state;var presentation: Dictionary=g.last_presentation.duplicate(true)
		var ok: bool=false
		match action:
			"accept":ok=g.accept_contract("repeat_goods",r.action_seq,r.id)
			"display":ok=g.feature_item("regulars_sword",r.action_seq,r.id)
			"sale":ok=g.sell("fire_arrow",r.action_seq)
		expect(not ok and memory.writes==1 and g.data==frozen and g.rng.state==engine_rng and g.last_presentation==presentation,"save failure atomic "+action)
		memory.fail=false
		match action:
			"accept":ok=g.accept_contract("repeat_goods",r.action_seq,r.id)
			"display":ok=g.feature_item("regulars_sword",r.action_seq,r.id)
			"sale":ok=g.sell("fire_arrow",r.action_seq)
		expect(ok and memory.written==g.data and r.action_seq==int(frozen.run.action_seq)+1,"save retry exactly once "+action)
	# Legacy schema 8 preserves every original run field and both RNGs.
	g=fixture();r=g.run();ShopBusiness.install(r)
	var old: Dictionary=g.data.duplicate(true);old.schema_version=8;old.game_version="0.11.0"
	var fields: Array=["business_rules_version","business_rng_state","business_contracts","business_display","business_display_log","business_stats","day_business_baseline"]
	for field in fields: old.run.erase(field)
	var migrated: Dictionary=ShopSaveService.decode(JSON.stringify(old));var original: Dictionary=migrated.run.duplicate(true)
	for field in fields: original.erase(field)
	expect(original==old.run and migrated.schema_version==9 and migrated.run.business_rules_version==0,"v8 exact run migration")
	expect(ShopSaveService.validate(migrated).is_empty(),"legacy migrated valid")
	g.data=migrated;frozen=g.data.duplicate(true)
	expect(not g.feature_item("regulars_sword",r.action_seq,r.id) and g.data==frozen,"legacy cannot enable new spending")
	# Corruption must be rejected rather than silently rerolled or reset.
	g=fixture();r=g.run();g.accept_contract("repeat_goods",r.action_seq,r.id)
	for kind in ["escrow","fee","target","count","future","stats","display","version"]:
		var bad: Dictionary=g.data.duplicate(true);var c: Dictionary=bad.run.business_contracts["2"]
		match kind:
			"escrow":c.escrow=-1
			"fee":c.offers[0].deposit=1
			"target":c.offers[0].target="cosmic_staff"
			"count":c.events=[{"item":"regulars_sword","index":3,"seq":1}]
			"future":bad.run.business_contracts["4"]=c.duplicate(true)
			"stats":bad.run.business_stats.reward_earned=450
			"display":bad.run.business_display.item="regulars_sword"
			"version":bad.run.business_rules_version=0
		expect(not ShopSaveService.validate(bad).is_empty(),"reject corrupt "+kind)
	g=fixture();r=g.run();g.accept_contract("repeat_goods",r.action_seq,r.id);var cash: int=r.cash
	expect(g.abandon(r.action_seq),"abandon active")
	expect(r.cash==cash and r.business_stats.deposit_forfeited==120 and ShopSaveService.validate(g.data).is_empty(),"abandon no second debit and archived valid")
	g=fixture();r=g.run();g.accept_contract("repeat_goods",r.action_seq,r.id);frozen=g.data.duplicate(true)
	var memory=MemorySave.new();memory.fail=true;g.persist_enabled=true;g.saver=memory
	expect(not g.new_game(r.id,r.action_seq,99) and g.data==frozen,"new-game failure retains contract and escrow")
	memory.fail=false;expect(g.new_game(r.id,r.action_seq,99) and g.data.profile.records[0].business_snapshot.stats.deposit_forfeited==120,"successful restart archives forfeiture")
	# Day boundaries and final-sale eligibility are isolated saved states.
	g=fixture();r=g.run();g.decline_contract(r.action_seq,r.id)
	r.phase="DAY_END";r.customer_index=9;r.day_summary=r.stats.duplicate(true)
	r.day_summary.merge({"cash":r.cash,"day_bonus":0,"change":0,"ledger":r.day_ledger.duplicate(true),"service_stats":ShopManagement.stats()})
	expect(g.next_day(r.action_seq) and ShopSaveService.validate(g.data).is_empty(),"next DAY_START preserves prior business day")
	frozen=g.data.duplicate(true)
	expect(g.abandon(r.action_seq) and ShopSaveService.validate(g.data).is_empty(),"abandon before day opens")
	g.data=frozen;r=g.run()
	expect(g.choose_support(r.support_offers[0],r.action_seq) and r.business_display.day==3 and r.business_display.left==1 and ShopSaveService.validate(g.data).is_empty(),"daily refresh without a new contract")
	g=fixture(5);r=g.run();r.customer_index=9
	expect(ShopSaveService.validate(g.data).is_empty(),"final sale fixture valid")
	expect(g.feature_item("regulars_sword",r.action_seq,r.id),"final SELL display allowed")
	expect(g.sell("regulars_sword",r.action_seq) and g.skip_buy(r.action_seq) and r.phase=="RESULT" and ShopSaveService.validate(g.data).is_empty(),"final cash and archive valid")
	g=fixture();r=g.run();history(g,"repeat_goods",["regulars_sword"]);r.sale_offers=["regulars_sword"]
	g.sell("regulars_sword",r.action_seq)
	var altered: Dictionary=g.data.duplicate(true);altered.run.last_sale.business_event.reward=999
	expect(not ShopSaveService.validate(altered).is_empty(),"forged displayed reward rejected")
	# Costs never trigger ledger growth; exact preview remains pure.
	g=fixture();r=g.run();r.cash=79;frozen=g.data.duplicate(true)
	expect(not g.feature_item("regulars_sword",r.action_seq,r.id) and g.data==frozen,"79G display rejected without change")
	g=fixture();r=g.run();g.decline_contract(r.action_seq,r.id)
	var d: Dictionary=g.data.duplicate(true);d.run.phase="BUY"
	expect(not ShopFeaturedDisplay.error(d.run,"regulars_sword").is_empty(),"BUY cannot display")
	# Browser cases are independently constructed snapshots.
	g=fixture();save_fixture("offered",g)
	g=fixture();history(g,"repeat_goods",["regulars_sword"]);g.run().sale_offers=["regulars_sword","wood_shield","training_bow"];save_fixture("complete",g)
	g=fixture();history(g,"repeat_goods",["wood_shield","regulars_sword","training_bow","health_potion"]);g.run().sale_offers=["wood_shield","training_bow","health_potion"];save_fixture("deadline",g)
	g=fixture();g.decline_contract(g.run().action_seq,g.run().id);save_fixture("display",g)
	if failures==0: print("PATCH12_CHECKS_PASS: %d fixed-state business, cash, rollback and legacy assertions" % checks)
	quit(1 if failures else 0)
