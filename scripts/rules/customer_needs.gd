class_name ShopNeeds
extends RefCounted

static var entries: Dictionary={}

static func initialize() -> void:
	if not entries.is_empty(): return
	ShopCatalog.initialize()
	for row in ShopCatalog.read_json("customer_needs.json"): entries[row.id]=row

static func version(run: Dictionary) -> int:
	return int(run.get("demand_rules_version",1))

static func get_need(id: String) -> Dictionary:
	initialize()
	return entries.get(id,{})

static func requests(id: String) -> Array:
	var need: Dictionary=get_need(id)
	if need.is_empty(): return []
	ShopCustomerDialogue.initialize()
	var author: Dictionary=ShopCustomerDialogue.entries[need.customer_id]
	return author.requests if int(need.variant)==0 else author.needs[id].requests

static func request(id: String, request_id: String) -> Dictionary:
	for row in requests(id):
		if row.id==request_id: return row
	return {}

static func begin_day(run: Dictionary) -> void:
	if version(run)<2: return
	var rng=RandomNumberGenerator.new();rng.state=int(run.demand_rng_state)
	var ids: Array=ShopCatalog.customers.keys();ids.sort()
	var variants: Array=ShopOffers.sample_unique(ids,4,rng) if int(run.day)>1 else []
	var positions: Dictionary={}
	for cid in variants:
		var occurrences: Array=[]
		for i in range(run.schedule.size()):
			if run.schedule[i]==cid: occurrences.append(i)
		positions[int(occurrences[rng.randi_range(0,occurrences.size()-1)])]=cid
	var plan: Array=[]
	for i in range(run.schedule.size()):
		var cid: String=run.schedule[i]
		var nid: String=cid+"_base"
		if positions.has(i):
			var previous: String=str(run.last_variant_by_customer.get(cid,""))
			nid=cid+("_v2" if previous==cid+"_v1" else "_v1" if previous==cid+"_v2" else "_v%d" % rng.randi_range(1,2))
			run.last_variant_by_customer[cid]=nid
		var lines: Array=requests(nid)
		plan.append({"customer_id":cid,"need_id":nid,"request_id":lines[rng.randi_range(0,lines.size()-1)].id})
	run.visit_plan=plan;run.visit_plan_day=int(run.day);run.demand_rng_state=str(rng.state)

static func context(run: Dictionary, customer: Dictionary) -> Dictionary:
	if version(run)<2: return {}
	var plan: Array=run.get("visit_plan",[])
	var index: int=int(run.get("customer_index",0))
	if index>=plan.size() or int(run.get("visit_plan_day",0))!=int(run.get("day",1)): return {}
	var visit: Dictionary=plan[index]
	# An explicitly supplied hypothetical customer must never inherit another visit.
	if visit.customer_id!=customer.get("id",""): return {}
	var result: Dictionary=visit.duplicate()
	result.visit_day=int(run.day);result.visit_index=index
	return result

static func subtype(run: Dictionary, customer: Dictionary) -> String:
	var visit: Dictionary=context(run,customer)
	return str(customer.subtype) if visit.is_empty() else str(get_need(visit.need_id).subtype)

static func outcome(customer: Dictionary, need: Dictionary, item: Dictionary) -> String:
	if item.subtype==need.subtype: return "perfect"
	if item.family==customer.like: return "like"
	if item.family==customer.dislike: return "dislike"
	return "neutral"

static func validate(run: Dictionary) -> String:
	initialize()
	if not ShopSaveService.integral(run.get("demand_rules_version",0),1,2): return "고객 규칙 버전"
	if not run.get("demand_rng_state") is String or not run.demand_rng_state.is_valid_int(): return "요청 난수 상태"
	if not run.get("visit_plan") is Array or not run.get("last_variant_by_customer") is Dictionary: return "방문 계획 형식"
	if not ShopSaveService.integral(run.get("visit_plan_day",-1),0,5): return "방문 계획 일차"
	if version(run)==1:
		return "기존 판 방문 계획" if not run.visit_plan.is_empty() or run.visit_plan_day!=0 or not run.last_variant_by_customer.is_empty() else ""
	for cid in run.last_variant_by_customer:
		var nid=run.last_variant_by_customer[cid]
		if not nid is String or not entries.has(nid) or entries[nid].customer_id!=cid or entries[nid].variant==0: return "이전 방문 목적"
	var plan: Array=run.visit_plan
	var inactive: bool=run.phase in ["INITIAL_SUPPORT","DAY_START"] or (run.phase=="RESULT" and run.abandoned and plan.is_empty())
	if inactive:
		if not plan.is_empty() or run.visit_plan_day!=0: return "영업 전 방문 계획"
	else:
		if plan.size()!=10 or run.visit_plan_day!=run.day: return "방문 계획 개수 또는 일차"
		var variants: Array=[]
		for i in range(plan.size()):
			var row=plan[i]
			if not row is Dictionary or not row.get("need_id") is String or not row.get("request_id") is String: return "방문 목적 형식"
			var need: Dictionary=get_need(row.need_id)
			if need.is_empty() or row.get("customer_id","")!=run.schedule[i] or need.customer_id!=row.customer_id: return "방문 손님과 목적"
			if request(row.need_id,row.request_id).is_empty(): return "방문 요청 문장"
			if int(need.variant)>0:
				if row.customer_id in variants: return "중복 변주 손님"
				variants.append(row.customer_id)
				if run.last_variant_by_customer.get(row.customer_id,"")!=row.need_id: return "변주 이력 불일치"
		if variants.size()!=(0 if int(run.day)==1 else 4): return "일일 변주 횟수"
	var receipt: Dictionary=run.last_sale
	if receipt.is_empty(): return "판매 반응 누락" if run.phase=="BUY" else ""
	for key in ["customer_id","need_id","request_id","reaction_id","id"]:
		if not receipt.get(key) is String: return "판매 방문 기록 " + key
	var need: Dictionary=get_need(receipt.need_id)
	if need.is_empty() or need.customer_id!=receipt.customer_id or not ShopCatalog.items.has(receipt.id): return "판매 목적 또는 상품"
	if request(receipt.need_id,receipt.request_id).is_empty(): return "판매 요청 문장"
	if not ShopSaveService.integral(receipt.get("visit_day",0),1,int(run.day)) or not ShopSaveService.integral(receipt.get("visit_index",-1),0,9): return "판매 방문 순서"
	if not ShopSaveService.integral(receipt.get("total",0),1,1000000000) or not receipt.get("perfect") is bool: return "판매 판정 형식"
	var key: String=outcome(ShopCatalog.customers[receipt.customer_id],need,ShopCatalog.item(receipt.id))
	if receipt.reaction_id!=key or receipt.perfect!=(key=="perfect") or receipt.get("taste","")!={"perfect":"취향 적중","like":"좋아함","dislike":"꺼려함","neutral":"보통"}[key]: return "판매 판정 불일치"
	if run.phase=="BUY":
		var visit: Dictionary=plan[int(run.customer_index)]
		if receipt.visit_day!=run.day or receipt.visit_index!=run.customer_index: return "매입 반응 방문"
		for field in ["customer_id","need_id","request_id"]:
			if receipt[field]!=visit[field]: return "매입 반응 목적"
	return ""
