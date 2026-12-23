class_name ShopItemRules
extends RefCounted

# Never mutate the global catalog: legacy and new runs may be inspected together.
static func version(run: Dictionary) -> int:
	return int(run.get("item_rules_version",1))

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
