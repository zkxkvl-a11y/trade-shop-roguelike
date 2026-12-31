class_name ShopBusiness
extends RefCounted

const DAYS=[2,4]
const KEYS=["deposit_paid","deposit_returned","deposit_forfeited","reward_earned","display_spent"]
static func enabled(run: Dictionary) -> bool: return int(run.get("business_rules_version",0))==1
static func stats() -> Dictionary:
	return {"deposit_paid":0,"deposit_returned":0,"deposit_forfeited":0,"reward_earned":0,"display_spent":0}
static func install(run: Dictionary,seed_value: int = 0,version: int = 0) -> void:
	var rng=RandomNumberGenerator.new();rng.seed=seed_value ^ 12012027
	run.business_rules_version=version
	run.business_rng_state=str(rng.state) if version==1 else "0"
	run.business_contracts={};run.business_display=ShopFeaturedDisplay.state()
	run.business_display_log=[];run.business_stats=stats();run.day_business_baseline=stats()
static func definitions() -> Array: return ShopCatalog.read_json("business_contracts.json")
static func definition(id: String) -> Dictionary:
	for d in definitions():
		if d.id==id: return d
	return {}
static func deposit(day: int) -> int: return 120 if day==2 else 200
static func reward(day: int) -> int: return 450 if day==2 else 700
static func current(run: Dictionary) -> Dictionary:
	return run.get("business_contracts",{}).get(str(run.get("day",0)),{})
static func selected(c: Dictionary) -> Dictionary:
	for offer in c.get("offers",[]):
		if offer.id==c.get("selected",""): return offer
	return {}
static func offer_text(o: Dictionary) -> String:
	match str(o.id):
		"repeat_goods":return "%s 2회 판매" % ShopCatalog.item(o.target).name
		"supply_demo":return "소모품 1회 + 반복 상품 1회"
	return "서로 다른 3계열 판매"
static func eligibility(inventory: Dictionary) -> Dictionary:
	var permanent: Array=[];var families: Array=[];var consumable: bool=false
	var ids: Array=inventory.keys();ids.sort()
	for id in ids:
		var item: Dictionary=ShopCatalog.item(id)
		if item.consumable: consumable=true
		else: permanent.append(id)
		if not item.family in families: families.append(item.family)
	return {"permanent":permanent,"families":families,"consumable":consumable}
static func begin_day(run: Dictionary) -> void:
	if not enabled(run): return
	run.business_display=ShopFeaturedDisplay.state(int(run.day))
	run.day_business_baseline=run.business_stats.duplicate(true)
	if not int(run.day) in DAYS or run.business_contracts.has(str(run.day)): return
	var e: Dictionary=eligibility(run.inventory)
	var rng=RandomNumberGenerator.new();rng.state=int(run.business_rng_state)
	var offers: Array=[]
	for d in definitions():
		if d.id=="supply_demo" and not e.consumable: continue
		if d.id=="family_tour" and e.families.size()<3: continue
		var target: String=e.permanent[rng.randi_range(0,e.permanent.size()-1)] if d.id=="repeat_goods" else ""
		offers.append({"id":d.id,"target":target,"deposit":deposit(run.day),"reward":reward(run.day),"deadline":5})
	run.business_rng_state=str(rng.state)
	run.business_contracts[str(run.day)]={"day":int(run.day),"inventory":run.inventory.duplicate(true),"offers":offers,"status":"offered","selected":"","events":[],"escrow":0,"settled_seq":0,"reason":""}
static func accept_error(run: Dictionary,id: String) -> String:
	if not enabled(run): return "새 게임부터 이용할 수 있어요."
	var c: Dictionary=current(run)
	if run.phase!="SELL" or int(run.customer_index)!=0 or c.get("status","")!="offered": return "첫 판매 전에 한 건만 수락할 수 있어요."
	if not c.offers.any(func(o: Dictionary): return o.id==id): return "현재 의뢰를 골라 주세요."
	if int(run.cash)<deposit(run.day): return "보증금 %dG가 필요해요." % deposit(run.day)
	return ""
static func accept(run: Dictionary,id: String) -> void:
	var c: Dictionary=current(run);c.status="active";c.selected=id;c.escrow=deposit(run.day)
	run.cash-=c.escrow;run.business_stats.deposit_paid+=c.escrow
static func skip(run: Dictionary) -> void:
	var c: Dictionary=current(run)
	if c.get("status","")=="offered": c.status="skipped"
