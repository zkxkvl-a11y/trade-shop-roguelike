extends SceneTree
var checks: int=0
var failures: int=0
const NEUTRAL={"subtype":"none","like":"none","dislike":"none"}
func expect(ok: bool, message: String) -> void:
	checks+=1
	if not ok: failures+=1;push_error("PATCH06: "+message)
func fixture() -> ShopRunController:
	var game=ShopRunController.new(false);game.start(77);game.choose_support(game.run().support_offers[0],game.run().action_seq)
	ShopTestFixtures.legacy_customers(game.run())
	var run: Dictionary=game.run();run.cash=6000;run.condition={"id":"neutral"};run.supports=[];run.stacks={};run.next_bonus=0
	return game
func _initialize() -> void:
	var game=fixture();var run: Dictionary=game.run()
	expect(run.item_rules_version==2 and game.data.schema_version==6,"new run versions")
	run.inventory={"training_bow":1,"fire_arrow":1,"twin_crossbow":1,"green_bow":1};run.sale_offers=["training_bow","fire_arrow","twin_crossbow"]
	var frozen: String=JSON.stringify(game.data)
	expect(ShopPrices.sale(run,"training_bow",NEUTRAL).total==372,"180 + 160 + 32 = 372")
	expect(ShopPrices.sale(run,"training_bow",NEUTRAL).synergy_boost==32,"only arrow addend boosted")
	expect(ShopPrices.sale(run,"fire_arrow",NEUTRAL).total==800,"arrow multiplier unchanged")
	expect(ShopPrices.sale(run,"twin_crossbow",NEUTRAL).total==945,"crossbow own 1.75 retained")
	expect(ShopPrices.sale(run,"green_bow",NEUTRAL).total==440,"family add not amplified")
	var old: Dictionary=run.duplicate(true);old.item_rules_version=1
	expect(ShopPrices.sale(old,"training_bow",NEUTRAL).total==340,"legacy unchanged")
	run.inventory.twin_crossbow=3
	expect(ShopPrices.sale(run,"training_bow",NEUTRAL).total==372,"duplicate amplifier nonstacking")
	run.inventory.twin_crossbow=1;run.inventory.erase("green_bow")
	expect(ShopPrices.sale(run,"training_bow",NEUTRAL).total==340,"3 types disables amplifier")
	run.inventory.fire_arrow=3
	expect(ShopPrices.sale(run,"training_bow",NEUTRAL).total==660,"duplicates do not count as fourth type")
	run.inventory.thunder_bow=1
	expect(ShopPrices.sale(run,"thunder_bow",NEUTRAL).total==2000,"1100 + 3*300")
	var risks: Array=ShopPreview.sale_risks(run,"fire_arrow",NEUTRAL)
	expect(risks.any(func(row: Dictionary):return row.kind=="price" and row.id=="training_bow" and row.delta==-192),"consumed copy loss precise")
	run.inventory.fire_arrow=1;risks=ShopPreview.sale_risks(run,"fire_arrow",NEUTRAL)
	expect(risks.any(func(row: Dictionary):return row.kind=="price" and row.id=="training_bow" and row.delta==-192),"last arrow and condition not double counted")
	run.next_bonus=35;run.supports=["consumable_wrap"]
	expect(ShopPrices.sale(run,"fire_arrow",NEUTRAL).total==1138,"round once then flat support, no amplifier on arrow")
	game=fixture();run=game.run();run.inventory={"pearl_staff":1,"pebble_charm":1,"amber":1};run.sale_offers=["pebble_charm","amber","pearl_staff"]
	for id in ShopCatalog.customers:
		if ShopCatalog.customers[id].subtype=="gem":run.schedule[0]=id;break
	expect(ShopPrices.sale(run,"pearl_staff",NEUTRAL).total==390,"water before gem trade")
	var seq: int=run.action_seq;var cash: int=run.cash;var q: Dictionary=ShopPrices.sale(run,"pebble_charm",game.customer())
	frozen=JSON.stringify(game.data)
	var predicted: Array=ShopPreview.sale_growth(run,"pebble_charm",game.customer())
	expect(predicted.size()==1 and predicted[0].after==1,"exact future growth preview")
	ShopPreview.buy(run,"moon_crystal",game.customer());ShopSynergies.lines(run,"pearl_staff");ShopSynergies.related(run,"pearl_staff",true)
	expect(JSON.stringify(game.data)==frozen,"all previews immutable")
	expect(game.sell("pebble_charm",seq) and run.cash==cash+q.total,"current receipt before growth")
	expect(run.stacks.pearl_staff==1 and ShopPrices.sale(run,"pearl_staff",NEUTRAL).total==415,"water 390 to 415")
	frozen=JSON.stringify(game.data)
	expect(not game.sell("pebble_charm",seq) and JSON.stringify(game.data)==frozen,"duplicate action not repeated")
	var restored=ShopRunController.new(false);restored.data=ShopSaveService.decode(frozen)
	expect(restored.data==game.data and ShopSaveService.validate(restored.data).is_empty(),"new growth restore exact")
	run.inventory.pearl_staff=3;ShopEffects.sale_trigger(run,"amber",true)
	expect(run.stacks.pearl_staff==2,"3 copies still grow once")
	ShopEffects.sale_trigger(run,"amber",false);ShopEffects.sale_trigger(run,"pearl_staff",true);ShopEffects.trigger(run,"customer_start")
	expect(run.stacks.pearl_staff==2,"not regular sale or unrelated perfect or visit")
	run.inventory.oracle_tome=1;run.inventory.ledger_stone=2;run.inventory.growth_staff=1;run.inventory.cosmic_staff=1
	run.supports=["perfect_copy","growth"];ShopEffects.sale_trigger(run,"amber",true)
	expect(run.stacks.pearl_staff==3 and run.stacks.oracle_tome==1 and run.stacks.ledger_stone==2,"existing gem perfect recipients once including copies")
	expect(run.stacks.growth_staff==2 and run.stacks.cosmic_staff==2,"copy support stays original targets")
	ShopRunState.remove_copy(run,"pearl_staff");expect(run.stacks.pearl_staff==3,"partial copy keeps stacks")
	ShopRunState.remove_copy(run,"pearl_staff");ShopRunState.remove_copy(run,"pearl_staff");expect(not run.stacks.has("pearl_staff"),"last copy clears stacks")
	# v1 and v2 support policies are independent from item versions.
	for supports in [1,2]:
		game=fixture();run=game.run();run.item_rules_version=1;run.support_rules_version=supports;run.inventory={"pearl_staff":1,"pebble_charm":1};run.sale_offers=["pearl_staff","pebble_charm"]
		ShopEffects.sale_trigger(run,"pebble_charm",true);expect(not run.stacks.has("pearl_staff"),"legacy pearl has no growth")
		var v4: Dictionary=game.data.duplicate(true);v4.schema_version=4;v4.game_version="0.5.0";v4.run.erase("item_rules_version");v4.run.erase("goal_item");ShopTestFixtures.strip_demand_fields(v4.run)
		var migrated: Dictionary=ShopSaveService.decode(JSON.stringify(v4))
		expect(ShopSaveService.validate(migrated).is_empty() and migrated.run.item_rules_version==1 and migrated.run.support_rules_version==supports,"v4 migration independent policies")
		for key in ["cash","inventory","stacks","sale_offers","buy_offers","rng_state","action_seq","support_runtime"]: expect(migrated.run[key]==v4.run[key],"migration keeps "+key)
	game=fixture();run=game.run();frozen=JSON.stringify(game.data)
	for version in [0,3,1.5]:
		var bad: Dictionary=game.data.duplicate(true);bad.run.item_rules_version=version
		expect(not game.import_backup(JSON.stringify(bad)).is_empty() and JSON.stringify(game.data)==frozen,"invalid version rejected")
	var bad: Dictionary=game.data.duplicate(true);bad.run.goal_item="removed_item"
	expect(ShopSaveService.decode(JSON.stringify(bad)).run.goal_item=="","unknown UI goal clears only goal")
	var state: Dictionary=run.duplicate(true);game.pin_goal("guild_sword");expect(run.action_seq==state.action_seq and run.rng_state==state.rng_state and run.cash==state.cash,"pin no economy or RNG mutation")
	run.inventory={"guild_sword":1,"wood_shield":1,"knight_sword":1}
	expect(ShopSynergies.helps_goal(run,"iron_axe") and not ShopSynergies.helps_goal(run,"wood_shield"),"goal needs new type, not duplicate")
	expect(ShopSynergies.influences(run,"wood_shield","knight_sword"),"shield to sword relation")
	expect(ShopSynergies.influences(run,"pebble_charm","pearl_staff"),"gem to staff relation")
	expect(ShopSynergies.lines(run,"gold_potion").size()==2,"both effects visible")
	# Browser fixture: static full inventory; only one controlled transaction is tested later.
	game=fixture();run=game.run();run.day=3;run.management=ShopManagement.state(3)
	run.inventory={"training_bow":1,"fire_arrow":1,"twin_crossbow":1,"green_bow":1,"pearl_staff":1,"pebble_charm":1,"amber":1,"guild_sword":1,"wood_shield":1,"knight_sword":1,"iron_axe":1,"growth_staff":1,"cosmic_staff":1,"honey_bottle":1,"gold_potion":1,"moon_crystal":1,"tri_crystal":1,"rainbow_crystal":1}
	run.sale_offers=["pebble_charm","fire_arrow","training_bow"];run.stacks={"pearl_staff":6,"growth_staff":8,"cosmic_staff":9};run.goal_item="twin_crossbow"
	for id in ShopCatalog.customers:
		if ShopCatalog.customers[id].subtype=="gem":run.schedule[0]=id;break
	for id in ShopCatalog.items:game.discover(id)
	expect(ShopSaveService.validate(game.data).is_empty(),"web fixture valid")
	var file=FileAccess.open("res://build/synergy-save.json",FileAccess.WRITE);file.store_string(JSON.stringify(game.data));file.close()
	if failures==0:print("PATCH06_CHECKS_PASS: %d fixed-state assertions" % checks)
	quit(1 if failures else 0)
