class_name ShopItemRules
extends RefCounted

# Never mutate the global catalog: legacy and new runs may be inspected together.
static func version(run: Dictionary) -> int:
	var value=run.get("item_rules_version",1)
	return int(value) if value is int or value is float else 0

static func effects(run: Dictionary, id: String) -> Dictionary:
	var original: Dictionary=ShopCatalog.item(id).effects
	if version(run)<2 or id!="pearl_staff": return original
	var result: Dictionary=original.duplicate(true)
	result.growth={"event":"gem_perfect","metric":"one","value":1}
	result.stack_value=25
	return result

static func amplifier(run: Dictionary) -> bool:
	return version(run)>=2 and run.inventory.has("twin_crossbow") and ShopEffects.condition(run,"twin_crossbow").active

static func synergy(run: Dictionary, id: String) -> Dictionary:
	var rule: Dictionary=effects(run,id).get("add",{})
	var base: int=0 if rule.is_empty() else ShopEffects.metric(run,rule,id)*int(rule.value)
	# Exact integer coefficients: 160 -> 192, 250 -> 300. Only the arrow addend.
	var boost: int=base/5 if id in ["training_bow","thunder_bow"] and amplifier(run) else 0
	return {"base":base,"boost":boost,"total":base+boost}

static func description(run: Dictionary, id: String) -> String:
	var text: String=ShopCatalog.item(id).description
	if version(run)>=2:
		if id=="twin_crossbow": text+="\n원거리 4종이면 훈련활·천둥활의 화살 보유 가산 +20%. 쇠뇌 중복은 증폭하지 않아요."
		if id=="pearl_staff": text+="\n보석 취향 적중 판매마다 공유 중첩 +1, 중첩당 기본가 +25G. 여러 개 보유해도 거래당 한 번."
	if ShopNeeds.version(run)>=2: text=text.replace("취향 적중","요청 일치")
	return text

static func event_name(event: String) -> String:
	return {"customer_start":"손님마다","perfect":"취향 적중마다","gem_perfect":"보석 적중마다"}.get(event,"이벤트마다")

const NEW_ITEMS=["regulars_sword","salvage_crossbow","merchant_ledger"]
const NEW_INITIAL=["start_regulars","start_salvage","start_merchant"]

static func eligible(run: Dictionary, id: Variant) -> bool:
	return id is String and ShopCatalog.items.has(id) and (version(run)>=3 or id not in NEW_ITEMS)

static func pool(run: Dictionary) -> Array:
	# Retain catalog insertion order: changing it changes old seeded draws.
	return ShopCatalog.items.keys().filter(func(id: String): return eligible(run,id))

static func initial_offers(run: Dictionary, rng: RandomNumberGenerator) -> Array:
	var legacy: Array=[]
	for support in ShopCatalog.supports.initial:
		if support.id not in NEW_INITIAL: legacy.append(support.id)
	if version(run)<3: return ShopOffers.sample_unique(legacy,3,rng)
	var result: Array=ShopOffers.sample_unique(legacy,1,rng)
	result.append_array(ShopOffers.sample_unique(NEW_INITIAL,1,rng))
	var remaining: Array=legacy+NEW_INITIAL
	for id in result: remaining.erase(id)
	result.append_array(ShopOffers.sample_unique(remaining,1,rng))
	return result
