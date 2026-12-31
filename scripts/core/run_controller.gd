class_name ShopRunController
extends RefCounted

signal changed
var data: Dictionary
var saver: ShopSaveService
var rng = RandomNumberGenerator.new()
var last_feedback: Dictionary = {}
# Ephemeral action snapshots; never serialized and never used to calculate rules.
var last_presentation: Dictionary = {}
var last_closing_rows: Array=[]
var persist_enabled: bool = true
var new_game_error: String = ""
var business_error: String = ""
var business_candidate: bool = false

func _init(use_persistence: bool = true) -> void:
	ShopCatalog.initialize()
	persist_enabled = use_persistence
	saver = ShopSaveService.new()
	data = saver.load_data() if use_persistence else ShopSaveService.blank()

func run() -> Dictionary: return data.run

func customer() -> Dictionary:
	if data.run.is_empty() or data.run.schedule.is_empty(): return ShopCatalog.customers.values()[0]
	return ShopCatalog.customers[data.run.schedule[int(data.run.customer_index)]]

func _random_restore() -> void: rng.state = int(data.run.rng_state)

func _commit() -> void:
	data.run.rng_state = str(rng.state)
	data.run.action_seq = int(data.run.action_seq) + 1
	for id in data.run.inventory: discover(id)
	for id in data.run.buy_offers: discover(id)
	if persist_enabled: saver.save_data(data)
	changed.emit()

func discover(id: String) -> void:
	if not id in data.profile.discovered: data.profile.discovered.append(id)

func start(seed_value: int = -1) -> void:
	last_presentation = {}
	if seed_value == -1:
		rng.randomize(); seed_value = rng.randi()
	data.run = ShopRunState.new_run(seed_value)
	_random_restore()
	data.run.support_offers = ShopItemRules.initial_offers(data.run,rng)
	_commit()

# Prepare the complete replacement off to the side. A failed save never replaces
# the live run, consumes its RNG, or adds an abandoned record to its profile.
func new_game(expected_id: String, expected_seq: int, seed_value: int = -1) -> bool:
	new_game_error=""
	_restart_trace("begin")
	if str(data.run.get("id",""))!=expected_id or int(data.run.get("action_seq",-1))!=expected_seq:
		new_game_error="진행 상태가 바뀌었어요. 현재 화면에서 다시 시작해 주세요."
		return false
	var candidate: ShopRunController=ShopRunController.new(false)
	candidate.data=data.duplicate(true)
	if not candidate.run().is_empty() and candidate.run().phase!="RESULT":
		if not candidate.abandon(expected_seq): return false
	candidate.start(seed_value)
	_restart_trace("prepared")
	if candidate.run().id==expected_id: candidate.run().id+="-new"
	candidate.data.game_version=ShopCatalog.balance.version
	var error: String=ShopSaveService.validate(candidate.data)
	if not error.is_empty():
		new_game_error="새 게임을 준비하지 못했어요: "+error
		return false
	if persist_enabled:
		var stored: bool=saver.save_data(candidate.data)
		_restart_trace("stored="+str(stored)+" error="+saver.last_error)
		if not stored:
			new_game_error=saver.last_error
			return false
	data=candidate.data
	rng.state=int(data.run.rng_state)
	last_feedback={};last_presentation={};last_closing_rows=[]
	changed.emit()
	_restart_trace("applied")
	return true

func _restart_trace(stage: String) -> void:
	if OS.has_feature("web") and bool(JavaScriptBridge.eval("window.location.search.includes('ui_probe=1')")):
		print("RESTART_CHECK: "+stage)

func _allowed(seq: int, phases: Array) -> bool:
	return not data.run.is_empty() and int(data.run.action_seq) == seq and data.run.phase in phases

func choose_support(id: String, seq: int) -> bool:
	if not _allowed(seq,["INITIAL_SUPPORT","DAY_START"]) or not id in data.run.support_offers: return false
	_random_restore()
	var before: Dictionary = data.run.duplicate(true)
	var support: Dictionary = ShopCatalog.support(id)
	if data.run.phase == "INITIAL_SUPPORT":
		data.run.initial_support = id
		data.run.cash += int(support.cash)
		for item_id in support.items: ShopRunState.add_copy(data.run,item_id)
	else: data.run.supports.append(id)
	data.run.support_offers = []
	var transaction: Dictionary = data.run.duplicate(true)
	_begin_day()
	_present("support",before,transaction,{"support":id})
	_commit(); return true

