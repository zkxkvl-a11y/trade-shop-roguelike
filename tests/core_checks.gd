extends SceneTree
var failures: int = 0
var checks: int = 0

func expect(condition: bool, title: String) -> void:
	checks += 1
	if not condition: failures += 1; push_error("CHECK FAILED: " + title)

func fixture() -> ShopRunController:
	var game = ShopRunController.new(false)
	game.start(42)
	game.choose_support(game.run().support_offers[0],int(game.run().action_seq))
	ShopTestFixtures.legacy_customers(game.run())
	return game

func _initialize() -> void:
	ShopCatalog.initialize()
	expect(ShopCatalog.items.size()==39,"39 items; legacy pool separately covered")
	var rarity: Array = [0,0,0]
	var counts: Dictionary={"melee":0,"magic":0,"ranged":0,"life":0,"gem":0}
	for item in ShopCatalog.items.values():
		rarity[int(item.rarity)] += 1; counts[item.family] += 1
		expect(not item.description.is_empty() and int(item.buy)>0 and int(item.sell)>0,"complete item " + item.id)
	expect(rarity==[20,15,4],"rarity totals")
	expect(counts=={"melee":9,"magic":9,"ranged":9,"life":6,"gem":6},"family totals")
	for customer in ShopCatalog.customers.values(): expect(customer.like!=customer.dislike,"no conflicting preferences")
	var game=fixture()
	var run: Dictionary=game.run()
	expect(ShopSaveService.validate(game.data).is_empty(),"valid initialized state")
	var snapshot: String=JSON.stringify(game.data)
	var customer: Dictionary=ShopCatalog.customers.swordswoman
	var q: Dictionary=ShopPrices.sale(run,"apprentice_sword",customer)
	expect(q.total==ShopPrices.rounded((170+35*ShopEffects.metric(run,{"metric":"family","key":"melee"}))*140,100),"fixed pure price")
	ShopPrices.sale(run,"apprentice_sword",customer)
	ShopPrices.buy_changes(run,"ledger_stone",customer)
	expect(snapshot==JSON.stringify(game.data),"preview does not mutate or draw RNG")
	expect(ShopPrices.rounded(1005,10)==101 and ShopPrices.rounded(1004,10)==100,"round once half up")
	run.sale_offers=["apprentice_sword"]
	var sale_seq: int=run.action_seq
	var before_cash: int=run.cash
	var expected: Dictionary=ShopPrices.sale(run,"apprentice_sword",game.customer())
	var quantity: int=run.inventory.apprentice_sword
	expect(game.sell("apprentice_sword",sale_seq),"sale accepted")
	expect(run.cash-before_cash==expected.total,"actual receipt equals quote")
	expect(run.inventory.apprentice_sword==quantity,"repeat good persists")
	var after_sale: String=JSON.stringify(game.data)
	expect(not game.sell("apprentice_sword",sale_seq) and after_sale==JSON.stringify(game.data),"duplicate action rejected")
	expect(ShopSaveService.validate(JSON.parse_string(after_sale)).is_empty(),"sale snapshot valid")
	# A fixed consumable boundary, not an automated run.
	game=fixture(); run=game.run(); run.inventory.fire_arrow=1; run.stacks.fire_arrow=3; run.sale_offers=["fire_arrow"]
	game.sell("fire_arrow",run.action_seq)
	expect(not run.inventory.has("fire_arrow") and not run.stacks.has("fire_arrow"),"last consumable and its stack removed")
	# Shared stacks and new copies do not receive a past customer-start event.
	game=fixture(); run=game.run(); run.inventory.growth_staff=1; run.stacks.growth_staff=7
	ShopRunState.add_copy(run,"growth_staff")
	expect(run.stacks.growth_staff==7,"copy purchase preserves shared stack")
	ShopEffects.trigger(run,"customer_start")
	expect(run.stacks.growth_staff==9,"existing copies grow once per entry")
	ShopRunState.remove_copy(run,"growth_staff")
	expect(run.stacks.growth_staff==9,"remaining copy preserves stack")
	ShopRunState.remove_copy(run,"growth_staff")
	expect(not run.stacks.has("growth_staff"),"last disposal clears stack")
	# Next-sale effects apply later and preview total includes perfect bonuses.
	run.inventory.honey_bottle=1; run.sale_offers=["honey_bottle"]
	var honey: Dictionary=ShopPrices.sale(run,"honey_bottle",game.customer())
	var pre: int=run.cash; game.sell("honey_bottle",run.action_seq)
	expect(run.cash-pre==honey.total and run.next_bonus==35,"future bonus not retroactive")
	# Reroll sequence and cost are persisted separately.
	game=fixture(); run=game.run(); var roll_seq: int=run.action_seq; pre=run.cash
	expect(game.reroll(roll_seq),"sale reroll")
	expect(pre-run.cash==60 and run.sale_rerolls==0 and run.buy_rerolls==1,"separate reroll counters")
	expect(not game.reroll(run.action_seq),"reroll cannot repeat")
	var reload_data = ShopSaveService.decode(JSON.stringify(game.data))
	expect(ShopSaveService.validate(reload_data).is_empty(),"reroll snapshot valid")
	var restored=ShopRunController.new(false); restored.data=reload_data
	expect(restored.run().sale_offers==run.sale_offers and restored.run().rng_state==run.rng_state,"reload preserves offers and RNG")
	var chosen: String=run.sale_offers[0]
	game.sell(chosen,run.action_seq); restored.sell(chosen,restored.run().action_seq)
	expect(JSON.stringify(game.data)==JSON.stringify(restored.data),"restored next action deterministic")
	# Replacement cancellation: no operation until confirmation; invalid replacement atomic.
	game=fixture(); run=game.run(); run.phase="BUY"; run.cash=9999; run.buy_offers=["gold_potion"]
	run.inventory={"apprentice_sword":3,"wood_shield":3,"ember_wand":3,"training_bow":3,"health_potion":3,"pebble_charm":3}
	snapshot=JSON.stringify(game.data)
	expect(not game.buy("gold_potion",run.action_seq) and JSON.stringify(game.data)==snapshot,"full buy without selection unchanged")
	expect(not game.buy("gold_potion",run.action_seq,"invalid") and JSON.stringify(game.data)==snapshot,"invalid replacement unchanged")
	pre=run.cash; var cost: int=ShopPrices.buy(run,"gold_potion")
	expect(game.buy("gold_potion",run.action_seq,"pebble_charm"),"atomic replacement succeeds")
	expect(run.cash==pre-cost and run.inventory.pebble_charm==2 and run.inventory.gold_potion==1 and ShopRunState.total(run)==18,"atomic cost and inventory")
	var isolated=ShopRunState.new_run(9); isolated.inventory={"apprentice_sword":1,"fire_arrow":2}
	expect(not ShopRunState.removable(isolated,"apprentice_sword") and ShopRunState.removable(isolated,"fire_arrow"),"last permanent protected")
	isolated.sale_offers=[]
	var random=RandomNumberGenerator.new(); random.seed=91
	expect(ShopOffers.sale(isolated,random).size()==2,"less than three types")
	isolated.inventory.fire_arrow=3
	var buy_offers: Array=ShopOffers.buy(isolated,random)
	expect(not "fire_arrow" in buy_offers and buy_offers.size()==3,"capped item excluded")
	expect(buy_offers[0]!=buy_offers[1] and buy_offers[0]!=buy_offers[2] and buy_offers[1]!=buy_offers[2],"distinct buy candidates")
	isolated.condition={"id":"shortage","family":"melee"}
	for id in ShopOffers.buy(isolated,random): expect(ShopCatalog.item(id).family!="melee","shortage purchase only")
	var schedule: Array=ShopCustomerSchedule.create(random)
	expect(schedule.size()==10,"ten customers")
	for id in ShopCatalog.customers: expect(schedule.count(id)>=1 and schedule.count(id)<=2,"all eight plus two distinct extras")
	for i in range(1,schedule.size()): expect(schedule[i]!=schedule[i-1],"no consecutive equal customers")
	# Directly construct final-customer/day boundaries; do not auto-play 50 customers.
	game=fixture(); run=game.run(); run.phase="BUY"; run.customer_index=9; run.inventory={"apprentice_sword":1,"ledger_scroll":2}; run.buy_offers=[]
	pre=run.cash; var boundary_seq: int=run.action_seq
	expect(game.skip_buy(boundary_seq),"tenth customer ends")
	expect(run.phase=="DAY_END" and run.cash==pre+280,"day bonus once")
	expect(not game.skip_buy(boundary_seq) and run.cash==pre+280,"duplicate end rejected")
	game.next_day(run.action_seq)
	expect(run.day==2 and run.phase=="DAY_START" and run.support_offers.size()==3,"next day variable then support")
	game.choose_support(run.support_offers[0],run.action_seq)
	expect(run.phase=="SELL" and run.customer_index==0 and run.supports.size()==1,"day start after support")
	game=fixture(); run=game.run(); run.day=5; run.management=ShopManagement.state(5); run.customer_index=9; run.phase="BUY"; run.cash=25000; run.buy_offers=[]
	game.skip_buy(run.action_seq)
	expect(run.phase=="RESULT" and run.result.success and game.data.profile.records.size()==1,"final cash success")
	expect(not game.next_day(run.action_seq) and game.data.profile.records.size()==1,"no sixth day or repeated record")
	expect(ShopSaveService.validate(JSON.parse_string(JSON.stringify(game.data))).is_empty(),"result save valid")
	var broken: Dictionary=game.data.duplicate(true); broken.run.inventory={"missing":1}
	expect(not ShopSaveService.validate(broken).is_empty(),"corrupt import rejected")
	snapshot=JSON.stringify(game.data); game.import_backup(JSON.stringify(broken))
	expect(snapshot==JSON.stringify(game.data),"bad import leaves current data")
	game=fixture(); run=game.run(); run.cash=30000
	expect(run.phase=="SELL","goal early does not end run")
	game.abandon(run.action_seq)
	expect(run.result.abandoned and not run.result.success,"abandon cannot claim win")
	if failures==0: print("CORE_CHECKS_PASS: %d fixed-state assertions; no automated full playthrough" % checks)
	quit(1 if failures else 0)
