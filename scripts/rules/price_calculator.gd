class_name ShopPrices
extends RefCounted

static func rounded(numerator: int, denominator: int) -> int:
	@warning_ignore("integer_division")
	return (numerator + denominator / 2) / denominator

static func sale(run: Dictionary, id: String, customer: Dictionary) -> Dictionary:
	var item: Dictionary = ShopCatalog.item(id)
	var effect: Dictionary = ShopItemRules.effects(run,id)
	var base: int = int(item.sell)
	var additions: Dictionary=ShopItemRules.synergy(run,id)
	var synergy: int=int(additions.total)
	var growth: int = int(run.stacks.get(id, 0)) * int(effect.get("stack_value", 0))
	var next: int = int(run.get("next_bonus", 0))
	var numerator: int = base + synergy + growth + next
	var denominator: int = 1
	var reasons: Array = ["기본 %dG" % base]
	if additions.base: reasons.append("보유 조합 +%dG" % additions.base)
	if additions.boost: reasons.append("쌍날쇠뇌 · 화살 가산 증폭 +%dG" % additions.boost)
	if growth: reasons.append("누적 %d중첩 +%dG" % [int(run.stacks.get(id, 0)),growth])
	if next: reasons.append("이전 판매 예약 +%dG" % next)
	var mult: Dictionary = effect.get("mult", {})
	if not mult.is_empty() and ShopEffects.metric(run, mult, id) >= int(mult.min):
		numerator *= int(mult.percent); denominator *= 100
		reasons.append("상품 조건 ×%s" % ratio_text(int(mult.percent)))
	var taste: int = 100
	var taste_name: String = "보통"
	var perfect: bool = item.subtype == ShopNeeds.subtype(run,customer)
	if perfect:
		taste = 170 if run.condition.id == "precise" else 140
		taste_name = "취향 적중"
	elif item.family == customer.like:
		taste = 115; taste_name = "좋아함"
	elif item.family == customer.dislike:
		taste = 55; taste_name = "꺼려함"
	numerator *= taste; denominator *= 100
	reasons.append("%s ×%s" % [taste_name, ratio_text(taste)])
	if run.condition.id == "hype" and run.condition.get("family", "") == item.family:
		numerator *= 130; denominator *= 100
		reasons.append("오늘의 유행 ×1.3")
	var price: int = maxi(1, rounded(numerator, denominator))
	var bonus: int = 0
	if perfect:
		bonus = int(effect.get("perfect_cash", 0)) + (100 if "perfect_bonus" in run.supports else 0)
	var market_price: int=price
	var extras: Dictionary=ShopSupportRules.sale_extras(run,id)
	for row in extras.rows: reasons.append("%s +%dG" % [ShopCatalog.support(row.id).name,row.amount])
	if extras.reserved: reasons.append("이전 포장 예약 +%dG" % extras.reserved)
	price+=int(extras.amount)+int(extras.reserved)
	if bonus: reasons.append("적중 추가금 +%dG" % bonus)
	var result: Dictionary={"market_price":market_price,"support_cash":extras.amount,"support_rows":extras.rows,"reserved_cash":extras.reserved,"future_cash":ShopSupportRules.future_reservation(run,id),"price":price,"bonus":bonus,"total":price+bonus,"perfect":perfect,"taste":taste_name,"taste_percent":taste,"reasons":reasons,"synergy":synergy,"synergy_boost":additions.boost,"growth":growth,"future":int(effect.get("next_bonus",0)),"base":base,"reserved":next,"numerator":numerator,"denominator":denominator}
	result.merge(ShopNeeds.context(run,customer))
	result.effect_rows=ShopEffectEvidence.price_rows(run,id,result)
	return result

static func buy(run: Dictionary, id: String) -> int:
	var item: Dictionary = ShopCatalog.item(id)
	var numerator: int = int(item.buy) - ShopEffects.purchase_discount(run, item.family)
	var denominator: int = 1
	if "discount" in run.supports: numerator *= 85; denominator *= 100
	if run.condition.id == "inflation": numerator *= 120; denominator *= 100
	if run.condition.id == "life_sale" and item.family == "life": numerator *= 70; denominator *= 100
	return maxi(int(ShopCatalog.balance.buy_floor), rounded(numerator, denominator))

static func reroll(run: Dictionary) -> int:
	var price: int = int(ShopCatalog.balance.sale_reroll if run.phase == "SELL" else ShopCatalog.balance.buy_reroll)
	if run.phase == "SELL" and run.condition.id == "reroll_fee": price += 40
	if "reroll" in run.supports: price = rounded(price, 2)
	return price

static func ratio_text(percent: int) -> String:
	return ("%.2f" % (float(percent) / 100.0)).trim_suffix("0").trim_suffix(".")

static func buy_changes(run: Dictionary, id: String, customer: Dictionary, replacement: String = "") -> Array:
	var after: Dictionary = run.duplicate(true)
	after.cash -= buy(run, id)
	if not replacement.is_empty(): ShopRunState.remove_copy(after, replacement)
	ShopRunState.add_copy(after, id)
	ShopItemGrowth.purchase(run,after,buy(run,id),replacement)
	var changes: Array = []
	for owned in run.inventory:
		if not after.inventory.has(owned): continue
		var before_price: int = sale(run, owned, customer).total
		var after_price: int = sale(after, owned, customer).total
		if before_price != after_price: changes.append({"id":owned,"before":before_price,"after":after_price})
	return changes
