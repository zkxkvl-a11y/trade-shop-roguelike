class_name ShopEffectEvidence
extends RefCounted

# Display evidence, never a second price calculator. Amounts come from the quote
# or committed before/after ownership changes; no customer verdict is exposed.
const KINDS=["runtime_loss","trade_growth","spend_progress","base","add","amplifier","mult","accumulated","reserved_base","support","reserved_cash","perfect_item","perfect_support","growth","next_base","next_cash","loss","stack_loss","condition","support_condition","safe_cash","day_cash","discount","addend","progress","new"]
const UNITS=["base","cash","ratio","count","state"]

static func row(kind: String, target: String, text: String, amount: int, sources: Array = [], unit: String = "base", stage: String = "sale", support: String = "", old: int = 0, next: int = 0) -> Dictionary:
	var ids: Array=sources.duplicate();ids.sort()
	return {"kind":kind,"target":target,"text":text,"amount":amount,"sources":ids,"unit":unit,"stage":stage,"support":support,"before":old,"after":next}

static func sources(run: Dictionary, rule: Dictionary, target: String) -> Array:
	var ids: Array=[]
	for id in run.inventory:
		if ShopSynergies.matches(rule,id,target): ids.append(id)
	ids.sort();return ids

static func price_rows(run: Dictionary, id: String, quote: Dictionary) -> Array:
	var result: Array=[row("base",id,"상품 기본가 %dG" % quote.base,quote.base)]
	var e: Dictionary=ShopItemRules.effects(run,id)
	var add: Dictionary=e.get("add",{})
	if quote.synergy-quote.synergy_boost>0:
		result.append(row("add",id,"%s · 기본가 +%dG" % [ShopInsights.metric_name(add),quote.synergy-quote.synergy_boost],quote.synergy-quote.synergy_boost,sources(run,add,id)))
	if quote.synergy_boost>0:
		result.append(row("amplifier",id,"쌍날쇠뇌 · 화살 가산 증폭 +%dG" % quote.synergy_boost,quote.synergy_boost,["twin_crossbow"]))
	if quote.growth>0: result.append(row("accumulated",id,"누적 %d중첩 · 기본가 +%dG" % [int(run.stacks.get(id,0)),quote.growth],quote.growth,[],"base","sale","",int(run.stacks.get(id,0)),int(run.stacks.get(id,0))))
	if quote.reserved>0: result.append(row("reserved_base",id,"이전 예약 · 기본가 +%dG" % quote.reserved,quote.reserved))
	var c: Dictionary=ShopEffects.condition(run,id)
	if not c.is_empty() and c.active:
		result.append(row("mult",id,"%s · 상품 조건 ×%s" % [ShopInsights.metric_name(c.rule),ShopPrices.ratio_text(c.percent)],c.percent,sources(run,c.rule,id),"ratio"))
	for extra in quote.support_rows:
		result.append(row("support",id,"%s · 고정 +%dG" % [ShopCatalog.support(extra.id).name,extra.amount],extra.amount,[],"cash","sale",extra.id))
	if quote.reserved_cash>0: result.append(row("reserved_cash",id,"이전 포장 예약 · 고정 +%dG" % quote.reserved_cash,quote.reserved_cash,[],"cash"))
	if quote.perfect:
		var own: int=int(e.get("perfect_cash",0))
		if own>0: result.append(row("perfect_item",id,"상품 추가금 +%dG" % own,own,[],"cash"))
		if "perfect_bonus" in run.supports: result.append(row("perfect_support",id,"단골의 마음 · 고정 +100G",100,[],"cash","sale","perfect_bonus"))
	return result

static func changes(before: Dictionary, after: Dictionary, source: String, final_purchase: bool = false) -> Array:
	var result: Array=[]
	for change in ShopBuildImpact.compare(before,after,final_purchase):
		var target: String=str(change.id)
		var ids: Array=[]
		if ShopCatalog.items.has(target) and ShopCatalog.items.has(source) and (target==source or ShopSynergies.influences(after,source,target) or (target==ShopItemGrowth.LEDGER and change.kind in ["trade_growth","spend_progress"])): ids.append(source)
		# Family-wide discounts and cash thresholds are grouped facts, not item attribution.
		if not ShopCatalog.items.has(target): target=""
		result.append(row(change.kind,target,change.text,int(change.delta),ids,"state","after"))
	return result

