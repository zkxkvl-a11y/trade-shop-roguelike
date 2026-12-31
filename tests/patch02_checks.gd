extends SceneTree
var checks: int=0
var failures: int=0
const NEUTRAL={"subtype":"potion","like":"life","dislike":"magic"}
const MAGIC_NEUTRAL={"subtype":"sword","like":"melee","dislike":"ranged"}
func expect(value: bool,label: String) -> void:
 checks+=1
 if not value: failures+=1; push_error("PATCH02 CHECK: "+label)
func fixture() -> ShopRunController:
 var game=ShopRunController.new(false);ShopTestFixtures.start_legacy(game,42);game.choose_support(game.run().support_offers[0],game.run().action_seq)
 ShopTestFixtures.legacy_customers(game.run())
 game.run().supports=[];game.run().condition={"id":"neutral"};game.run().next_bonus=0
 return game
func legacy(data: Dictionary) -> Dictionary:
 var old=data.duplicate(true);old.schema_version=1;old.game_version="0.1.0"
 ShopTestFixtures.strip_demand_fields(old.run)
 old.run.day_summary.erase("build_snapshot");old.run.day_summary.erase("build_inventory")
 old.settings.erase("sell_hint_seen");old.settings.erase("buy_hint_seen")
 if not old.run.is_empty():
  old.run.erase("item_rules_version");old.run.erase("goal_item");old.run.erase("support_rules_version");old.run.erase("support_runtime");old.run.result.erase("support_snapshot");old.run.result.erase("build_snapshot")
  old.run.erase("management");old.run.erase("service_stats");old.run.erase("day_service_baseline");old.run.stats.erase("services");old.run.day_baseline.erase("services");old.run.day_summary.erase("services");old.run.day_summary.erase("service_stats")
  if not old.run.result.is_empty():old.run.result.stats.erase("services");old.run.result.erase("service_stats")
  old.run.erase("ledger");old.run.erase("day_ledger");old.run.result.erase("ledger");old.run.day_summary.erase("ledger")
 for record in old.profile.records:record.erase("support_snapshot");record.erase("build_snapshot");record.erase("ledger");record.stats.erase("services");record.erase("service_stats")
 return old
