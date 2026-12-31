class_name ShopBuildGoals
extends RefCounted

# Read-only goals: acquisition, inventory thresholds, then continuing growth.
static func inspect(run: Dictionary, id: String) -> Dictionary:
	if not ShopCatalog.items.has(id): return {}
	var owned: bool=run.inventory.has(id)
	var effect: Dictionary=ShopItemRules.effects(run,id)
	var condition: Dictionary=ShopEffects.condition(run,id)
	var lines: Array=ShopItemGrowth.lines(run,id)
	var pending: bool=not condition.is_empty() and not condition.active
	if not condition.is_empty():
		lines.append("%s %d/%d · %s" % [ShopInsights.metric_name(condition.rule),condition.count,condition.required,"가동" if owned and condition.active else "조건 모으기"])
		if pending and condition.rule.metric in ["distinct","all_distinct"]:
			lines.append("새 종류 %d종 필요 · 같은 상품 추가는 종류 유지" % (condition.required-condition.count))
		elif pending and condition.rule.metric=="families": lines.append("새 계열 %d개 필요" % (condition.required-condition.count))
	var addition: Dictionary=effect.get("add",{})
	if not addition.is_empty():
		var display_rule: Dictionary=addition.duplicate()
		if display_rule.metric=="family_groups": display_rule.metric="family"
		lines.append("%s %d · 보유 가산 +%dG" % [ShopInsights.metric_name(display_rule),ShopEffects.metric(run,display_rule,id),ShopItemRules.synergy(run,id).total])
		if addition.metric=="family_groups":
			var raw: Dictionary=addition.duplicate();raw.metric="family"
			lines.append("다음 묶음까지 %d개" % (int(addition.group)-ShopEffects.metric(run,raw,id)%int(addition.group)))
	if effect.has("growth"):
		lines.append("%d중첩 · %s +%d" % [int(run.stacks.get(id,0)),ShopItemRules.event_name(effect.growth.event),ShopEffects.growth_rate(run,id)])
	if effect.has("discount"): lines.append("보유 %d개 · 정액 할인 %dG/개" % [int(run.inventory.get(id,0)),effect.discount.value])
	if effect.has("day_cash"): lines.append("보유 유지 시 마감 +%dG" % (int(run.inventory.get(id,0))*int(effect.day_cash)))
	var family: String=ShopCatalog.item(id).family
	if ShopSupportRules.enabled(run,"variety_sign"):
		var cfg: Dictionary=ShopSupportRules.config("variety_sign")
		lines.append("종합상점 간판 · 계열 %d/%d · 종류 %d/%d" % [ShopSupportRules.families(run),cfg.families,ShopSupportRules.distinct(run),cfg.types])
	if family=="gem" and ShopSupportRules.enabled(run,"gem_display"):
		var cfg: Dictionary=ShopSupportRules.config("gem_display")
		lines.append("보석 세공대 · %d종 · %d/%d종에서 강화" % [ShopSupportRules.distinct(run,"gem"),cfg.low_types,cfg.high_types])
	if family=="melee" and ShopSupportRules.enabled(run,"stock_bundle"):
		lines.append("묶음 진열대 · 같은 상품 %d개 · 2/3개에서 강화" % int(run.inventory.get(id,0)))
	if ShopSupportRules.copy_growth(run,id)>0: lines.append("필사 장부 · 요청 일치 뒤 +%d중첩" % ShopSupportRules.copy_growth(run,id))
	if lines.is_empty(): lines.append(ShopItemRules.description(run,id).split("\n")[0])
	var state: String="먼저 확보" if not owned else "조건 모으기" if pending else "조합 가동 · 계속 강화"
	if owned and id in ShopItemRules.NEW_ITEMS and int(run.stacks.get(id,0))>=ShopItemGrowth.cap(id): state="최대 성장"
	var text: String=ShopCatalog.item(id).name+" · "+(lines[0] if owned else "먼저 상품 확보")
	return {"id":id,"owned":owned,"done":owned and not pending,"state":state,"text":text,"lines":lines}

