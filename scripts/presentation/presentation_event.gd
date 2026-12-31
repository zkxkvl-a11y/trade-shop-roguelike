class_name ShopActionPresentation
extends RefCounted

# Immutable display snapshot. Never holds scene nodes or consumes the game's RNG.
var value: Dictionary
const TIMES = {"display":[0.40,0.20],"contract":[0.32,0.16],"sale":[0.90,0.42],"perfect":[1.05,0.48],"big":[1.25,0.55],"buy":[0.95,0.45],"combo":[1.10,0.50],"skip":[0.45,0.22],"reroll":[0.32,0.16],"order":[0.70,0.32],"clear":[0.50,0.24],"support":[0.95,0.45],"closing":[1.30,0.60],"day":[0.60,0.28],"result":[1.70,0.80],"abandon":[0.60,0.28]}

func _init(source: Dictionary) -> void:
	value=source.duplicate(true)
	var before: Dictionary=value.before
	var transaction: Dictionary=value.transaction
	var after: Dictionary=value.after
	var details: Dictionary=value.details
	value.combos=conditions(before,transaction)
	value.trade_growth=growth(before,transaction)
	value.visit_growth=growth(transaction,after)
	value.evidence=[]
	if value.action=="sale" and transaction.last_sale.get("effect_trace") is Dictionary: value.evidence=transaction.last_sale.effect_trace.rows.duplicate(true)
	elif value.action=="buy": value.evidence=ShopEffectEvidence.changes(before,transaction,str(details.item),ShopBuildImpact.remaining(before)==0)
	value.old_customer=portrait(before)
	value.next_customer=portrait(after)
	value.new_customer=int(before.customer_index)!=int(after.customer_index) or value.action=="support"
	value.closing=after.phase in ["DAY_END","RESULT"] and value.action in ["buy","skip"]
	value.tier=value.action
	if value.action=="sale":
		var quote: Dictionary=details.quote
		value.customer_reaction=ShopCustomerDialogue.reaction(ShopCatalog.customers[before.schedule[int(before.customer_index)]],quote)
		value.tier="big" if int(quote.total)>=2000 and int(before.day_ledger.best.get("amount",0))<2000 else "perfect" if quote.perfect else "sale"
		value.new_record=int(quote.total)>int(before.day_ledger.best.get("amount",0))
	if value.action=="buy" and (not value.combos.filter(func(row: Dictionary): return row.delta>0).is_empty() or int(ShopCatalog.item(details.item).rarity)>=2): value.tier="combo"
	if value.closing: value.tier="result" if after.phase=="RESULT" else "closing"
	freeze(value)

static func freeze(data: Variant) -> void:
	if data is Dictionary:
		for child in data.values(): freeze(child)
		data.make_read_only()
	elif data is Array:
		for child in data: freeze(child)
		data.make_read_only()

func duration(settings: Dictionary) -> float:
	if settings.get("reduce_motion",false): return 0.20
	return float(TIMES.get(value.tier,TIMES.sale)[1 if settings.get("fast",false) else 0])

func swap_fraction() -> float:
	if value.closing: return 0.82
	if value.action in ["buy","skip","support"]: return 0.70
	return 0.68

static func portrait(run: Dictionary) -> int:
	if run.schedule.is_empty(): return -1
	return int(ShopCatalog.customers[run.schedule[int(run.customer_index)]].icon)

static func growth(before: Dictionary, after: Dictionary) -> Array:
	var result: Array=[]
	var ids: Array=after.stacks.keys(); ids.sort()
	for id in ids:
		var delta: int=int(after.stacks[id])-int(before.stacks.get(id,0))
		if delta>0: result.append({"id":id,"delta":delta,"text":"%s %d→%d중첩" % [ShopCatalog.item(id).name,int(before.stacks.get(id,0)),int(after.stacks[id])]})
	return result