static func sale(before: Dictionary, after: Dictionary, id: String, quote: Dictionary, seq: int) -> Dictionary:
	var rows: Array=quote.effect_rows.duplicate(true)
	# Consumption changes are evaluated separately from the cash received.
	if ShopCatalog.item(id).consumable:
		var consumed: Dictionary=before.duplicate(true);ShopRunState.remove_copy(consumed,id)
		for change in changes(before,consumed,id):
			if change.amount<0: rows.append(change)
	var ids: Array=after.stacks.keys();ids.sort()
	for target in ids:
		var old: int=int(before.stacks.get(target,0));var next: int=int(after.stacks[target])
		if next>old: rows.append(row("growth",target,"%s · %d→%d중첩" % [ShopCatalog.item(target).name,old,next],next-old,[id],"count","after","",old,next))
	if quote.future>0: rows.append(row("next_base",id,"다음 판매 · 기본가 +%dG 예약" % quote.future,quote.future,[],"base","after"))
	if quote.future_cash>0: rows.append(row("next_cash",id,"다음 판매 · 고정 +%dG 예약" % quote.future_cash,quote.future_cash,[],"cash","after","life_chain"))
	return {"version":1,"item":id,"day":int(before.day),"index":int(before.customer_index),"seq":seq,"total":int(quote.total),"rows":rows}

static func highlights(rows: Array, maximum: int = 2) -> Array:
	var sorted: Array=rows.filter(func(r: Dictionary): return r.kind!="base")
	sorted.sort_custom(func(a: Dictionary,b: Dictionary):
		if (a.amount<0)!=(b.amount<0): return a.amount<0
		var pa: int=priority(a);var pb: int=priority(b)
		return pa<pb if pa!=pb else str(a.target)+str(a.kind)<str(b.target)+str(b.kind))
	return sorted.slice(0,maximum)

static func priority(r: Dictionary) -> int:
	if r.kind in ["amplifier","mult","condition","support_condition"]: return 0
	if r.kind in ["add","addend","growth","trade_growth","accumulated"]: return 1
	return 2

static func valid(trace: Variant, run: Dictionary) -> bool:
	if trace==null: return true
	if not trace is Dictionary or trace.get("version")!=1: return false
	var last: Dictionary=run.last_sale
	if trace.get("item","")!=last.get("id","") or not ShopItemRules.eligible(run,trace.get("item","")): return false
	if not ShopSaveService.integral(trace.get("total",-1),1,1000000000) or trace.total!=last.get("total",-1): return false
	if not ShopSaveService.integral(trace.get("day",0),1,int(run.day)) or not ShopSaveService.integral(trace.get("index",-1),0,9): return false
	if not ShopSaveService.integral(trace.get("seq",0),1,int(run.action_seq)): return false
	if int(trace.day)==int(run.day) and int(trace.index)>int(run.customer_index): return false
	if run.phase=="BUY" and (trace.day!=run.day or trace.index!=run.customer_index): return false
	if last.has("visit_day") and (trace.day!=last.visit_day or trace.index!=last.visit_index): return false
	if not trace.get("rows") is Array or trace.rows.is_empty() or trace.rows.size()>64: return false
	for r in trace.rows:
		if not r is Dictionary: return false
		if r.get("kind","") not in KINDS or r.get("unit","") not in UNITS or r.get("stage","") not in ["sale","after"]: return false
		if not r.get("text") is String or r.text.is_empty() or r.text.length()>240: return false
		if not r.get("target") is String or (r.target!="" and not ShopItemRules.eligible(run,r.target)): return false
		if not r.get("support") is String or (r.support!="" and ShopCatalog.support(r.support).is_empty()): return false
		for key in ["amount","before","after"]:
			if not ShopSaveService.integral(r.get(key,null),-1000000000 if key=="amount" and r.stage=="after" else 0,1000000000): return false
		if not r.get("sources") is Array or r.sources.size()>ShopItemRules.pool(run).size(): return false
		var seen: Array=[]
		for source in r.sources:
			if not ShopItemRules.eligible(run,source) or source in seen: return false
			seen.append(source)
	return true
