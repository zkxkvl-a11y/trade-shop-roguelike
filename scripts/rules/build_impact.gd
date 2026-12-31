class_name ShopBuildImpact
extends RefCounted

const NEUTRAL={"subtype":"none","like":"none","dislike":"none"}

static func remaining(run: Dictionary) -> int:
	return (int(ShopCatalog.balance.days)-int(run.day))*int(ShopCatalog.balance.customers_per_day)+int(ShopCatalog.balance.customers_per_day)-1-int(run.customer_index)

static func compare(before: Dictionary, after: Dictionary, final_purchase: bool = false) -> Array:
	# Reuse actual ownership/support rules, without computing any customer sale price.
	var rows: Array=ShopPreview.compare(before,after,NEUTRAL,final_purchase,false)
	if not final_purchase:
		var ids: Array=before.inventory.keys();ids.sort()
		for id in ids:
			if not after.inventory.has(id): continue
			var old: Dictionary=ShopItemRules.synergy(before,id)
			var next: Dictionary=ShopItemRules.synergy(after,id)
			if old.total!=next.total:
				rows.append(ShopPreview.entry("addend",id,"%s · 보유 가산 %d→%dG" % [ShopCatalog.item(id).name,old.total,next.total],next.total-old.total,20))
			var a: Dictionary=ShopEffects.condition(before,id)
			var b: Dictionary=ShopEffects.condition(after,id)
			if not a.is_empty() and a.count!=b.count and a.active==b.active:
				rows.append(ShopPreview.entry("progress",id,"%s · %s %d→%d/%d" % [ShopCatalog.item(id).name,ShopInsights.metric_name(b.rule),a.count,b.count,b.required],b.count-a.count,35))
	rows.sort_custom(func(a: Dictionary,b: Dictionary):
		if a.priority!=b.priority: return a.priority<b.priority
		if absi(a.delta)!=absi(b.delta): return absi(a.delta)>absi(b.delta)
		return str(a.id)+str(a.kind)<str(b.id)+str(b.kind))
	return rows

static func buy(run: Dictionary, id: String, replacement: String = "") -> Dictionary:
	var cost: int=ShopPrices.buy(run,id)
	var full: bool=ShopRunState.total(run)>=ShopRunState.capacity(run)
	var result: Dictionary={"cost":cost,"cash_after":int(run.cash)-cost,"needs_replacement":full and replacement.is_empty(),"final":remaining(run)==0,"remaining":remaining(run),"entries":[],"quantity_before":int(run.inventory.get(id,0)),"quantity_after":int(run.inventory.get(id,0))+1,"capacity_after":ShopRunState.total(run)+(0 if full else 1)}
	if result.needs_replacement: return result
	if not replacement.is_empty() and (not full or not ShopRunState.removable(run,replacement)): return result
	var after: Dictionary=run.duplicate(true);after.cash-=cost
	if not replacement.is_empty(): ShopRunState.remove_copy(after,replacement)
	ShopRunState.add_copy(after,id)
	ShopItemGrowth.purchase(run,after,cost,replacement)
	result.quantity_after=int(after.inventory.get(id,0))
	result.entries=compare(run,after,result.final)
	if not run.inventory.has(id) and not result.final:
		result.entries.append(ShopPreview.entry("new",id,"새 판매품 · "+ShopCatalog.item(id).name,0,55))
	return result

static func sale_risks(run: Dictionary, id: String) -> Array:
	if not ShopCatalog.item(id).consumable: return []
	var after: Dictionary=run.duplicate(true);ShopRunState.remove_copy(after,id)
	return compare(run,after).filter(func(row: Dictionary): return int(row.delta)<0)
