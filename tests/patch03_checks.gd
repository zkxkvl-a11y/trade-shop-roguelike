extends SceneTree
var checks: int=0
var failures: int=0
const NEUTRAL={"subtype":"potion","like":"life","dislike":"ranged"}
func expect(value: bool,label: String) -> void:
 checks+=1
 if not value: failures+=1;push_error("PATCH03 CHECK: "+label)
func fixture(day: int = 2) -> ShopRunController:
 var game=ShopRunController.new(false);ShopTestFixtures.start_legacy(game,42);game.choose_support(game.run().support_offers[0],game.run().action_seq)
 ShopTestFixtures.legacy_customers(game.run())
 var run: Dictionary=game.run();run.day=day;run.phase="BUY";run.cash=1000;run.supports=[];run.condition={"id":"neutral"};run.next_bonus=0
 run.management=ShopManagement.state(day);run.buy_offers=["iron_axe","growth_staff","amber"]
 run.stacks={};run.inventory={"knight_sword":1,"wood_shield":1,"apprentice_sword":1}
 run.day_baseline.cash=1000;run.sale_offers=["knight_sword","wood_shield","apprentice_sword"]
 return game
func old_v2(data: Dictionary) -> Dictionary:
 var old: Dictionary=data.duplicate(true);old.schema_version=2;old.game_version="0.2.0"
 ShopTestFixtures.strip_demand_fields(old.run)
 old.run.day_summary.erase("build_snapshot");old.run.day_summary.erase("build_inventory")
 old.run.erase("item_rules_version");old.run.erase("goal_item");old.run.erase("support_rules_version");old.run.erase("support_runtime");old.run.result.erase("support_snapshot");old.run.result.erase("build_snapshot")
 for record in old.profile.records:record.erase("support_snapshot");record.erase("build_snapshot")
 if not old.run.is_empty():
  for key in ["management","service_stats","day_service_baseline"]:old.run.erase(key)
  old.run.stats.erase("services");old.run.day_baseline.erase("services");old.run.day_summary.erase("services");old.run.day_summary.erase("service_stats")
  if not old.run.result.is_empty():old.run.result.stats.erase("services");old.run.result.erase("service_stats")
 for record in old.profile.records:record.stats.erase("services");record.erase("service_stats")
 return old
func write_fixture(path: String,data: Dictionary) -> void:
 DirAccess.make_dir_recursive_absolute("res://build")
 var file=FileAccess.open(path,FileAccess.WRITE);file.store_string(JSON.stringify(data));file.close()
class MemorySave extends ShopSaveService:
 var raw: String=""
 var backup_raw: String=""
 var writes: int=0
 var fail_write: bool=false
 func _read(key: String) -> String: return raw if key==PRIMARY else backup_raw
 func save_data(data: Dictionary) -> bool:
  if fail_write: last_error="자동 저장 실패";return false
  if not validate(data).is_empty():return false
  writes+=1;backup_raw=raw;raw=JSON.stringify(data);return true

