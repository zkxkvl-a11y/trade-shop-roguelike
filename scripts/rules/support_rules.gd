class_name ShopSupportRules
extends RefCounted

const LEGACY = ["perfect_bonus", "discount", "reroll", "capacity", "day_bonus", "growth"]
const NEW = ["stock_bundle", "perfect_copy", "consumable_wrap", "life_chain", "gem_display", "family_relay", "cash_safe", "variety_sign"]

static func config(id: String) -> Dictionary:
	return ShopCatalog.support(id).get("effect",{})

static func bundle_cash(run: Dictionary, id: String) -> int:
	if ShopCatalog.item(id).family!="melee": return 0
	var count: int=int(run.inventory.get(id,0))
	return int(config("stock_bundle").three_cash if count>=3 else config("stock_bundle").two_cash) if count>=2 else 0

static func gem_cash(run: Dictionary) -> int:
	var count: int=distinct(run,"gem")
	var rule: Dictionary=config("gem_display")
	return int(rule.high_cash if count>=int(rule.high_types) else rule.low_cash) if count>=int(rule.low_types) else 0

static func variety_cash(run: Dictionary) -> int:
	var rule: Dictionary=config("variety_sign")
	return int(rule.cash) if families(run)>=int(rule.families) and distinct(run)>=int(rule.types) else 0

static func runtime() -> Dictionary:
	return {"previous_family":"", "reserved_cash":0}

static func enabled(run: Dictionary, id: String) -> bool:
	return int(run.get("support_rules_version",1))==2 and id in run.supports

static func distinct(run: Dictionary, family: String = "") -> int:
	var count: int=0
	for id in run.inventory:
		if family.is_empty() or ShopCatalog.item(id).family==family: count+=1
	return count

static func families(run: Dictionary) -> int:
	var found: Dictionary={}
	for id in run.inventory: found[ShopCatalog.item(id).family]=true
	return found.size()

static func growth_target(id: String) -> bool:
	var item: Dictionary=ShopCatalog.item(id)
	return item.family=="magic" and item.effects.get("growth",{}).get("event","")=="customer_start"

static func copy_growth(run: Dictionary, id: String) -> int:
	return int(config("perfect_copy").stacks) if enabled(run,"perfect_copy") and run.inventory.has(id) and growth_target(id) else 0

static func previous(run: Dictionary) -> String:
	return str(run.get("support_runtime",{}).get("previous_family","")) if int(run.get("support_rules_version",1))==2 else ""

static func reserved(run: Dictionary) -> int:
	return int(run.get("support_runtime",{}).get("reserved_cash",0)) if enabled(run,"life_chain") else 0

static func future_reservation(run: Dictionary, id: String) -> int:
	var item: Dictionary=ShopCatalog.item(id)
	return int(config("life_chain").reservation) if enabled(run,"life_chain") and item.family=="life" and not item.consumable else 0

static func sale_extras(run: Dictionary, id: String) -> Dictionary:
	var item: Dictionary=ShopCatalog.item(id)
	var rows: Array=[]
	if enabled(run,"stock_bundle") and item.family=="melee":
		var amount: int=bundle_cash(run,id)
		if amount: rows.append({"id":"stock_bundle","amount":amount})
	if enabled(run,"consumable_wrap") and item.consumable: rows.append({"id":"consumable_wrap","amount":int(config("consumable_wrap").cash)})
	var gems: int=gem_cash(run)
	if enabled(run,"gem_display") and item.family=="gem" and gems>0:
		rows.append({"id":"gem_display","amount":gems})
	if enabled(run,"family_relay") and not previous(run).is_empty() and previous(run)!=item.family:
		rows.append({"id":"family_relay","amount":int(config("family_relay").cash)})
	if enabled(run,"variety_sign") and variety_cash(run)>0:
		rows.append({"id":"variety_sign","amount":variety_cash(run)})
	var amount: int=0
	for row in rows: amount+=int(row.amount)
	return {"amount":amount,"rows":rows,"reserved":reserved(run)}

static func safe_cash(run: Dictionary) -> int:
	@warning_ignore("integer_division")
	var groups: int=clampi(int(run.cash)/int(config("cash_safe").group),0,int(config("cash_safe").max_groups))
	return groups*int(config("cash_safe").per_group) if enabled(run,"cash_safe") else 0

# Used only for drafting the first slot, never for acquisition or price eligibility.
static func connected(run: Dictionary, id: String) -> bool:
	match id:
		"stock_bundle":
			for item_id in run.inventory:
				if ShopCatalog.item(item_id).family=="melee" and int(run.inventory[item_id])>=2: return true
		"perfect_copy":
			for item_id in run.inventory:
				if growth_target(item_id): return true
		"consumable_wrap":
			for item_id in run.inventory:
				if ShopCatalog.item(item_id).consumable: return true
		"life_chain":
			for item_id in run.inventory:
				var item: Dictionary=ShopCatalog.item(item_id)
				if item.family=="life" and not item.consumable: return true
		"gem_display": return distinct(run,"gem")>=2
		"family_relay": return families(run)>=3
		"cash_safe": return int(run.cash)>=2000
		"variety_sign": return families(run)>=4 and distinct(run)>=8
	return false

static func snapshot(run: Dictionary) -> Dictionary:
	return {"initial_support":run.initial_support,"supports":run.supports.duplicate()}