func _begin_day() -> void:
	data.run.schedule = ShopCustomerSchedule.create(rng)
	data.run.customer_index = 0
	ShopNeeds.begin_day(data.run)
	data.run.day_ledger = ShopLedger.blank(false,int(data.run.action_seq))
	data.run.day_service_baseline = data.run.service_stats.duplicate(true)
	data.run.day_baseline = data.run.stats.duplicate(true)
	data.run.day_baseline.cash = data.run.cash
	ShopBusiness.begin_day(data.run)
	_enter_customer()

func _enter_customer() -> void:
	ShopManagement.normal_mode(data.run)
	data.run.phase = "CUSTOMER_START"
	ShopEffects.trigger(data.run,"customer_start")
	data.run.sale_rerolls = 1; data.run.buy_rerolls = 1
	data.run.sale_offers = ShopOffers.sale(data.run,rng)
	data.run.buy_offers = []
	data.run.phase = "SELL"

func sell(id: String, seq: int) -> bool:
	if ShopBusiness.enabled(run()) and not business_candidate: return _business_action("sale",id,seq,str(run().get("id","")))
	if not _allowed(seq,["SELL"]) or not id in data.run.sale_offers or not data.run.inventory.has(id): return false
	_random_restore()
	var before: Dictionary = data.run.duplicate(true)
	var quote: Dictionary = ShopPrices.sale(data.run,id,customer())
	data.run.cash += quote.total
	data.run.stats.sales += quote.price
	data.run.stats.bonuses += quote.bonus
	var new_best: bool = ShopLedger.record(data.run.ledger,id,quote)
	ShopLedger.record(data.run.day_ledger,id,quote)
	data.settings.sell_hint_seen = true
	data.run.next_bonus = 0
	if int(data.run.support_rules_version)==2: data.run.support_runtime.reserved_cash=0
	if quote.perfect:
		data.run.stats.perfect += 1
		ShopEffects.sale_trigger(data.run,id,true)
	ShopItemGrowth.sale(data.run,id)
	data.run.next_bonus = int(ShopItemRules.effects(data.run,id).get("next_bonus",0))
	if int(data.run.support_rules_version)==2:
		data.run.support_runtime.reserved_cash=ShopSupportRules.future_reservation(data.run,id)
		data.run.support_runtime.previous_family=ShopCatalog.item(id).family
	if ShopCatalog.item(id).consumable: ShopRunState.remove_copy(data.run,id)
	data.run.last_sale = {"id":id,"total":quote.total,"taste":quote.taste,"perfect":quote.perfect}
	if ShopNeeds.version(data.run)>=2:
		data.run.last_sale.merge(ShopNeeds.context(before,customer()))
		data.run.last_sale.reaction_id=ShopCustomerDialogue.outcome(quote)
	var business_event: Dictionary=ShopBusiness.sale(data.run,id)
	if ShopBusiness.enabled(data.run): data.run.last_sale.business_event=business_event
	ShopFeaturedDisplay.release(data.run)
	data.run.last_sale.effect_trace=ShopEffectEvidence.sale(before,data.run,id,quote,int(data.run.action_seq)+1)
	last_feedback = {"text":"+%dG · %s" % [quote.total,ShopCustomerDialogue.reaction(customer(),quote)],"kind":"coin","customer":customer().icon,"item":id,"perfect":quote.perfect,"best":new_best,"events":feedback_events(before,data.run)}
	data.run.phase = "BUY"
	data.run.buy_offers = ShopOffers.buy(data.run,rng)
	_present("sale",before,data.run,{"item":id,"quote":quote})
	_commit(); return true

