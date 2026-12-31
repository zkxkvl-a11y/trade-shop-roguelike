class_name ShopFeaturedDisplay
extends RefCounted

const COST=80
static func state(day: int = 0) -> Dictionary:
	return {"day":day,"left":1 if day>=2 else 0,"item":"","index":-1}

static func error(run: Dictionary,id: String = "") -> String:
	if not ShopBusiness.enabled(run): return "새 게임부터 이용할 수 있어요."
	if int(run.day)<2: return "2일차부터 이용할 수 있어요."
	if run.phase!="SELL": return "판매 단계에서 이용할 수 있어요."
	if int(run.business_display.left)<=0: return "오늘의 진열은 이미 사용했어요."
	if run.inventory.size()<=run.sale_offers.size(): return "모든 보유품이 진열 중"
	if int(run.cash)<COST: return "진열비 80G가 필요해요."
	if not id.is_empty():
		if not run.inventory.has(id): return "보유 상품을 골라 주세요."
		if id in run.sale_offers: return "이미 진열 중인 상품이에요."
	return ""

static func apply(run: Dictionary,id: String) -> void:
	run.cash-=COST
	run.business_stats.display_spent+=COST
	run.business_display={"day":int(run.day),"left":0,"item":id,"index":int(run.customer_index)}
	run.business_display_log.append({"day":int(run.day),"index":int(run.customer_index),"item":id,"seq":int(run.action_seq)+1})
	run.sale_offers=overlay(run,run.sale_offers)

# Always sample the original three first. This post-processing has no RNG.
static func overlay(run: Dictionary,drawn: Array) -> Array:
	if not ShopBusiness.enabled(run): return drawn
	var id: String=run.business_display.item
	if id.is_empty(): return drawn
	var result: Array=[]
	for other in drawn:
		if other!=id and result.size()<2: result.append(other)
	result.append(id)
	return result

static func release(run: Dictionary) -> void:
	if not ShopBusiness.enabled(run): return
	run.business_display.item="";run.business_display.index=-1
