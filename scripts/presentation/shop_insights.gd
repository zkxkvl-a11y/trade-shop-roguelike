class_name ShopInsights
extends RefCounted

static func metric_name(rule: Dictionary) -> String:
	var key: String=str(rule.get("key",""))
	match str(rule.metric):
		"family","family_groups": return str(ShopCatalog.FAMILIES.get(key,"상품"))+" 개수"
		"distinct": return str(ShopCatalog.FAMILIES.get(key,"상품"))+" 종류"
		"subtype": return str(ShopCatalog.SUBTYPES.get(key,"상품"))+" 개수"
		"families": return "보유 계열"
		"day": return "일차"
		"self": return "같은 상품"
		"all_distinct": return "전체 종류"
		"cash_groups": return "현금 구간"
	return "보유 조건"

static func short_effect(run: Dictionary,id: String) -> String:
	var effect: Dictionary=ShopCatalog.item(id).effects
	var condition: Dictionary=ShopEffects.condition(run,id)
	if not condition.is_empty():
		return "%s %d/%d · ×%s %s" % [metric_name(condition.rule).replace(" 종류","종").replace(" 개수",""),condition.count,condition.required,ShopPrices.ratio_text(condition.percent),"활성" if condition.active else "대기"]
	if effect.has("growth"):
		return "축적 %d · 기본가 +%dG" % [int(run.stacks.get(id,0)),int(run.stacks.get(id,0))*int(effect.stack_value)]
	if effect.has("add"):
		return "%s %d · 기본가 +%dG" % [metric_name(effect.add).replace(" 종류","종").replace(" 개수","개"),ShopEffects.metric(run,effect.add,id),ShopEffects.metric(run,effect.add,id)*int(effect.add.value)]
	if effect.has("discount"):
		return "%s 정액 할인 %dG/개" % ["전체" if effect.discount.family=="all" else ShopCatalog.FAMILIES[effect.discount.family],effect.discount.value]
	if effect.has("day_cash"): return "보유 중 마감 +%dG/개" % effect.day_cash
	if effect.has("next_bonus"): return "다음 판매 기본가 +%dG" % effect.next_bonus
	if effect.has("perfect_cash"): return "취향 적중 추가 +%dG" % effect.perfect_cash
	return "반복 판매 상품"

static func conditions(run: Dictionary) -> Array:
	var rows: Array=[]
	var ids: Array=run.inventory.keys(); ids.sort()
	for id in ids:
		var c: Dictionary=ShopEffects.condition(run,id)
		if not c.is_empty(): rows.append({"id":id,"active":c.active,"text":"%s · %s" % [ShopCatalog.item(id).name,short_effect(run,id)]})
	return rows

static func inventory_ids(run: Dictionary, customer: Dictionary, family: String, order: int) -> Array:
	var ids: Array=[]
	for id in run.inventory:
		if family.is_empty() or ShopCatalog.item(id).family==family: ids.append(id)
	ids.sort_custom(func(a: String,b: String):
		if order==1:
			var pa: int=ShopPrices.sale(run,a,customer).total; var pb: int=ShopPrices.sale(run,b,customer).total
			if pa!=pb: return pa>pb
		elif order==2 and run.inventory[a]!=run.inventory[b]: return run.inventory[a]>run.inventory[b]
		elif order==0 and ShopCatalog.item(a).family!=ShopCatalog.item(b).family: return ShopCatalog.item(a).family<ShopCatalog.item(b).family
		return a<b)
	return ids