func buy(id: String, seq: int, replacement: String = "") -> bool:
	if not _allowed(seq,["BUY"]) or not id in data.run.buy_offers: return false
	if int(data.run.inventory.get(id,0)) >= int(ShopCatalog.balance.max_copies): return false
	var price: int = ShopPrices.buy(data.run,id)
	if int(data.run.cash) < price: return false
	var full: bool = ShopRunState.total(data.run) >= ShopRunState.capacity(data.run)
	if full and (replacement.is_empty() or not ShopRunState.removable(data.run,replacement)): return false
	if not full and not replacement.is_empty(): return false
	# No mutation until ownership, price, replacement and the action sequence all pass.
	var before: Dictionary=data.run.duplicate(true)
	_random_restore()
	if full: ShopRunState.remove_copy(data.run,replacement)
	ShopRunState.add_copy(data.run,id)
	data.run.cash -= price; data.run.stats.buys += price
	ShopItemGrowth.purchase(before,data.run,price,replacement)
	discover(id)
	data.settings.buy_hint_seen=true
	var transaction: Dictionary=data.run.duplicate(true)
	_end_customer()
	last_feedback = {"text":"%s 입고 −%dG" % [ShopCatalog.item(id).name,price],"kind":"tap","item":id,"events":feedback_events(before,data.run)}
	_present("buy",before,transaction,{"item":id,"replacement":replacement,"cost":price})
	_commit(); return true

func skip_buy(seq: int) -> bool:
	if not _allowed(seq,["BUY"]): return false
	var before: Dictionary=data.run.duplicate(true)
	data.settings.buy_hint_seen=true
	_random_restore(); _end_customer()
	last_feedback={"text":"영업 마감" if data.run.phase in ["DAY_END","RESULT"] else "다음 손님","kind":"tap","events":feedback_events(before,data.run)}
	_present("skip",before,before)
	_commit(); return true

func reroll(seq: int) -> bool:
	if not _allowed(seq,["SELL","BUY"]): return false
	var key: String = "sale_rerolls" if data.run.phase == "SELL" else "buy_rerolls"
	var price: int = ShopPrices.reroll(data.run)
	if int(data.run[key]) <= 0 or int(data.run.cash) < price: return false
	var before: Dictionary=data.run.duplicate(true)
	_random_restore()
	data.run.cash -= price; data.run.stats.rerolls += price; data.run[key] -= 1
	if data.run.phase == "SELL": data.run.sale_offers = ShopFeaturedDisplay.overlay(data.run,ShopOffers.sale(data.run,rng))
	elif data.run.management.offer_mode=="ordered": data.run.buy_offers=ShopOffers.ordered(data.run,data.run.management.offer_family,rng)
	else: data.run.buy_offers = ShopOffers.buy(data.run,rng)
	last_feedback = {"text":"후보 재입고 −%dG" % price,"kind":"tap"}
	_present("reroll",before,data.run,{"cost":price})
	_commit(); return true

func place_order(family: String, seq: int) -> bool:
	if not _allowed(seq,["BUY"]) or not ShopManagement.order_error(data.run,family).is_empty(): return false
	var before: Dictionary=data.run.duplicate(true)
	_random_restore()
	var offers: Array=ShopOffers.ordered(data.run,family,rng)
	var cost: int=ShopManagement.order_fee(data.run)
	data.run.cash-=cost
	data.run.management.orders_left=0
	data.run.management.offer_mode="ordered";data.run.management.offer_family=family
	data.run.buy_offers=offers
	ShopManagement.record(data.run,"order",cost)
	last_feedback={"text":"%s 발주 −%dG" % [ShopCatalog.FAMILIES[family],cost],"kind":"tap"}
	_present("order",before,data.run,{"family":family,"cost":cost})
	_commit();return true

func clear_stock(id: String, seq: int) -> bool:
	if not _allowed(seq,["BUY"]) or not ShopManagement.clear_error(data.run,id).is_empty(): return false
	var before: Dictionary=data.run.duplicate(true)
	_random_restore()
	data.run.cash-=ShopManagement.CLEAR_FEE
	ShopRunState.remove_copy(data.run,id)
	data.run.management.clears_left=0
	ShopManagement.record(data.run,"clear",ShopManagement.CLEAR_FEE)
	last_feedback={"text":"%s 정리 −100G" % ShopCatalog.item(id).name,"kind":"tap","item":id,"events":feedback_events(before,data.run),"preserve_selection":true}
	_present("clear",before,data.run,{"item":id,"cost":ShopManagement.CLEAR_FEE})
	_commit();return true