static func progress(before: Dictionary, after: Dictionary, target: String) -> String:
	if not before.inventory.has(target) and after.inventory.has(target): return ShopCatalog.item(target).name+" · 목표 상품 확보"
	if not after.inventory.has(target): return ""
	var e: Dictionary=ShopItemRules.effects(after,target)
	var c1: Dictionary=ShopEffects.condition(before,target)
	var c2: Dictionary=ShopEffects.condition(after,target)
	if not c2.is_empty() and c2.rule.metric not in ["day","cash_groups"] and c2.count>c1.count and not c1.active:
		return "%s · %d→%d/%d%s" % [ShopInsights.metric_name(c2.rule),c1.count,c2.count,c2.required," · 조건 완성" if c2.active else ""]
	var a: int=ShopItemRules.synergy(before,target).total
	var b: int=ShopItemRules.synergy(after,target).total
	if b>a: return "%s · 보유 가산 %d→%dG" % [ShopCatalog.item(target).name,a,b]
	if e.has("add") and e.add.metric=="family_groups":
		var raw: Dictionary=e.add.duplicate();raw.metric="family"
		var old: int=ShopEffects.metric(before,raw,target);var next: int=ShopEffects.metric(after,raw,target)
		if next>old: return "다음 묶음까지 %d개" % (int(e.add.group)-next%int(e.add.group))
	var old_rate: int=ShopEffects.growth_rate(before,target);var next_rate: int=ShopEffects.growth_rate(after,target)
	if next_rate>old_rate: return "%s · 성장 %d→%d" % [ShopCatalog.item(target).name,old_rate,next_rate]
	var old_extra: int=ShopSupportRules.sale_extras(before,target).amount
	var next_extra: int=ShopSupportRules.sale_extras(after,target).amount
	if next_extra>old_extra: return "%s · 지원 고정 추가금 %d→%dG" % [ShopCatalog.item(target).name,old_extra,next_extra]
	if e.has("discount") and int(after.inventory.get(target,0))>int(before.inventory.get(target,0)): return "목표 상품 수량 증가 · 정액 할인 강화"
	if e.has("day_cash") and int(after.inventory.get(target,0))>int(before.inventory.get(target,0)): return "목표 상품 수량 증가 · 마감 수입 강화"
	if target=="twin_crossbow" and not ShopItemRules.amplifier(before) and ShopItemRules.amplifier(after): return "화살 가산 +20% 연결 가동"
	return ""

static func candidate(run: Dictionary, id: String, replacement: String = "") -> String:
	var target: String=str(run.get("goal_item",""))
	if not ShopCatalog.items.has(target) or not ShopCatalog.items.has(id): return ""
	if ShopBuildImpact.remaining(run)==0: return ""
	var full: bool=ShopRunState.total(run)>=ShopRunState.capacity(run)
	if full and replacement.is_empty(): return "교체품 선택 후 목표 변화 확인"
	if not replacement.is_empty() and (not full or not ShopRunState.removable(run,replacement)): return ""
	if int(run.inventory.get(id,0))>=3: return ""
	var after: Dictionary=run.duplicate(true)
	after.cash-=ShopPrices.buy(run,id)
	if not replacement.is_empty(): ShopRunState.remove_copy(after,replacement)
	ShopRunState.add_copy(after,id)
	if target=="salvage_crossbow" and after.inventory.has(target) and ShopCatalog.item(id).consumable:
		return "소모품을 판매하면 회수 쇠뇌 +1 · 매입 즉시 성장 없음"
	return progress(run,after,target)

static func availability(run: Dictionary, id: String) -> String:
	var item: Dictionary=ShopCatalog.item(id)
	if not ShopItemRules.eligible(run,id): return "이 판은 기존 상품 풀 · 새 게임에서 등장"
	if int(run.inventory.get(id,0))>=3: return "보유 상한 · 구매 풀 제외"
	if run.condition.id=="shortage" and run.condition.get("family","")==item.family: return "오늘 품귀 · 구매 풀 제외"
	if int(ShopCatalog.balance.rarity_weights[int(run.day)-1][int(item.rarity)])==0: return "오늘 등급 제한 · 구매 풀 제외"
	return "오늘 매입 풀에 포함 · 출현 보장 아님"
