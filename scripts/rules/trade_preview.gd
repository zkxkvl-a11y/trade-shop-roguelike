class_name ShopPreview
extends RefCounted

# All comparisons use a frozen current customer. No RNG or event triggers.
static func buy(run: Dictionary, id: String, customer: Dictionary, replacement: String = "") -> Dictionary:
	var cost: int = ShopPrices.buy(run,id)
	var full: bool = ShopRunState.total(run)>=ShopRunState.capacity(run)
	var result: Dictionary = {"cost":cost,"cash_after":int(run.cash)-cost,"needs_replacement":full and replacement.is_empty(),"final":int(run.day)==5 and int(run.customer_index)==9,"entries":[],"new_price":0,"buy_prices":[],"quantity_before":int(run.inventory.get(id,0)),"quantity_after":int(run.inventory.get(id,0))+1,"capacity_after":ShopRunState.total(run)+(0 if full else 1)}
	if result.needs_replacement: return result
	if not replacement.is_empty() and (not full or not ShopRunState.removable(run,replacement)): return result
	var after: Dictionary = run.duplicate(true)
	after.cash -= cost
	if not replacement.is_empty(): ShopRunState.remove_copy(after,replacement)
	ShopRunState.add_copy(after,id)
	ShopItemGrowth.purchase(run,after,cost,replacement)
	result.entries = compare(run,after,customer,bool(result.final))
	result.new_price = ShopPrices.sale(after,id,customer).total
	if not result.final:
		var candidates: Array=run.buy_offers.duplicate(); candidates.sort()
		for offered in candidates:
			if int(after.inventory.get(offered,0))>=3: continue
			var old_cost: int=ShopPrices.buy(run,offered)
			var next_cost: int=ShopPrices.buy(after,offered)
			if old_cost!=next_cost: result.buy_prices.append({"id":offered,"before":old_cost,"after":next_cost})
	if not run.inventory.has(id) and not result.final:
		result.entries.append(entry("new",id,"새 상품 · 환산 %dG" % result.new_price,0,55))
	return result

static func entry(kind: String, id: String, text: String, delta: int = 0, priority: int = 30) -> Dictionary:
	return {"kind":kind,"id":id,"text":text,"delta":delta,"priority":priority}

