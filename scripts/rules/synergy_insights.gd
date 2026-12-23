class_name ShopSynergies
extends RefCounted

const BUILDS = [
	{"name":"무기점","items":["knight_sword","guild_sword","crown_blade"],"hint":"방패와 근접 종류 · 할인과 미래 판매력"},
	{"name":"궁시점","items":["training_bow","twin_crossbow","thunder_bow"],"hint":"화살을 팔까, 활을 위해 남길까?"},
	{"name":"마법 연구점","items":["growth_staff","branch_wand","cosmic_staff"],"hint":"일찍 확보하고 남은 손님 동안 성장"},
	{"name":"보석 마법점","items":["tri_crystal","pearl_staff","moon_crystal"],"hint":"보석과 마법이 서로 강화하는 진열"},
	{"name":"생활 상회","items":["honey_bottle","violet_elixir","gold_potion"],"hint":"다음 판매 예약과 마감 수익"},
	{"name":"만물상","items":["rainbow_crystal","amber"],"hint":"5계열·여러 종류와 주력 중복 사이의 선택"}
]

static func lines(run: Dictionary, id: String) -> Array:
	var e: Dictionary=ShopItemRules.effects(run,id)
	var result: Array=[]
	var c: Dictionary=ShopEffects.condition(run,id)
	if not c.is_empty(): result.append("%s %d/%d · ×%s %s" % [ShopInsights.metric_name(c.rule),c.count,c.required,ShopPrices.ratio_text(c.percent),"활성" if c.active else "대기"])
	if e.has("add"):
		var a: Dictionary=ShopItemRules.synergy(run,id)
		result.append("%s %d · 기본가 +%dG" % [ShopInsights.metric_name(e.add),ShopEffects.metric(run,e.add,id),a.total])
		if a.boost: result.append("쌍날쇠뇌 증폭 +%dG 포함" % a.boost)
	if e.has("growth"):
		result.append("중첩 %d · 기본가 +%dG" % [int(run.stacks.get(id,0)),int(run.stacks.get(id,0))*int(e.stack_value)])
		result.append("%s +%d중첩" % [ShopItemRules.event_name(e.growth.event),ShopEffects.growth_rate(run,id)])
	if e.has("discount"): result.append("%s 매입 −%dG/개" % ["전체" if e.discount.family=="all" else ShopCatalog.FAMILIES[e.discount.family],e.discount.value])
	if e.has("day_cash"): result.append("보유 1개당 마감 +%dG" % e.day_cash)
	if e.has("perfect_cash"): result.append("취향 적중 고정 +%dG" % e.perfect_cash)
	if e.has("next_bonus"): result.append("다음 판매 기본가 +%dG 예약" % e.next_bonus)
	if id=="twin_crossbow" and ShopItemRules.version(run)>=2: result.append("활의 화살 가산 +20% · "+("활성" if ShopItemRules.amplifier(run) else "원거리 4종 필요"))
	return result

static func matches(rule: Dictionary, source: String, target: String) -> bool:
	var item: Dictionary=ShopCatalog.item(source)
	match str(rule.get("metric","")):
		"family","family_groups","distinct": return item.family==rule.key
		"subtype": return item.subtype==rule.key
		"families","all_distinct": return true
		"self": return source==target
	return false

static func influences(run: Dictionary, source: String, target: String) -> bool:
	if source==target: return false
	var e: Dictionary=ShopItemRules.effects(run,target)
	for key in ["add","mult","growth"]:
		if e.has(key) and matches(e[key],source,target): return true
	if e.get("growth",{}).get("event","")=="gem_perfect" and ShopCatalog.item(source).family=="gem": return true
	var discount: Dictionary=ShopItemRules.effects(run,source).get("discount",{})
	if discount.get("family","") in ["all",ShopCatalog.item(target).family]: return true
	return ShopItemRules.version(run)>=2 and source=="twin_crossbow" and target in ["training_bow","thunder_bow"]

static func related(run: Dictionary, id: String, incoming: bool, owned_only: bool = true) -> Array:
	var result: Array=[]
	var ids: Array=run.inventory.keys() if owned_only else ShopCatalog.items.keys();ids.sort()
	for other in ids:
		if influences(run,other if incoming else id,id if incoming else other): result.append(other)
	return result

static func goal(run: Dictionary) -> Dictionary:
	var id: String=str(run.get("goal_item",""))
	if not ShopCatalog.items.has(id): return {}
	var owned: bool=run.inventory.has(id)
	var c: Dictionary=ShopEffects.condition(run,id)
	var done: bool=owned and (c.is_empty() or c.active)
	var text: String="보유 달성" if done else "미보유 · 매물 찾기" if not owned else "%s %d/%d" % [ShopInsights.metric_name(c.rule),c.count,c.required]
	return {"id":id,"done":done,"text":ShopCatalog.item(id).name+" · "+text}

static func helps_goal(run: Dictionary, id: String) -> bool:
	var g: Dictionary=goal(run)
	if g.is_empty() or g.done: return false
	if id==g.id: return true
	var e: Dictionary=ShopItemRules.effects(run,g.id)
	var after: Dictionary=run.duplicate(true)
	ShopRunState.add_copy(after,id)
	for key in ["mult","add","growth"]:
		if e.has(key) and ShopEffects.metric(after,e[key],g.id)>ShopEffects.metric(run,e[key],g.id): return true
	return false

static func shelf(run: Dictionary) -> Array:
	var ids: Array=[]
	var g: Dictionary=goal(run)
	if not g.is_empty() and run.inventory.has(g.id): ids.append(g.id)
	for id in ShopLedger.top(run.get("ledger",ShopLedger.blank())):
		if run.inventory.has(id) and not id in ids: ids.append(id)
	for c in ShopInsights.conditions(run):
		if c.active and not c.id in ids: ids.append(c.id)
	var owned: Array=run.inventory.keys();owned.sort()
	for id in owned:
		if not id in ids: ids.append(id)
	return ids.slice(0,3)

static func snapshot(run: Dictionary) -> Dictionary:
	var active: Array=[]
	for c in ShopInsights.conditions(run):
		if c.active: active.append(c.id)
	return {"item_rules_version":ShopItemRules.version(run),"active":active,"amplifier":ShopItemRules.amplifier(run),"stacks":run.stacks.duplicate(true)}