static func progress(c: Dictionary) -> Dictionary:
	var o: Dictionary=selected(c)
	if o.is_empty(): return {"count":0,"goal":0}
	var count: int=0;var consumed: bool=false;var permanent: bool=false;var families: Array=[]
	for event in c.events:
		var item: Dictionary=ShopCatalog.item(event.item)
		if event.item==o.target: count+=1
		if item.consumable: consumed=true
		else: permanent=true
		if not item.family in families: families.append(item.family)
	if o.id=="supply_demo": count=int(consumed)+int(permanent)
	if o.id=="family_tour": count=families.size()
	return {"count":count,"goal":int(definition(o.id).goal)}
static func fail(run: Dictionary,c: Dictionary,reason: String) -> void:
	run.business_stats.deposit_forfeited+=int(c.escrow);c.escrow=0
	c.status="failed";c.reason=reason;c.settled_seq=int(run.action_seq)+1
static func sale(run: Dictionary,id: String) -> Dictionary:
	if not enabled(run): return {}
	var c: Dictionary=current(run)
	if c.get("status","")=="offered": skip(run);return {}
	if c.get("status","")!="active": return {}
	c.events.append({"item":id,"index":int(run.customer_index),"seq":int(run.action_seq)+1})
	var p: Dictionary=progress(c);var pay: int=0;var returned: int=0
	if p.count>=p.goal:
		pay=reward(run.day);returned=int(c.escrow);c.escrow=0;c.status="completed";c.settled_seq=int(run.action_seq)+1
		run.cash+=pay+returned;run.business_stats.deposit_returned+=returned;run.business_stats.reward_earned+=pay
	elif int(run.customer_index)==4: fail(run,c,"deadline")
	return {"status":str(c.status),"count":int(p.count),"goal":int(p.goal),"reward":pay,"refund":returned,"deposit":deposit(run.day),"seq":int(run.action_seq)+1,"day":int(run.day),"index":int(run.customer_index),"id":str(c.selected)}
static func preview(run: Dictionary,id: String) -> Dictionary:
	var after: Dictionary=run.duplicate(true)
	return sale(after,id)
static func event_text(event: Dictionary) -> String:
	if event.is_empty(): return ""
	if event.status=="completed": return "의뢰 완료 · 보수 %dG + 보증금 반환 %dG" % [event.reward,event.refund]
	if event.status=="failed": return "기한 종료 · 보증금 %dG 사용" % event.deposit
	return "의뢰 도장 %d/%d" % [event.count,event.goal]
static func brief(run: Dictionary) -> String:
	var c: Dictionary=current(run)
	match c.get("status",""):
		"offered":return "길드 의뢰"
		"active":
			var p: Dictionary=progress(c)
			return "의뢰%d/%d·%d회" % [p.count,p.goal,maxi(0,5-int(run.customer_index)-(1 if run.phase=="BUY" else 0))]
		"completed":return "의뢰 완료"
		"failed":return "의뢰 종료"
	return "영업 수첩"
static func abandon(run: Dictionary) -> void:
	if not enabled(run): return
	for c in run.business_contracts.values():
		if c.status=="active": fail(run,c,"abandoned")
		elif c.status=="offered": c.status="skipped"
	ShopFeaturedDisplay.release(run)
static func day_stats(run: Dictionary) -> Dictionary:
	var out: Dictionary=stats()
	for key in KEYS: out[key]=int(run.business_stats[key])-int(run.day_business_baseline[key])
	return out
static func snapshot(run: Dictionary) -> Dictionary:
	return {"stats":run.business_stats.duplicate(true),"contracts":run.business_contracts.duplicate(true),"display_log":run.business_display_log.duplicate(true)}
static func numeric_stats(s: Variant) -> bool:
	if not s is Dictionary or s.size()!=KEYS.size(): return false
	for key in KEYS:
		if not ShopSaveService.integral(s.get(key,-1),0,1000000000): return false
	return true