func _end_customer() -> void:
	ShopManagement.normal_mode(data.run)
	data.run.phase = "CUSTOMER_END"
	if int(data.run.customer_index) == 9:
		var bonus: int = ShopEffects.day_cash(data.run)
		var safe: int=ShopSupportRules.safe_cash(data.run)
		var daily: int=350 if "day_bonus" in data.run.supports else 0
		last_closing_rows=[{"name":"금고","amount":safe},{"name":"지원","amount":daily},{"name":"상품","amount":bonus-safe-daily}]
		data.run.cash += bonus; data.run.stats.bonuses += bonus
		data.run.day_summary = {"cash":data.run.cash,"day_bonus":bonus,"change":int(data.run.cash)-int(data.run.day_baseline.cash)}
		for key in data.run.stats: data.run.day_summary[key] = int(data.run.stats[key])-int(data.run.day_baseline.get(key,0))
		if ShopBusiness.enabled(data.run): data.run.day_summary.business_stats=ShopBusiness.day_stats(data.run)
		data.run.day_summary.service_stats = ShopManagement.day_stats(data.run)
		data.run.day_summary.ledger = data.run.day_ledger.duplicate(true)
		data.run.day_summary.build_snapshot=ShopSynergies.snapshot(data.run)
		data.run.day_summary.build_inventory=data.run.inventory.duplicate(true)
		data.run.phase = "DAY_END"
		last_feedback = {"text":"%d일차 영업 마감" % int(data.run.day),"kind":"day"}
		if int(data.run.day) == int(ShopCatalog.balance.days): _finish(false)
	else:
		data.run.customer_index += 1
		_enter_customer()

func next_day(seq: int) -> bool:
	if not _allowed(seq,["DAY_END"]) or int(data.run.day) >= 5: return false
	var before: Dictionary=data.run.duplicate(true)
	_random_restore()
	data.run.day += 1
	data.run.management=ShopManagement.state(int(data.run.day))
	var condition: Dictionary = ShopCatalog.conditions[rng.randi_range(0,ShopCatalog.conditions.size()-1)]
	data.run.condition = {"id":condition.id}
	if condition.id in ["hype","shortage"]:
		var families: Array = ShopCatalog.FAMILIES.keys()
		data.run.condition.family = families[rng.randi_range(0,families.size()-1)]
	data.run.support_offers = ShopSupportOffers.daily(data.run,rng)
	data.run.phase = "DAY_START"
	data.run.visit_plan=[];data.run.visit_plan_day=0
	_present("day",before,data.run)
	_commit(); return true

func abandon(seq: int) -> bool:
	if ShopBusiness.enabled(run()) and not business_candidate: return _business_action("abandon","",seq,str(run().get("id","")))
	if data.run.is_empty() or int(data.run.action_seq) != seq or data.run.phase == "RESULT": return false
	var before: Dictionary=data.run.duplicate(true)
	_random_restore()
	# An initial-support abandonment still has a valid schedule for the result schema.
	if data.run.schedule.is_empty():
		data.run.schedule = ShopCustomerSchedule.create(rng)
		data.run.day_baseline = data.run.stats.duplicate(true)
		data.run.day_baseline.cash = data.run.cash
	data.run.support_offers=[]
	ShopBusiness.abandon(data.run)
	_finish(true)
	_present("abandon",before,data.run)
	_commit(); return true

func _finish(abandoned: bool) -> void:
	ShopManagement.normal_mode(data.run)
	data.run.phase = "RESULT"; data.run.abandoned = abandoned
	data.run.result = {"build_snapshot":ShopSynergies.snapshot(data.run),"support_snapshot":ShopSupportRules.snapshot(data.run),"id":data.run.id,"cash":int(data.run.cash),"success":not abandoned and int(data.run.cash) >= int(ShopCatalog.balance.goal),"abandoned":abandoned,"stats":data.run.stats.duplicate(true),"inventory":data.run.inventory.duplicate(true),"day":int(data.run.day),"ledger":data.run.ledger.duplicate(true),"service_stats":data.run.service_stats.duplicate(true)}
	if ShopBusiness.enabled(data.run): data.run.result.business_snapshot=ShopBusiness.snapshot(data.run)
	var found: bool = false
	for record in data.profile.records:
		if record.id == data.run.id: found = true
	if not found:
		data.profile.records.push_front(data.run.result.duplicate(true))
		if data.profile.records.size() > 10: data.profile.records.resize(10)
		if not abandoned: data.profile.best = maxi(int(data.profile.best),int(data.run.cash))

func pin_goal(id: String) -> void:
	if data.run.is_empty() or (not id.is_empty() and not ShopItemRules.eligible(data.run,id)): return
	data.run.goal_item=id
	if persist_enabled: saver.save_data(data)

