extends SceneTree
var checks: int=0
var failures: int=0
class MemorySave extends ShopSaveService:
	var fail: bool=false
	var written: Dictionary={}
	var writes: int=0
	func save_data(value: Dictionary) -> bool:
		writes+=1
		if fail: last_error="저장 실패 검사";return false
		written=value.duplicate(true);last_error="";return true
func expect(ok: bool,message: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error("PATCH10: "+message)
func fixture(phase: String) -> ShopRunController:
	var game: ShopRunController=ShopRunController.new(false)
	game.start(101)
	if phase=="INITIAL_SUPPORT": return game
	game.choose_support(game.run().support_offers[0],game.run().action_seq)
	if phase=="BUY": game.sell(game.run().sale_offers[0],game.run().action_seq)
	elif phase=="DAY_START":
		game.run().day=2;game.run().management=ShopManagement.state(2)
		game.run().phase="DAY_START";game.run().visit_plan=[];game.run().visit_plan_day=0;game.run().support_offers=["perfect_bonus","discount","capacity"]
	elif phase=="DAY_END":
		game.run().phase="DAY_END"
		game.run().day_summary=game.run().stats.duplicate(true)
		game.run().day_summary.merge({"cash":game.run().cash,"day_bonus":0,"change":0,"ledger":ShopLedger.blank(),"service_stats":ShopManagement.stats()})
	elif phase=="RESULT": game.abandon(game.run().action_seq)
	return game
func _initialize() -> void:
	ShopCatalog.initialize()
	var empty: ShopRunController=ShopRunController.new(false)
	expect(empty.new_game("",-1,101),"empty start")
	expect(empty.run().phase=="INITIAL_SUPPORT" and empty.data.profile.records.is_empty(),"first start has no abandoned record")
	for phase in ["INITIAL_SUPPORT","SELL","BUY","DAY_START","DAY_END","RESULT"]:
		var game: ShopRunController=fixture(phase)
		expect(ShopSaveService.validate(game.data).is_empty(),"valid source phase "+phase+": "+ShopSaveService.validate(game.data))
		game.data.profile.best=9000;game.data.profile.discovered.append("cosmic_staff")
		game.data.settings.fast=true;game.data.settings.sound=false;game.data.settings.reduce_motion=true
		game.run().goal_item="training_bow"
		var before: Dictionary=game.data.duplicate(true)
		var id: String=game.run().id;var seq: int=game.run().action_seq
		var memory: MemorySave=MemorySave.new();memory.written=before.duplicate(true)
		game.saver=memory;game.persist_enabled=true
		memory.fail=true
		var rng_before: int=game.rng.state
		expect(not game.new_game(id,seq,202),"failed storage rejects start "+phase)
		expect(game.data==before and game.rng.state==rng_before and memory.written==before,"failure preserves active/stored/RNG "+phase)
		memory.fail=false
		expect(not game.new_game(id,seq+1,202) and memory.writes==1,"stale sequence not saved "+phase)
		expect(game.new_game(id,seq,202),"successful replacement "+phase)
		expect(game.run().id!=id and game.run().phase=="INITIAL_SUPPORT" and game.run().day==1,"fresh run identity and phase "+phase)
		expect(game.run().goal_item=="" and game.run().last_sale.is_empty() and game.run().supports.is_empty() and game.run().stacks.is_empty(),"run-only state cleared "+phase)
		expect(game.run().support_offers.size()==3 and game.run().item_rules_version==3 and game.run().demand_rules_version==2,"new rules and candidates "+phase)
		expect(game.data.settings==before.settings and game.data.profile.best==9000 and "cosmic_staff" in game.data.profile.discovered,"profile/preferences preserved "+phase)
		expect(game.data.profile.records.size()==1 and game.data.profile.records[0].id==id and game.data.profile.records[0].abandoned,"one old record "+phase)
		expect(memory.written==game.data and ShopSaveService.validate(game.data).is_empty(),"saved complete candidate "+phase)
		var committed: Dictionary=game.data.duplicate(true)
		expect(not game.new_game(id,seq,303) and game.data==committed and memory.writes==2,"double/stale confirm cannot overwrite next run "+phase)
		expect(ShopSaveService.decode(JSON.stringify(memory.written))==committed,"reload preserves support offers and RNG "+phase)
	var game: ShopRunController=fixture("SELL")
	game.run().cash=30000
	expect(game.new_game(game.run().id,game.run().action_seq,77),"abandon above goal")
	expect(game.data.profile.best==0 and not game.data.profile.records[0].success,"abandon not success or best")
	game=fixture("RESULT")
	var record: Dictionary=game.data.profile.records[0].duplicate(true)
	game.data.profile.records=[]
	for i in range(10):
		var row: Dictionary=record.duplicate(true);row.id="record-"+str(i);game.data.profile.records.append(row)
	game.run().phase="SELL";game.run().abandoned=false;game.run().result={}
	expect(game.new_game(game.run().id,game.run().action_seq,77),"bounded history restart")
	expect(game.data.profile.records.size()==10 and game.data.profile.records[1].id=="record-0" and game.data.profile.records[-1].id=="record-8","history keeps latest ten")
	game=fixture("BUY");game.run().item_rules_version=1;game.run().support_rules_version=1;game.run().support_runtime=ShopSupportRules.runtime()
	ShopTestFixtures.legacy_customers(game.run())
	expect(ShopSaveService.validate(game.data).is_empty(),"valid independent legacy rules: "+ShopSaveService.validate(game.data))
	expect(game.new_game(game.run().id,game.run().action_seq,77),"legacy restart")
	expect(game.run().item_rules_version==3 and game.run().support_rules_version==2 and game.run().demand_rules_version==2,"new run alone updates rules")
	var saved: FileAccess=FileAccess.open("res://build/restart-save.json",FileAccess.WRITE);saved.store_string(JSON.stringify(fixture("BUY").data));saved.close()
	if failures==0:print("PATCH10_CHECKS_PASS: %d atomic new-game, profile and save assertions" % checks)
	quit(1 if failures else 0)