func _initialize() -> void:
 ShopCatalog.initialize()
 var game=fixture();var run: Dictionary=game.run()
 expect(ShopSaveService.validate(game.data).is_empty(),"fixture valid")
 write_fixture("res://build/management-save.json",game.data)
 write_fixture("res://build/legacy-v2-save.json",old_v2(game.data))
 # Pure management preview includes fee-driven ownership changes (PATCH09).
 var snapshot: String=JSON.stringify(game.data)
 var p: Dictionary=ShopManagement.preview(run,NEUTRAL,"wood_shield")
 expect(p.cash_after==900 and p.total_after==2,"clear cost and one copy")
 expect(p.entries.any(func(e):return e.kind=="condition" and e.id=="knight_sword" and e.delta==-1),"shield removal reports lost knight condition")
 var without_shield: Dictionary=run.duplicate(true);ShopRunState.remove_copy(without_shield,"wood_shield")
 expect(ShopPrices.sale(run,"knight_sword",NEUTRAL).total==450 and ShopPrices.sale(without_shield,"knight_sword",NEUTRAL).total==300,"underlying knight prices unchanged")
 expect(not p.entries.any(func(e):return e.kind=="price"),"management no obsolete customer quote")
 expect(p.entries.any(func(e):return e.kind=="discount" and e.delta==-18 and "18→0G" in e.text),"discount loss preview")
 for family in ShopCatalog.FAMILIES:ShopOffers.ordered_pool(run,family);ShopManagement.preview(run,NEUTRAL)
 expect(JSON.stringify(game.data)==snapshot,"inspection/cancel leaves every field intact")
 expect(ShopManagement.inclusion(7)=="3/7" and ShopManagement.inclusion(6)=="3/6" and ShopManagement.inclusion(2)=="2/2","exact inclusion fractions")
 var seq: int=run.action_seq;var rng_before: String=run.rng_state
 expect(game.clear_stock("wood_shield",seq),"clear accepted")
 expect(run.cash==900 and not run.inventory.has("wood_shield") and run.management.clears_left==0,"clear atomic payment inventory use")
 expect(run.rng_state==rng_before and run.phase=="BUY" and run.customer_index==0,"clear consumes no RNG or customer")
 expect(run.buy_offers==["iron_axe","growth_staff","amber"] and run.next_bonus==0,"clear preserves current offers/reservation")
 expect(ShopPrices.buy(run,"iron_axe")==190,"discount removal affects real purchase")
 expect(run.stats.services==100 and run.service_stats.clear_count==1 and run.service_stats.clear_spent==100,"clear ledger once")
 expect(run.ledger.receipts.is_empty() and run.day_ledger.receipts.is_empty(),"no sales ledger entry")
 expect(ShopSaveService.validate(game.data).is_empty(),"cleared snapshot valid")
 snapshot=JSON.stringify(game.data)
 expect(not game.clear_stock("apprentice_sword",seq) and JSON.stringify(game.data)==snapshot,"stale clear rejected")
 expect(not game.clear_stock("apprentice_sword",run.action_seq) and JSON.stringify(game.data)==snapshot,"daily clear limit")
 # Fees, tiers, shortage and copy limits.
 for day in range(1,6):expect(ShopManagement.order_fee(fixture(day).run())==[0,200,300,450,650][day-1],"fee day %d" % day)
 game=fixture();run=game.run();run.supports=["discount","reroll"];run.condition={"id":"inflation"};run.inventory.linen_bandage=3
 expect(ShopManagement.order_fee(run)==200 and ShopManagement.CLEAR_FEE==100,"fees do not inherit discounts or inflation")
 game=fixture();run=game.run();run.inventory.apprentice_sword=3
 var pool: Array=ShopOffers.ordered_pool(run,"melee")
 expect(not "apprentice_sword" in pool and not "crown_blade" in pool,"caps and day two rare tier excluded")
 var random=RandomNumberGenerator.new();random.seed=7
 var offered: Array=ShopOffers.ordered(run,"melee",random)
 expect(offered.size()==3 and offered[0]!=offered[1] and offered[1]!=offered[2] and offered[0]!=offered[2],"distinct ordered candidates")
 for id in offered:expect(ShopCatalog.item(id).family=="melee" and id in pool,"ordered membership "+id)
 # Tiny and empty pools are constructed boundaries, not randomized playthroughs.
 for id in pool:
  if id not in ["iron_axe","guild_sword"]:run.inventory[id]=3
 pool=ShopOffers.ordered_pool(run,"melee")
 expect(pool.size()==2 and ShopOffers.ordered(run,"melee",random).size()==2,"two valid types yield two")
 run.inventory.iron_axe=3;run.inventory.guild_sword=3
 snapshot=JSON.stringify(game.data)
 expect(not game.place_order("melee",run.action_seq) and JSON.stringify(game.data)==snapshot,"empty pool costs nothing")
 for condition in [{"id":"shortage","family":"magic"},{"id":"neutral"}]:
  game=fixture();run=game.run();run.condition=condition
  if condition.id=="neutral":run.cash=199
  snapshot=JSON.stringify(game.data)
  expect(not game.place_order("magic",run.action_seq) and JSON.stringify(game.data)==snapshot,"shortage or insufficient cash atomic")
 # Actual order uses a fixed RNG state, not a run simulation.
 game=fixture();run=game.run();seq=run.action_seq;run.buy_rerolls=0
 expect(game.place_order("melee",seq),"order after normal reroll remains allowed")
 expect(run.cash==800 and run.management.orders_left==0 and run.management.offer_mode=="ordered" and run.management.offer_family=="melee","order state and fee")
 expect(run.buy_rerolls==0 and run.customer_index==0 and run.phase=="BUY","order does not buy or restore reroll")
 expect(run.stats.services==200 and run.service_stats.order_spent==200 and run.service_stats.order_count==1,"order cost separate")
 expect(ShopSaveService.validate(game.data).is_empty(),"ordered snapshot valid")
 snapshot=JSON.stringify(game.data)
 expect(not game.place_order("magic",seq) and JSON.stringify(game.data)==snapshot,"double order ignored")
 expect(not game.place_order("magic",run.action_seq) and JSON.stringify(game.data)==snapshot,"no family change after use")
 var restored=ShopRunController.new(false);restored.data=ShopSaveService.decode(snapshot)
 expect(JSON.stringify(restored.data)==snapshot,"order restore exact")
 run.buy_rerolls=1;restored.run().buy_rerolls=1
 expect(game.reroll(run.action_seq) and restored.reroll(restored.run().action_seq),"ordered reroll accepted")
 expect(run.cash==700 and run.stats.rerolls==100 and run.management.orders_left==0,"normal reroll cost without second order")
 for id in run.buy_offers:expect(ShopCatalog.item(id).family=="melee","reroll stays in family")
 expect(JSON.stringify(game.data)==JSON.stringify(restored.data),"restored ordered reroll same RNG and candidates")
 expect(game.clear_stock("wood_shield",run.action_seq),"order and clear same customer allowed")
 expect(run.cash==600 and run.stats.services==300 and run.buy_rerolls==0,"combined costs and counters")
 expect(game.skip_buy(run.action_seq),"ordered skip ends customer")
 expect(run.management.offer_mode=="normal" and run.management.offer_family=="" and run.management.orders_left==0 and run.management.clears_left==0,"next customer clears mode only")
 expect(run.stats.services==300,"skipping does not refund fees")
 expect(ShopSaveService.validate(game.data).is_empty(),"next customer snapshot valid")
 # Cash threshold, stack loss, permanent protection and no triggers.
 game=fixture();run=game.run();run.inventory={"moon_book":1};run.cash=1050
 p=ShopManagement.preview(run,NEUTRAL)
 expect(p.cash_after==850 and p.entries.any(func(e):return e.kind=="addend" and e.id=="moon_book" and e.delta==-35),"order fee cash threshold preview")
 for copies in [1,2]:
  game=fixture();run=game.run();run.inventory={"growth_staff":copies,"apprentice_sword":1};run.stacks={"growth_staff":7};run.next_bonus=35
  var before_offers: Array=run.buy_offers.duplicate();rng_before=run.rng_state
  expect(game.clear_stock("growth_staff",run.action_seq),"clear stack copy")
  expect((not run.stacks.has("growth_staff")) if copies==1 else run.stacks.growth_staff==7,"shared stack lifecycle")
  expect(run.next_bonus==35 and run.rng_state==rng_before and run.buy_offers==before_offers,"clear no reserved bonus or RNG event")
 game=fixture();run=game.run();run.inventory={"apprentice_sword":1,"fire_arrow":3}
 snapshot=JSON.stringify(game.data)
 expect(not game.clear_stock("apprentice_sword",run.action_seq) and JSON.stringify(game.data)==snapshot,"last permanent protected")
 expect(game.clear_stock("fire_arrow",run.action_seq) and run.inventory.fire_arrow==2 and run.stats.sales==0,"clear consumable never sells it")
 for phase in ["SELL","DAY_START","DAY_END","RESULT"]:
  game=fixture();run=game.run();run.phase=phase;snapshot=JSON.stringify(game.data)
  expect(not game.place_order("melee",run.action_seq) and not game.clear_stock("wood_shield",run.action_seq) and JSON.stringify(game.data)==snapshot,"phase guard "+phase)
 for day in [1,5]:
  game=fixture(day);run=game.run()
  if day==5:run.customer_index=9
  snapshot=JSON.stringify(game.data)
  expect(not game.place_order("melee",run.action_seq) and not game.clear_stock("wood_shield",run.action_seq) and JSON.stringify(game.data)==snapshot,"first day/final customer blocked")
 # Full inventory keeps existing replacement atomicity after an order.
 game=fixture();run=game.run();run.cash=3000;run.inventory={"apprentice_sword":3,"wood_shield":3,"ember_wand":3,"training_bow":3,"health_potion":3,"pebble_charm":3}
 expect(game.place_order("melee",run.action_seq),"full warehouse can order")
 var id: String=run.buy_offers[0];snapshot=JSON.stringify(game.data)
 expect(not game.buy(id,run.action_seq) and JSON.stringify(game.data)==snapshot,"ordered full buy still needs replacement")
 expect(game.buy(id,run.action_seq,"pebble_charm") and ShopRunState.total(run)==18 and run.management.clears_left==1,"replacement consumes neither clear fee nor clear use")
 # Daily accounting, next day reset and final record.
 game=fixture();run=game.run();game.place_order("melee",run.action_seq);game.clear_stock("wood_shield",run.action_seq);run.customer_index=9
 expect(game.skip_buy(run.action_seq),"fixed final customer closes day")
 expect(run.day_summary.services==300 and run.day_summary.service_stats.order_spent==200 and run.day_summary.service_stats.clear_spent==100,"daily service detail")
 expect(run.day_summary.change==run.day_summary.sales+run.day_summary.bonuses-run.day_summary.buys-run.day_summary.rerolls-run.day_summary.services,"daily cash identity")
 expect(ShopSaveService.validate(game.data).is_empty(),"day end valid")
 expect(game.next_day(run.action_seq) and run.management.day==3 and run.management.orders_left==1 and run.management.clears_left==1,"new day resets once")
 expect(ShopSaveService.validate(game.data).is_empty(),"day start valid")
 game.choose_support(run.support_offers[0],run.action_seq)
 expect(run.day_service_baseline==run.service_stats and ShopManagement.day_stats(run)==ShopManagement.stats(),"daily baseline excludes past fees")
 game.abandon(run.action_seq)
 expect(run.result.stats.services==300 and run.result.service_stats.clear_count==1 and game.data.profile.records[0].service_stats.order_count==1,"abandon record retains service costs")
 expect(ShopSaveService.validate(game.data).is_empty(),"result valid")
 # Every persisted v2 phase upgrades without changing old values or future random draws.
 for phase in ["INITIAL_SUPPORT","SELL","BUY","DAY_START","DAY_END","RESULT"]:
  game=fixture();run=game.run()
  if phase=="INITIAL_SUPPORT":ShopTestFixtures.start_legacy(game,42);run=game.run()
  elif phase=="SELL":run.phase="SELL"
  elif phase=="DAY_START":run.phase="DAY_START";run.support_offers=["discount","growth","capacity"]
  elif phase=="DAY_END":run.customer_index=9;game.skip_buy(run.action_seq)
  elif phase=="RESULT":game.abandon(run.action_seq)
  var old: Dictionary=old_v2(game.data)
  var upgraded: Dictionary=ShopSaveService.decode(JSON.stringify(old))
  expect(ShopSaveService.validate(upgraded).is_empty(),"v2 phase migration "+phase)
  expect(upgraded.schema_version==9 and upgraded.run.stats.services==0,"new schema and zero real historical fees "+phase)
  for key in ["cash","phase","day","customer_index","inventory","stacks","sale_offers","buy_offers","rng_state","action_seq","supports","schedule","ledger","day_ledger"]:
   expect(upgraded.run[key]==old.run[key],"v2 unchanged "+phase+" "+key)
  if phase=="BUY":
   restored=ShopRunController.new(false);restored.data=upgraded
   game.data=ShopSaveService.migrate_v8(ShopSaveService.migrate_v7(ShopSaveService.migrate_v6(ShopSaveService.migrate_v5(ShopSaveService.migrate_v4(ShopSaveService.migrate_v3(game.data))))));run=game.run()
   game.reroll(run.action_seq);restored.reroll(restored.run().action_seq)
   expect(game.data==restored.data,"no management preserves all future fields exactly (dictionary order is not state)")
 # Invalid state/import boundaries cannot replace a live run.
 game=fixture();snapshot=JSON.stringify(game.data)
 for field in ["day","orders_left","offer_mode","offer_family"]:
  var bad: Dictionary=game.data.duplicate(true)
  bad.run.management[field]=99 if field in ["day","orders_left"] else "bad"
  expect(not game.import_backup(JSON.stringify(bad)).is_empty() and JSON.stringify(game.data)==snapshot,"reject bad management "+field)
 var bad: Dictionary=game.data.duplicate(true);bad.run.stats.services=1
 expect(not ShopSaveService.validate(bad).is_empty(),"reject inconsistent service total")
 bad=old_v2(game.data);bad.run.ledger.receipts.wood_shield=100
 expect(not game.import_backup(JSON.stringify(bad)).is_empty() and JSON.stringify(game.data)==snapshot,"reject corrupt v2 before migration")
 game.place_order("melee",game.run().action_seq);bad=game.data.duplicate(true);bad.run.buy_offers=["growth_staff"]
 expect(not ShopSaveService.validate(bad).is_empty(),"reject out of family ordered save")
 # Actual load_data must persist migrations, not only return an upgraded in-memory value.
 for old in [JSON.parse_string(FileAccess.get_file_as_string("res://build/legacy-save.json")),old_v2(fixture().data)]:
  var saver=MemorySave.new();saver.raw=JSON.stringify(old);var original: String=saver.raw
  var loaded: Dictionary=saver.load_data()
  expect(loaded.schema_version==9 and ShopSaveService.validate(loaded).is_empty(),"load legacy returns valid v6")
  expect(saver.writes==1 and JSON.parse_string(saver.raw).schema_version==9,"load automatically persists v6 from JSON number")
  expect(saver.backup_raw==original and loaded.run.action_seq==int(old.run.action_seq),"load preserves raw backup and sequence")
  saver=MemorySave.new();saver.raw=original;saver.fail_write=true;saver.load_data()
  expect(not saver.last_error.is_empty() and saver.raw==original and saver.writes==0,"migration write failure keeps original and reports error")
 if failures==0:print("PATCH03_CHECKS_PASS: %d fixed-state assertions; no full playthrough" % checks)
 quit(1 if failures else 0)
