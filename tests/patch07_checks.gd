extends SceneTree

var checks: int=0
var failures: int=0
const EXAMPLES={
	"swordswoman":["leather_dagger","wood_shield","training_bow","health_potion"],
	"guard":["wood_shield","apprentice_sword","training_bow","ember_wand"],
	"witch":["pearl_staff","ledger_scroll","wood_shield","training_bow"],
	"scholar":["moon_book","pearl_staff","health_potion","wood_shield"],
	"hunter":["training_bow","mechanical_crossbow","health_potion","pebble_charm"],
	"engineer":["mechanical_crossbow","fire_arrow","wood_shield","honey_bottle"],
	"herbalist":["herbal_tea","linen_bandage","training_bow","leather_dagger"],
	"collector":["pebble_charm","","health_potion","training_bow"]
}
func expect(ok: bool,message: String) -> void:
	checks+=1
	if not ok: failures+=1;push_error("PATCH07: "+message)
func fixture() -> ShopRunController:
	var game=ShopRunController.new(false);game.start(77);game.choose_support(game.run().support_offers[0],game.run().action_seq)
	ShopTestFixtures.legacy_customers(game.run())
	game.run().condition={"id":"neutral"};game.run().cash=6000;game.run().stacks={}
	return game
func _initialize() -> void:
	var game=fixture();var run: Dictionary=game.run()
	var before: String=JSON.stringify(game.data)
	ShopCustomerDialogue.initialize()
	var requests: int=0;var reactions: int=0
	for cid in EXAMPLES:
		var customer: Dictionary=ShopCatalog.customers[cid]
		var row: Dictionary=ShopCustomerDialogue.entries[cid]
		requests+=row.requests.size();reactions+=row.reactions.size()
		var ids: Array=[]
		for index in range(3):
			var visit: Dictionary=run.duplicate(true);visit.customer_index=index
			var entry: Dictionary=ShopCustomerDialogue.request_entry(visit,customer)
			ids.append(entry.id)
			expect(not entry.text.is_empty() and str(entry.text).length()<=60,"bounded authored request "+cid)
			visit.action_seq+=8;visit.cash+=100;visit.rng_state="1";visit.sale_offers.reverse()
			expect(ShopCustomerDialogue.request_entry(visit,customer)==entry,"request independent of changing gameplay state "+cid)
			expect(ShopCustomerDialogue.request_entry(ShopSaveService.normalize(JSON.parse_string(JSON.stringify(visit))),customer)==entry,"request survives JSON restore "+cid)
		ids.sort();expect(ids[0]!=ids[1] and ids[1]!=ids[2],"three visit variants "+cid)
		for index in range(4):
			var item: String=EXAMPLES[cid][index]
			if item.is_empty(): continue
			var quote: Dictionary=ShopPrices.sale(run,item,customer)
			var key: String=["perfect","like","neutral","dislike"][index]
			expect(ShopCustomerDialogue.outcome(quote)==key,"authored category fixture "+cid+" "+item)
			expect(ShopCustomerDialogue.reaction(customer,quote)==row.reactions[key],"reaction follows actual outcome "+cid)
	expect(requests==24 and reactions==31,"complete requests and reachable outcomes")
	expect(JSON.stringify(game.data)==before,"dialogue and quotes do not mutate game data")
	expect(ShopCustomerDialogue.request_text(run,{"line":"기본 요청"})=="기본 요청","missing dialogue fallback")
	var legacy: Dictionary=run.duplicate(true);legacy.phase="BUY";legacy.erase("last_sale")
	expect(ShopCustomerDialogue.panel_text(legacy,game.customer())==ShopCustomerDialogue.BUY_FALLBACK,"old BUY without receipt is neutral")
	run.inventory={"training_bow":1,"fire_arrow":1,"pearl_staff":1,"pebble_charm":1}
	run.sale_offers=["training_bow","fire_arrow","pebble_charm"];run.schedule[0]="collector"
	for context in [ShopTradeContext.CATALOG,ShopTradeContext.BUY]:
		expect(ShopTradeContext.quote(run,"pebble_charm",game.customer(),"pebble_charm",context).is_empty(),"no customer quote in catalog or buy context")
	expect(ShopTradeContext.quote(run,"pebble_charm",game.customer(),"",ShopTradeContext.SALE_SELECTED).is_empty(),"unselected quote hidden")
	expect(ShopTradeContext.quote(run,"pearl_staff",game.customer(),"pearl_staff",ShopTradeContext.SALE_SELECTED).is_empty(),"non-offer quote hidden")
	var quote: Dictionary=ShopTradeContext.quote(run,"pebble_charm",game.customer(),"pebble_charm",ShopTradeContext.SALE_SELECTED)
	expect(quote==ShopPrices.sale(run,"pebble_charm",game.customer()),"selected quote uses settlement calculator")
	var sorted: Array=ShopInsights.inventory_ids(run,game.customer(),"",1)
	expect(sorted==ShopInsights.inventory_ids(run,ShopCatalog.customers.hunter,"",1),"inventory order independent of customer")
	var seq: int=run.action_seq;var cash: int=run.cash
	expect(game.sell("pebble_charm",seq),"fixed gem sale commits")
	expect(run.cash==cash+quote.total and run.stacks.pearl_staff==1,"quote and growth apply exactly once")
	var reaction: String=ShopCustomerDialogue.panel_text(run,game.customer())
	expect(reaction==ShopCustomerDialogue.entries.collector.reactions.perfect,"BUY shows committed reaction")
	var snapshot=ShopActionPresentation.new(game.last_presentation)
	expect(snapshot.value.customer_reaction==reaction,"receipt and BUY agree")
	var encoded: String=JSON.stringify(game.data)
	expect(not game.sell("pebble_charm",seq) and JSON.stringify(game.data)==encoded,"repeat sale rejected")
	var restored=ShopRunController.new(false);restored.data=ShopSaveService.decode(encoded)
	expect(ShopSaveService.validate(restored.data).is_empty() and restored.data==game.data,"current schema exact restore")
	expect(ShopCustomerDialogue.panel_text(restored.run(),restored.customer())==reaction,"reaction restores without price recalculation")
	restored.run().inventory={"apprentice_sword":1};restored.run().stacks={}
	expect(ShopCustomerDialogue.panel_text(restored.run(),restored.customer())==reaction,"later ownership does not rewrite reaction")
	# High cash is not satisfaction: a single fixed expensive disliked transaction.
	game=fixture();run=game.run();run.inventory={"cosmic_staff":1};run.stacks={"cosmic_staff":500};run.sale_offers=["cosmic_staff"];run.schedule[0]="guard"
	quote=ShopPrices.sale(run,"cosmic_staff",game.customer())
	expect(quote.total>=2000 and ShopCustomerDialogue.outcome(quote)=="dislike","large disliked quote fixture")
	game.sell("cosmic_staff",run.action_seq);snapshot=ShopActionPresentation.new(game.last_presentation)
	expect(snapshot.value.tier=="big" and snapshot.value.customer_reaction==ShopCustomerDialogue.entries.guard.reactions.dislike,"large sale does not fabricate satisfaction")
	# Fixed-state UI fixture, no automated run.
	game=fixture();run=game.run();run.id="patch07-dialogue";run.schedule[0]="hunter"
	run.inventory={"training_bow":1,"fire_arrow":1,"mechanical_crossbow":1,"pebble_charm":1,"pearl_staff":1}
	run.sale_offers=["training_bow","mechanical_crossbow","pebble_charm"]
	var file=FileAccess.open("res://build/dialogue-save.json",FileAccess.WRITE);file.store_string(JSON.stringify(game.data));file.close()
	if failures==0:print("PATCH07_CHECKS_PASS: %d authored dialogue, exposure, receipt and restore checks" % checks)
	quit(1 if failures else 0)
