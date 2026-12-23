class_name ShopEffects
extends RefCounted

static func metric(run: Dictionary, rule: Dictionary, self_id: String = "") -> int:
	var key: String = str(rule.get("key", ""))
	match str(rule.get("metric", "one")):
		"one": return 1
		"self": return int(run.inventory.get(self_id, 0))
		"day": return int(run.day)
		"cash_groups": return mini(int(run.cash) / int(rule.group), int(rule.get("cap", 100000)))
		"all_distinct": return run.inventory.size()
		"families":
			var families: Dictionary = {}
			for id in run.inventory: families[ShopCatalog.item(id).family] = true
			return families.size()
	var count: int = 0
	for id in run.inventory:
		var item: Dictionary = ShopCatalog.item(id)
		match str(rule.metric):
			"family", "family_groups":
				if item.family == key: count += int(run.inventory[id])
			"distinct":
				if item.family == key: count += 1
			"subtype":
				if item.subtype == key: count += int(run.inventory[id])
	if str(rule.metric) == "family_groups": count = count / int(rule.group)
	return count

static func trigger(run: Dictionary, event: String) -> void:
	for id in run.inventory:
		var rule: Dictionary = ShopItemRules.effects(run,id).get("growth", {})
		if rule.get("event", "") == event:
			var amount: int = growth_rate(run,id)
			run.stacks[id] = int(run.stacks.get(id, 0)) + amount

	if event=="perfect":
		for id in run.inventory:
			var extra: int=ShopSupportRules.copy_growth(run,id)
			if extra: run.stacks[id]=int(run.stacks.get(id,0))+extra

static func growth_rate(run: Dictionary, id: String) -> int:
	if not run.inventory.has(id): return 0
	var rule: Dictionary = ShopItemRules.effects(run,id).get("growth",{})
	if rule.is_empty(): return 0
	var amount: int = metric(run,rule,id)*int(rule.get("value",1))
	if rule.event == "customer_start" and "growth" in run.supports and ShopCatalog.item(id).family == "magic": amount += 1
	return amount

static func condition(run: Dictionary, id: String) -> Dictionary:
	var rule: Dictionary = ShopItemRules.effects(run,id).get("mult",{})
	if rule.is_empty(): return {}
	var count: int = metric(run,rule,id)
	return {"count":count,"required":int(rule.min),"active":count>=int(rule.min),"percent":int(rule.percent),"rule":rule}

static func day_cash(run: Dictionary) -> int:
	var amount: int = (350 if "day_bonus" in run.supports else 0)+ShopSupportRules.safe_cash(run)
	for id in run.inventory:
		amount += int(ShopItemRules.effects(run,id).get("day_cash", 0)) * int(run.inventory[id])
	return amount

static func purchase_discount(run: Dictionary, family: String) -> int:
	var amount: int = 0
	for id in run.inventory:
		var rule: Dictionary = ShopItemRules.effects(run,id).get("discount", {})
		if rule.get("family", "") in ["all", family]: amount += int(rule.get("value", 0)) * int(run.inventory[id])
	return amount

static func sale_trigger(run: Dictionary, sold_id: String, perfect: bool) -> void:
	if not perfect: return
	trigger(run,"perfect")
	if ShopCatalog.item(sold_id).family=="gem": trigger(run,"gem_perfect")