static func conditions(before: Dictionary, after: Dictionary) -> Array:
	var result: Array=[]
	var ids: Array=before.inventory.keys()
	for id in after.inventory:
		if not id in ids: ids.append(id)
	ids.sort()
	for id in ids:
		var had: bool=before.inventory.has(id)
		var has_now: bool=after.inventory.has(id)
		var old: Dictionary=ShopEffects.condition(before,id) if had else {}
		var current: Dictionary=ShopEffects.condition(after,id) if has_now else {}
		if bool(old.get("active",false))!=bool(current.get("active",false)):
			var delta: int=1 if current.get("active",false) else -1
			result.append({"source_id":id,"items":[id],"delta":delta,"text":"%s · 조건 %s" % [ShopCatalog.item(id).name,"완성" if delta>0 else "해제"]})
		if had and not has_now:
			result.append({"source_id":"loss_"+id,"items":[id],"delta":-1,"text":"%s 마지막 1개 제거" % ShopCatalog.item(id).name})
			if int(before.stacks.get(id,0))>0: result.append({"source_id":"stacks_"+id,"items":[id],"delta":-1,"text":"공유 중첩 %d 소멸" % before.stacks[id]})
	if ShopItemRules.amplifier(before)!=ShopItemRules.amplifier(after):
		var active: bool=ShopItemRules.amplifier(after)
		result.push_front({"source_id":"arrow_amplifier","items":["twin_crossbow","training_bow","thunder_bow"],"delta":1 if active else -1,"text":"쌍날쇠뇌 · 화살 가산 +20% "+("활성" if active else "해제")})
	# Group by source: a single sign affecting ten goods is one event, not ten.
	for support in ["stock_bundle","gem_display","variety_sign","perfect_copy"]:
		if support in ["gem_display","variety_sign"]:
			var previous: int=global_amount(before,support)
			var current: int=global_amount(after,support)
			if previous==current: continue
		var affected: Array=[]
		var biggest: int=0
		var target: int=0
		for id in ids:
			var old: int=support_amount(before,support,id)
			var current: int=support_amount(after,support,id)
			if old!=current:
				affected.append(id)
				if absi(current-old)>absi(biggest): biggest=current-old; target=current
		if not affected.is_empty():
			result.append({"source_id":support,"items":affected,"delta":biggest,"text":"%s · %s" % [ShopCatalog.support(support).name, ("적중 성장 +%d" % target if support=="perfect_copy" else "추가금 +%dG" % target) if biggest>0 else "조건 약화"]})
	return result

static func global_amount(run: Dictionary, support: String) -> int:
	if not ShopSupportRules.enabled(run,support): return 0
	return ShopSupportRules.gem_cash(run) if support=="gem_display" else ShopSupportRules.variety_cash(run)

static func support_amount(run: Dictionary, support: String, id: String) -> int:
	if not run.inventory.has(id): return 0
	if support=="perfect_copy": return ShopSupportRules.copy_growth(run,id)
	for row in ShopSupportRules.sale_extras(run,id).rows:
		if row.id==support: return int(row.amount)
	return 0

func heading() -> String:
	var d: Dictionary=value.details
	match value.action:
		"sale":
			if value.tier=="big": return "한몫 거래!"
			return "거래 성사"
		"display": return "주력 진열 완료"
		"contract": return "길드 의뢰 수락"
		"buy": return "새 조합 완성!" if value.combos.any(func(row: Dictionary): return row.delta>0) else "귀한 상품 입고!" if int(ShopCatalog.item(d.item).rarity)>=2 else "상품 입고"
		"skip": return "다음 손님을 맞아요"
		"reroll": return "새 매물이 도착했어요"
		"order": return "%s 발주 도착" % ShopCatalog.FAMILIES[d.family]
		"clear": return "창고 정리"
		"support": return ShopCatalog.support(d.support).name
		"day": return "%d일차 영업 준비" % int(value.after.day)
		"abandon": return "오늘의 가게 기록"
	return ""

func detail_lines(visit: bool = false) -> Array:
	var result: Array=[]
	if visit:
		for row in value.visit_growth: result.append("손님 방문 · "+row.text)
		return result.slice(0,2)
	for row in ShopEffectEvidence.highlights(value.evidence): result.append(str(row.text))
	for row in value.combos:
		if not row.text in result: result.append(str(row.text))
	for row in value.trade_growth: result.append("성장 · "+row.text)
	if value.action=="sale":
		var quote: Dictionary=value.details.quote
		if int(quote.get("reserved_cash",0))>0: result.append("예약 +%dG 수령액에 포함" % quote.reserved_cash)
		if int(value.after.get("next_bonus",0))>0: result.append("다음 판매 기본가 +%d 예약" % value.after.next_bonus)
		if ShopSupportRules.reserved(value.after)>0: result.append("다음 판매 추가금 +%dG 예약" % ShopSupportRules.reserved(value.after))
		if result.is_empty() and value.new_record and value.tier!="big": result.append("오늘 기록한 최고 거래")
	if value.action=="clear": result.push_front("처분 보상 0G · 실제 손실 반영")
	if value.action=="support" and str(value.details.support).begins_with("start_"):
		var support: Dictionary=ShopCatalog.support(value.details.support)
		var names: Array=[]
		for id in support.items: names.append(ShopCatalog.item(id).name)
		result.push_front(" · ".join(names))
	if value.action=="sale":
		var business: Dictionary=value.transaction.last_sale.get("business_event",{})
		if not business.is_empty(): result.push_front(ShopBusiness.event_text(business))
	if result.size()>2: return [result[0],str(result[1])+" 외 %d개" % (result.size()-2)]
	return result