# Validate completed history as well as live progress. Public snapshots contain
# only authored contract requirements and committed sales, never future needs.
static func validate_snapshot(s: Variant,max_seq: int = 1000000000) -> String:
	if not s is Dictionary or not numeric_stats(s.get("stats")) or not s.get("contracts") is Dictionary or not s.get("display_log") is Array: return "영업 기록 형식"
	var expected: Dictionary=stats()
	for key in s.contracts:
		if key not in ["2","4"]: return "의뢰 일차"
		var c=s.contracts[key]
		if not c is Dictionary or c.get("day")!=int(key) or not c.get("inventory") is Dictionary or not c.get("offers") is Array or not c.get("events") is Array: return "의뢰 형식"
		if c.get("status","") not in ["offered","active","completed","failed","skipped"] or not c.get("selected") is String or not c.get("reason") is String: return "의뢰 상태"
		if not ShopSaveService.integral(c.get("escrow",-1),0,200) or not ShopSaveService.integral(c.get("settled_seq",-1),0,max_seq): return "의뢰 예치 기록"
		if c.inventory.is_empty() or c.inventory.size()>39: return "의뢰 자격 기록"
		for id in c.inventory:
			if not ShopCatalog.items.has(id) or not ShopSaveService.integral(c.inventory[id],1,3): return "의뢰 자격 상품"
		var e: Dictionary=eligibility(c.inventory)
		if e.permanent.is_empty(): return "의뢰 반복 상품 자격"
		var expected_ids: Array=["repeat_goods"]
		if e.consumable: expected_ids.append("supply_demo")
		if e.families.size()>=3: expected_ids.append("family_tour")
		if c.offers.size()!=expected_ids.size(): return "의뢰 후보 개수"
		for i in range(c.offers.size()):
			var o=c.offers[i]
			if not o is Dictionary or o.get("id")!=expected_ids[i] or o.get("deposit")!=deposit(c.day) or o.get("reward")!=reward(c.day) or o.get("deadline")!=5: return "의뢰 후보 상수"
			if not o.get("target") is String or (o.id=="repeat_goods" and not o.target in e.permanent) or (o.id!="repeat_goods" and o.target!=""): return "의뢰 대상"
		if c.status in ["offered","skipped"]:
			if c.selected!="" or not c.events.is_empty() or c.escrow!=0 or c.settled_seq!=0 or c.reason!="": return "미수락 의뢰 상태"
			continue
		if selected(c).is_empty() or c.events.size()>5: return "수락 의뢰"
		expected.deposit_paid+=deposit(c.day)
		var previous_seq: int=0
		for i in range(c.events.size()):
			var ev=c.events[i]
			if not ev is Dictionary or not ShopCatalog.items.has(ev.get("item","")) or ev.get("index")!=i or not ShopSaveService.integral(ev.get("seq",0),previous_seq+1,max_seq): return "의뢰 판매 기록"
			previous_seq=int(ev.seq)
			if i<c.events.size()-1:
				var partial: Dictionary=c.duplicate(true);partial.events=c.events.slice(0,i+1)
				var pp: Dictionary=progress(partial)
				if pp.count>=pp.goal: return "완료 뒤 의뢰 추가 진행"
		var p: Dictionary=progress(c)
		if c.status=="active":
			if c.events.size()>=5 or p.count>=p.goal or c.escrow!=deposit(c.day) or c.settled_seq!=0 or c.reason!="": return "진행 중 의뢰 상태"
		elif c.status=="completed":
			if p.count<p.goal or c.escrow!=0 or c.settled_seq!=previous_seq or previous_seq==0 or c.reason!="": return "의뢰 완료 기록"
			expected.deposit_returned+=deposit(c.day);expected.reward_earned+=reward(c.day)
		else:
			if p.count>=p.goal or c.escrow!=0 or c.reason not in ["deadline","abandoned"]: return "의뢰 실패 기록"
			if c.reason=="deadline" and (c.events.size()!=5 or c.settled_seq!=previous_seq): return "의뢰 기한 기록"
			if c.reason=="abandoned" and c.settled_seq<=previous_seq: return "중도 종료 순서"
			expected.deposit_forfeited+=deposit(c.day)
	var days: Array=[]
	for row in s.display_log:
		if not row is Dictionary or not ShopSaveService.integral(row.get("day",0),2,5) or row.day in days or not ShopSaveService.integral(row.get("index",-1),0,9) or not ShopSaveService.integral(row.get("seq",0),1,max_seq) or not ShopCatalog.items.has(row.get("item","")): return "주력 진열 기록"
		days.append(row.day);expected.display_spent+=ShopFeaturedDisplay.COST
	if expected!=s.stats: return "영업 현금흐름 불일치"
	return ""

