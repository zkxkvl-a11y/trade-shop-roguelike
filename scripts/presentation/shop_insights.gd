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
	if id in ShopItemRules.NEW_ITEMS:
		var n: int=int(run.stacks.get(id,0))
		if n>=ShopItemGrowth.cap(id): return "최대 성장 · %d/%d중첩" % [n,ShopItemGrowth.cap(id)]
		var trigger: String={"regulars_sword":"검 판매 뒤 +1","salvage_crossbow":"소모품 판매 뒤 +1","merchant_ledger":"매입 300G마다 +1"}[id]
		return "%s · %d/%d중첩" % [trigger,n,ShopItemGrowth.cap(id)]
	var lines: Array=ShopSynergies.lines(run,id)
	return " · ".join(lines.slice(0,2)) if not lines.is_empty() else "반복 판매 상품"

static func conditions(run: Dictionary) -> Array:
	var rows: Array=[]
	var ids: Array=run.inventory.keys(); ids.sort()
	for id in ids:
		var c: Dictionary=ShopEffects.condition(run,id)
		if not c.is_empty(): rows.append({"id":id,"active":c.active,"text":"%s · %s" % [ShopCatalog.item(id).name,short_effect(run,id)]})
	return rows

static func inventory_ids(run: Dictionary, _customer: Dictionary, family: String, order: int) -> Array:
	var ids: Array=[]
	for id in run.inventory:
		if family.is_empty() or ShopCatalog.item(id).family==family: ids.append(id)
	ids.sort_custom(func(a: String,b: String):
		if order==1:
			var pa: int=int(ShopCatalog.item(a).rarity); var pb: int=int(ShopCatalog.item(b).rarity)
			if pa!=pb: return pa>pb
		elif order==2 and run.inventory[a]!=run.inventory[b]: return run.inventory[a]>run.inventory[b]
		elif order==0 and ShopCatalog.item(a).family!=ShopCatalog.item(b).family: return ShopCatalog.item(a).family<ShopCatalog.item(b).family
		return a<b)
	return ids