func _initialize() -> void:
 ShopCatalog.initialize()
 var game=fixture();var run: Dictionary=game.run()
 run.inventory={"guild_sword":1,"apprentice_sword":1,"wood_shield":1};run.stacks={};run.cash=1000;run.phase="BUY"
 var snapshot: String=JSON.stringify(game.data)
 var customer: Dictionary={"subtype":"sword","like":"melee","dislike":"magic"}
 var impact: Dictionary=ShopPreview.buy(run,"iron_axe",customer)
 expect(impact.cost==172 and impact.cash_after==828,"exact purchase cost and cash")
 var guild: Array=impact.entries.filter(func(e):return e.kind=="price" and e.id=="guild_sword")
 expect(guild.size()==1 and guild[0].before==560 and guild[0].after==1008,"3 to 4 types activates 1.8")
 expect(impact.entries.any(func(e):return e.kind=="condition" and e.id=="guild_sword" and e.delta==1),"condition activation is explicit")
 expect(JSON.stringify(game.data)==snapshot,"preview has no state or RNG mutations")
 run.inventory={"growth_staff":1};run.stacks={"growth_staff":7};run.cash=2000
 impact=ShopPreview.buy(run,"growth_staff",MAGIC_NEUTRAL)
 expect(run.stacks.growth_staff==7 and impact.new_price==464,"shared stack stays 7 before next customer")
 expect(impact.entries.any(func(e):return e.kind=="growth" and e.delta==1 and "1→2" in e.text),"future rate 1 to 2")
 expect(not impact.entries.any(func(e):return e.kind=="price"),"no premature growth price")
 run.inventory={"moon_book":1};run.stacks={};run.cash=1050
 impact=ShopPreview.buy(run,"linen_bandage",MAGIC_NEUTRAL)
 var moon: Array=impact.entries.filter(func(e):return e.kind=="price" and e.id=="moon_book")
 expect(impact.cash_after==910 and moon[0].before==455 and moon[0].after==420,"cash threshold loss")
 expect(impact.entries.any(func(e):return e.kind=="discount"),"purchase discount effect shown")
 run.buy_offers=["linen_bandage","health_potion"]
 impact=ShopPreview.buy(run,"linen_bandage",MAGIC_NEUTRAL)
 expect(impact.buy_prices.any(func(e):return e.id=="health_potion" and e.before==120 and e.after==112),"actual later price reflects new discount")
 var rows: Array=[ShopPreview.entry("condition","a","좋아짐",1,1),ShopPreview.entry("condition","b","좋아짐2",1,1),ShopPreview.entry("price","c","나빠짐",-10,20)]
 expect("불리한" in " ".join(ShopPreview.summary(rows)),"negative effects cannot disappear behind positives")
 run.inventory={"training_bow":1,"fire_arrow":1};run.cash=1000
 var risks: Array=ShopPreview.sale_risks(run,"fire_arrow",NEUTRAL)
 expect(ShopPrices.sale(run,"fire_arrow",NEUTRAL).total==800,"consumable pays 800")
 expect(risks.any(func(e):return e.kind=="price" and e.id=="training_bow" and e.before==340 and e.after==180),"last arrow weakens bow")
 run.inventory={"growth_staff":1};run.stacks={"growth_staff":7};run.day=5;run.customer_index=9
 impact=ShopPreview.buy(run,"ledger_scroll",MAGIC_NEUTRAL)
 expect(impact.final and impact.entries.any(func(e):return e.kind=="day_cash" and e.delta==140),"final purchase gets current closing payout")
 expect(not impact.entries.any(func(e):return e.kind in ["price","growth","new","discount","condition"]),"no post-run earnings promises")
 run.day=1;run.customer_index=0;run.inventory={"growth_staff":1,"apprentice_sword":3,"wood_shield":3,"ember_wand":3,"health_potion":3,"pebble_charm":3,"training_bow":2}
 snapshot=JSON.stringify(game.data)
 expect(ShopPreview.buy(run,"linen_bandage",customer).needs_replacement,"full preview requires replacement first")
 impact=ShopPreview.buy(run,"linen_bandage",customer,"growth_staff")
 expect(impact.entries.any(func(e):return e.kind=="stack_loss" and e.delta==-7),"last stack loss preview")
 expect(JSON.stringify(game.data)==snapshot,"cancelled replacement preview is atomic")
 # Actual one sale, not an automated run.
 game=fixture();run=game.run();run.inventory={"apprentice_sword":1};run.stacks={};run.sale_offers=["apprentice_sword"];run.schedule[0]="swordswoman";run.supports=["perfect_bonus"]
 var quote: Dictionary=ShopPrices.sale(run,"apprentice_sword",game.customer());var seq: int=run.action_seq
 expect(game.sell("apprentice_sword",seq),"record one sale")
 expect(run.ledger.receipts.apprentice_sword==quote.total and run.ledger.counts.apprentice_sword==1,"receipt includes exact bonus once")
 expect(run.stats.sales+run.stats.bonuses==quote.total,"aggregate money matches receipt")
 expect(run.day_ledger.receipts==run.ledger.receipts and run.ledger.best.amount==quote.total,"daily and best receipt")
 snapshot=JSON.stringify(game.data)
 expect(not game.sell("apprentice_sword",seq) and JSON.stringify(game.data)==snapshot,"duplicate cannot increase receipt")
 expect(ShopSaveService.validate(game.data).is_empty(),"v2 sale snapshot valid")
 # Upgrade each persisted phase without replaying previous decisions.
 for phase in ["INITIAL_SUPPORT","SELL","BUY","DAY_START","DAY_END","RESULT"]:
  game=fixture();run=game.run()
  if phase=="INITIAL_SUPPORT":ShopTestFixtures.start_legacy(game,42)
  elif phase=="BUY":run.phase="BUY";run.buy_offers=["iron_axe"]
  elif phase=="DAY_START":run.phase="DAY_START";run.support_offers=["discount","growth","capacity"]
  elif phase=="DAY_END":run.phase="DAY_END";run.day_summary={"cash":run.cash,"change":0,"sales":0,"buys":0,"rerolls":0,"bonuses":0,"perfect":0,"day_bonus":0,"services":0,"service_stats":ShopManagement.stats(),"ledger":run.day_ledger.duplicate(true)}
  elif phase=="RESULT":game.abandon(run.action_seq)
  var old: Dictionary=legacy(game.data)
  var upgraded: Dictionary=ShopSaveService.decode(JSON.stringify(old))
  expect(ShopSaveService.validate(upgraded).is_empty(),"upgrade phase "+phase)
  expect(upgraded.schema_version==9 and upgraded.game_version=="0.12.0" and upgraded.run.ledger.partial,"partial statistics mark "+phase)
  for key in ["cash","phase","day","customer_index","inventory","stacks","sale_offers","buy_offers","rng_state","action_seq","supports","schedule","stats"]:
   var actual=upgraded.run[key].duplicate(true) if key=="stats" else upgraded.run[key]
   if key=="stats":actual.erase("services")
   expect(actual==old.run[key],"preserve "+phase+" "+key)
  expect(upgraded.settings.sell_hint_seen and upgraded.settings.buy_hint_seen,"old player does not get first tutorial")
  if phase=="SELL":
   DirAccess.make_dir_recursive_absolute("res://build")
   var output=FileAccess.open("res://build/legacy-save.json",FileAccess.WRITE);output.store_string(JSON.stringify(old));output.close()
   var restored=ShopRunController.new(false);restored.data=upgraded
   var id: String=run.sale_offers[0];game.sell(id,run.action_seq);restored.sell(id,restored.run().action_seq)
   for key in ["cash","inventory","rng_state","buy_offers","stats"]:expect(game.run()[key]==restored.run()[key],"same future after migration "+key)
  if phase=="RESULT":expect(upgraded.profile.records[0].ledger.partial,"old records are unknown not zero revenue")
 game=fixture();var invalid: Dictionary=legacy(game.data);invalid.run.inventory={"unknown":1}
 snapshot=JSON.stringify(game.data)
 expect(not game.import_backup(JSON.stringify(invalid)).is_empty() and JSON.stringify(game.data)==snapshot,"bad legacy backup cannot replace state")
 var corrupt: Dictionary=game.data.duplicate(true);corrupt.run.ledger.receipts.apprentice_sword=900
 expect(not ShopSaveService.validate(corrupt).is_empty(),"incomplete ledger rejected")
 expect(ShopLedger.top({"receipts":{"wood_shield":100,"apprentice_sword":100}})==["apprentice_sword","wood_shield"],"stable tie ordering")
 if failures==0:print("PATCH02_CHECKS_PASS: %d fixed-state assertions; no full playthrough" % checks)
 quit(1 if failures else 0)