static func compare(before: Dictionary, after: Dictionary, customer: Dictionary, final_purchase: bool = false, include_prices: bool = true) -> Array:
	var rows: Array = []
	var ids: Array = before.inventory.keys()
	for id in after.inventory:
		if not id in ids: ids.append(id)
	ids.sort()
	for id in ids:
		var item: Dictionary = ShopCatalog.item(id)
		var had: bool = before.inventory.has(id)
		var has_now: bool = after.inventory.has(id)
		if had and not has_now:
			rows.append(entry("loss",id,"%s 마지막 1개 소멸" % item.name,-1,0))
			if int(before.stacks.get(id,0))>0: rows.append(entry("stack_loss",id,"공유 중첩 %d 소멸" % before.stacks[id],-int(before.stacks[id]),1))
			if id==ShopItemGrowth.LEDGER and ShopItemGrowth.remainder(before)>0: rows.append(entry("runtime_loss",id,"행상 장부 누적 매입액 %dG 소멸" % ShopItemGrowth.remainder(before),-ShopItemGrowth.remainder(before),2))
		if had and has_now:
			rows.append_array(ShopItemGrowth.change_rows(before,after,id,final_purchase))
		if final_purchase: continue
		var old_condition: Dictionary = ShopEffects.condition(before,id) if had else {}
		var new_condition: Dictionary = ShopEffects.condition(after,id) if has_now else {}
		var was_active: bool = bool(old_condition.get("active",false))
		var is_active: bool = bool(new_condition.get("active",false))
		if was_active != is_active:
			rows.append(entry("condition",id,"%s 조건 %s" % [item.name,"달성 ×"+ShopPrices.ratio_text(new_condition.percent) if is_active else "해제"],1 if is_active else -1,10))
		if had and has_now and include_prices:
			var old_price: int = ShopPrices.sale(before,id,customer).total
			var new_price: int = ShopPrices.sale(after,id,customer).total
			if old_price != new_price:
				var change: Dictionary = entry("price",id,"%s %s%dG" % [item.name,"+" if new_price>old_price else "",new_price-old_price],new_price-old_price,20)
				change.before=old_price; change.after=new_price; rows.append(change)
		var old_rate: int = ShopEffects.growth_rate(before,id)
		var new_rate: int = ShopEffects.growth_rate(after,id)
		if old_rate != new_rate:
			var event: String = str(ShopItemRules.effects(after if has_now else before,id).growth.event)
			rows.append(entry("growth",id,"%s · %s %d→%d" % [item.name,ShopItemRules.event_name(event),old_rate,new_rate],new_rate-old_rate,30))
	if not final_purchase:
		for id in ids:
			var old_copy: int=ShopSupportRules.copy_growth(before,id)
			var new_copy: int=ShopSupportRules.copy_growth(after,id)
			if old_copy!=new_copy: rows.append(entry("support_condition",id,"필사 장부 · %s 적중 성장 %d→%d" % [ShopCatalog.item(id).name,old_copy,new_copy],new_copy-old_copy,12))
		for support in ["stock_bundle","gem_display","variety_sign"]:
			for id in ids:
				var old_amount: int=0
				var new_amount: int=0
				if before.inventory.has(id):
					for row in ShopSupportRules.sale_extras(before,id).rows:
						if row.id==support: old_amount=row.amount
				if after.inventory.has(id):
					for row in ShopSupportRules.sale_extras(after,id).rows:
						if row.id==support: new_amount=row.amount
				if old_amount!=new_amount: rows.append(entry("support_condition",id,"%s · %s +%d→+%dG" % [ShopCatalog.support(support).name,ShopCatalog.item(id).name,old_amount,new_amount],new_amount-old_amount,12))
	var safe_before: int=ShopSupportRules.safe_cash(before)
	var safe_after: int=ShopSupportRules.safe_cash(after)
	if safe_before!=safe_after: rows.append(entry("safe_cash","","금고 · 현재 현금 가정 마감 %d→%dG" % [safe_before,safe_after],safe_after-safe_before,24))
	var day_before: int = ShopEffects.day_cash(before)
	var day_after: int = ShopEffects.day_cash(after)
	if day_before != day_after:
		rows.append(entry("day_cash","","마감 지급 %d→%dG" % [day_before,day_after],day_after-day_before,25 if final_purchase else 40))
	if not final_purchase:
		for family in ShopCatalog.FAMILIES:
			var old_discount: int = ShopEffects.purchase_discount(before,family)
			var new_discount: int = ShopEffects.purchase_discount(after,family)
			if old_discount != new_discount:
				rows.append(entry("discount",family,"%s 정액 할인 %d→%dG" % [ShopCatalog.FAMILIES[family],old_discount,new_discount],new_discount-old_discount,45))
	rows.sort_custom(func(a: Dictionary,b: Dictionary):
		if int(a.priority)!=int(b.priority): return int(a.priority)<int(b.priority)
		if absi(int(a.delta))!=absi(int(b.delta)): return absi(int(a.delta))>absi(int(b.delta))
		return str(a.id)+str(a.kind)<str(b.id)+str(b.kind))
	return rows

static func sale_risks(run: Dictionary, id: String, customer: Dictionary) -> Array:
	if not ShopCatalog.item(id).consumable: return []
	var after: Dictionary=run.duplicate(true)
	ShopRunState.remove_copy(after,id)
	return compare(run,after,customer).filter(func(row: Dictionary): return int(row.delta)<0)

static func summary(rows: Array, maximum: int = 2) -> Array:
	var chosen: Array=[]
	var negative: Array=rows.filter(func(row: Dictionary): return int(row.delta)<0)
	if not negative.is_empty() and maximum>0: chosen.append(negative[0])
	for row in rows:
		if chosen.size()>=maximum: break
		if not row in chosen: chosen.append(row)
	var result: Array=[]
	for row in chosen: result.append(("불리한 변화 · " if int(row.delta)<0 else "")+str(row.get("compact",row.text)))
	if rows.size()>chosen.size() and not result.is_empty(): result[-1]+=" · 외 %d개" % (rows.size()-chosen.size())
	return result

static func sale_growth(run: Dictionary, id: String, customer: Dictionary) -> Array:
	var after: Dictionary=run.duplicate(true)
	ShopEffects.sale_trigger(after,id,ShopPrices.sale(run,id,customer).perfect)
	ShopItemGrowth.sale(after,id)
	var rows: Array=[]
	var ids: Array=after.stacks.keys();ids.sort()
	for target in ids:
		var before_count: int=int(run.stacks.get(target,0))
		var next_count: int=int(after.stacks[target])
		if next_count>before_count: rows.append({"id":target,"before":before_count,"after":next_count,"text":"%s 중첩 %d→%d" % [ShopCatalog.item(target).name,before_count,next_count]})
	return rows