static func validate(run: Dictionary) -> String:
	if not ShopSaveService.integral(run.get("business_rules_version",-1),0,1): return "영업 규칙 버전"
	if not run.get("business_rng_state") is String or not run.business_rng_state.is_valid_int(): return "의뢰 난수 상태"
	for key in ["business_contracts","business_stats","business_display","day_business_baseline"]:
		if not run.get(key) is Dictionary: return "영업 상태 "+key
	if not run.get("business_display_log") is Array: return "진열 이력"
	var error: String=validate_snapshot(snapshot(run),int(run.action_seq))
	if not error.is_empty(): return error
	if not numeric_stats(run.day_business_baseline): return "영업 일일 기준"
	for key in KEYS:
		if run.day_business_baseline[key]>run.business_stats[key]: return "영업 일일 기준 범위"
	if not enabled(run):
		if run.business_stats!=stats() or not run.business_contracts.is_empty() or not run.business_display_log.is_empty() or run.business_display!=ShopFeaturedDisplay.state() or run.business_rng_state!="0" or run.day_business_baseline!=stats(): return "기존 판 신규 영업 상태"
		return ""
	if int(run.item_rules_version)!=3 or int(run.support_rules_version)!=2 or int(run.demand_rules_version)!=2: return "신규 영업 규칙 조합"
	var d: Dictionary=run.business_display
	if not ShopSaveService.integral(d.get("day",-1),0,5) or not ShopSaveService.integral(d.get("left",-1),0,1) or not d.get("item") is String or not ShopSaveService.integral(d.get("index",-2),-1,9): return "주력 진열 형식"
	var expected_day: int=0 if run.phase=="INITIAL_SUPPORT" else int(run.day)-1 if run.phase=="DAY_START" else int(run.day)
	if run.phase=="RESULT" and run.abandoned:
		if run.initial_support=="": expected_day=0
		elif run.visit_plan.is_empty() and int(run.demand_rules_version)==2: expected_day=int(run.day)-1
	if d.day!=expected_day: return "주력 진열 일차"
	var used: Array=run.business_display_log.filter(func(row: Dictionary): return row.day==d.day)
	if d.left!=(1 if d.day>=2 and used.is_empty() else 0): return "주력 진열 횟수"
	if not d.item.is_empty():
		if run.phase!="SELL" or d.index!=run.customer_index or d.day!=run.day or d.left!=0 or not run.inventory.has(d.item) or run.sale_offers.count(d.item)!=1 or run.sale_offers.back()!=d.item or used.is_empty() or used[0].item!=d.item or used[0].index!=d.index: return "주력 진열 고정"
	elif d.index!=-1: return "주력 진열 해제"
	for day in DAYS:
		var should: bool=day<=expected_day
		if run.business_contracts.has(str(day))!=should: return "의뢰 생성 일차"
	for c in run.business_contracts.values():
		if c.status=="offered" and (c.day!=run.day or run.phase!="SELL" or run.customer_index!=0): return "의뢰 수락 가능 단계"
		if c.status=="active":
			if c.day!=run.day or run.phase not in ["SELL","BUY"] or c.events.size()!=int(run.customer_index)+(1 if run.phase=="BUY" else 0): return "의뢰 진행 단계"
		if c.reason=="abandoned" and not (run.phase=="RESULT" and run.abandoned): return "의뢰 중도 마감 단계"
	for row in run.business_display_log:
		if row.day>expected_day or (row.day==run.day and row.index>run.customer_index): return "미래 진열 기록"
	return ""


static func validate_receipt(run: Dictionary) -> String:
	if not enabled(run) or run.last_sale.is_empty(): return ""
	var last: Dictionary=run.last_sale
	if not last.get("business_event") is Dictionary: return "의뢰 거래 기록 누락"
	var ev: Dictionary=last.business_event
	var c: Dictionary=run.business_contracts.get(str(last.get("visit_day",0)),{})
	var index: int=int(last.get("visit_index",-1))
	if c.is_empty() or c.get("selected","")=="" or index>=c.events.size():
		return "의뢰 거래 기록 불일치" if not ev.is_empty() else ""
	var event: Dictionary=c.events[index]
	if event.item!=last.id: return "의뢰 판매 상품 불일치"
	var partial: Dictionary=c.duplicate(true);partial.events=c.events.slice(0,index+1)
	var p: Dictionary=progress(partial)
	var state: String="completed" if p.count>=p.goal else "failed" if index==4 else "active"
	var expected: Dictionary={"status":state,"count":int(p.count),"goal":int(p.goal),"reward":reward(c.day) if state=="completed" else 0,"refund":deposit(c.day) if state=="completed" else 0,"deposit":deposit(c.day),"seq":int(event.seq),"day":int(c.day),"index":index,"id":str(c.selected)}
	return "" if ev==expected else "확정 의뢰 근거 불일치"