func setting(key: String, value: bool) -> void:
	if key not in ["sound","fast","reduce_motion"]: return
	data.settings[key] = value
	if persist_enabled: saver.save_data(data)

func import_backup(raw: String) -> String:
	if raw.length() > 2000000: return "백업이 너무 커요."
	var parsed = ShopSaveService.decode(raw)
	var error: String = ShopSaveService.validate(parsed)
	if not error.is_empty(): return "가져올 수 없어요: " + error
	if persist_enabled and not saver.save_data(parsed): return saver.last_error
	data = parsed
	last_presentation = {}
	changed.emit(); return ""


func feedback_events(before: Dictionary, after: Dictionary) -> Array:
	var events: Array=[]
	var current: Dictionary=ShopCatalog.customers[before.schedule[int(before.customer_index)]]
	for row in ShopPreview.compare(before,after,current):
		if row.kind in ["condition","support_condition","loss","stack_loss"]: events.append(row)
	var ids: Array=after.stacks.keys(); ids.sort()
	for id in ids:
		var growth: int=int(after.stacks[id])-int(before.stacks.get(id,0))
		if growth>0: events.append(ShopPreview.entry("stack",id,"%s 축적 +%d" % [ShopCatalog.item(id).name,growth],growth))
	return events


func _present(action: String, before: Dictionary, transaction: Dictionary, details: Dictionary = {}) -> void:
	if action in ["buy","skip"] and data.run.phase in ["DAY_END","RESULT"]: details["closing_rows"]=last_closing_rows.duplicate(true)
	last_presentation = {"action":action,"before":before.duplicate(true),"transaction":transaction.duplicate(true),"after":data.run.duplicate(true),"details":details.duplicate(true),"seq":int(data.run.action_seq)+1,"run_id":data.run.id}


func _business_action(action: String,id: String,seq: int,expected_id: String) -> bool:
	business_error=""
	if not _allowed(seq,["INITIAL_SUPPORT","DAY_START","SELL","BUY","DAY_END"] if action=="abandon" else ["SELL"]) or str(run().id)!=expected_id: return false
	if not ShopBusiness.enabled(run()): return false
	var candidate=ShopRunController.new(false)
	candidate.data=data.duplicate(true);candidate.business_candidate=true
	candidate._random_restore()
	var before: Dictionary=candidate.run().duplicate(true)
	match action:
		"abandon":
			if not candidate.abandon(seq): return false
		"sale":
			if not candidate.sell(id,seq): return false
		"contract":
			business_error=ShopBusiness.accept_error(run(),id)
			if not business_error.is_empty(): return false
			ShopBusiness.accept(candidate.run(),id)
			candidate._present("contract",before,candidate.run(),{"cost":ShopBusiness.deposit(run().day)})
			candidate._commit()
		"decline":
			if ShopBusiness.current(run()).get("status","")!="offered" or run().customer_index!=0: return false
			ShopBusiness.skip(candidate.run());candidate._commit()
		"display":
			business_error=ShopFeaturedDisplay.error(run(),id)
			if not business_error.is_empty(): return false
			ShopFeaturedDisplay.apply(candidate.run(),id)
			candidate._present("display",before,candidate.run(),{"item":id,"cost":ShopFeaturedDisplay.COST})
			candidate._commit()
		_: return false
	var error: String=ShopSaveService.validate(candidate.data)
	if not error.is_empty(): business_error="거래를 준비하지 못했어요: "+error;return false
	if persist_enabled and not saver.save_data(candidate.data): business_error=saver.last_error;return false
	# Publish only after persistence succeeds. Preserve live run references held by
	# existing UI callbacks; no observer can see a half-applied candidate.
	var live_run: Dictionary=data.run
	live_run.clear();live_run.merge(candidate.run())
	candidate.data.run=live_run;data=candidate.data;rng.state=int(run().rng_state)
	last_feedback=candidate.last_feedback;last_presentation=candidate.last_presentation;last_closing_rows=candidate.last_closing_rows
	changed.emit();return true

func accept_contract(id: String,seq: int,expected_id: String) -> bool:
	return _business_action("contract",id,seq,expected_id)
func decline_contract(seq: int,expected_id: String) -> bool:
	return _business_action("decline","",seq,expected_id)
func feature_item(id: String,seq: int,expected_id: String) -> bool:
	return _business_action("display",id,seq,expected_id)
