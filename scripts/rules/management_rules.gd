class_name ShopManagement
extends RefCounted

const ORDER_FEES = [0,200,300,450,650]
const CLEAR_FEE = 100

static func state(day: int) -> Dictionary:
	return {"day":day,"orders_left":0 if day==1 else 1,"clears_left":0 if day==1 else 1,"offer_mode":"normal","offer_family":""}

static func stats() -> Dictionary:
	return {"order_spent":0,"order_count":0,"clear_spent":0,"clear_count":0}

static func order_fee(run: Dictionary) -> int:
	return ORDER_FEES[clampi(int(run.day)-1,0,4)]

static func unavailable(run: Dictionary, operation: String) -> String:
	if int(run.day)==1: return "2일차부터 이용할 수 있어요."
	if run.phase!="BUY": return "매입 단계에서 이용할 수 있어요."
	if int(run.day)==5 and int(run.customer_index)==9: return "마지막 손님 · 이후 영업이 없어요."
	var management: Dictionary=run.get("management",{})
	if int(management.get("day",0))!=int(run.day): return "관리 상태를 다시 확인해 주세요."
	var key: String="orders_left" if operation=="order" else "clears_left"
	if int(management.get(key,0))<=0: return "오늘은 이미 이용했어요."
	var cost: int=order_fee(run) if operation=="order" else CLEAR_FEE
	if int(run.cash)<cost: return "수수료 %dG가 필요해요." % cost
	return ""

static func order_error(run: Dictionary, family: String) -> String:
	var error: String=unavailable(run,"order")
	if not error.is_empty(): return error
	if not ShopCatalog.FAMILIES.has(family): return "계열을 골라 주세요."
	if run.condition.id=="shortage" and run.condition.get("family","")==family: return "오늘은 이 계열이 품귀예요."
	if ShopOffers.ordered_pool(run,family).is_empty(): return "상한·등급 조건에 맞는 매물이 없어요."
	return ""

static func clear_error(run: Dictionary, id: String) -> String:
	var error: String=unavailable(run,"clear")
	if not error.is_empty(): return error
	if not run.inventory.has(id): return "보유 상품을 골라 주세요."
	if not ShopRunState.removable(run,id): return "마지막 반복 판매 상품은 남겨야 해요."
	return ""

static func preview(run: Dictionary, _customer: Dictionary, id: String = "") -> Dictionary:
	var after: Dictionary=run.duplicate(true)
	var cost: int=order_fee(run) if id.is_empty() else CLEAR_FEE
	after.cash-=cost
	if not id.is_empty() and run.inventory.has(id): ShopRunState.remove_copy(after,id)
	return {"cost":cost,"cash_after":after.cash,"entries":ShopBuildImpact.compare(run,after,ShopBuildImpact.remaining(run)==0),"total_before":ShopRunState.total(run),"total_after":ShopRunState.total(after),"types_before":run.inventory.size(),"types_after":after.inventory.size(),"quantity_before":int(run.inventory.get(id,0)),"quantity_after":int(after.inventory.get(id,0))}

static func inclusion(types: int) -> String:
	return "%d/%d" % [mini(3,types),types]

static func normal_mode(run: Dictionary) -> void:
	run.management.offer_mode="normal"; run.management.offer_family=""

static func record(run: Dictionary, operation: String, cost: int) -> void:
	run.stats.services+=cost
	run.service_stats[operation+"_spent"]+=cost
	run.service_stats[operation+"_count"]+=1

static func day_stats(run: Dictionary) -> Dictionary:
	var result: Dictionary={}
	for key in stats(): result[key]=int(run.service_stats[key])-int(run.day_service_baseline[key])
	return result
