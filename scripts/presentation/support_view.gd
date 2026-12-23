class_name ShopSupportView
extends RefCounted

static func target_names(run: Dictionary, id: String, detailed: bool) -> String:
	var targets: Array=[]
	var ids: Array=run.inventory.keys();ids.sort()
	for item_id in ids:
		var item: Dictionary=ShopCatalog.item(item_id)
		var quantity: int=int(run.inventory[item_id])
		if (id=="stock_bundle" and item.family=="melee" and quantity>=2) or (id=="perfect_copy" and ShopSupportRules.growth_target(item_id)) or (id=="consumable_wrap" and item.consumable) or (id=="life_chain" and item.family=="life" and not item.consumable):
			var suffix: String=" ×%d" % quantity
			if id=="stock_bundle": suffix+=" · +%dG" % ShopSupportRules.bundle_cash(run,item_id)
			targets.append(item.name+suffix)
	if targets.is_empty(): return "대상 상품 없음 · 매입 후 적용"
	if detailed: return "\n".join(targets)
	return targets[0]+(" 외 %d종" % (targets.size()-1) if targets.size()>1 else "")

static func status(run: Dictionary, id: String, detailed: bool = false) -> String:
	if id in ["stock_bundle","perfect_copy","consumable_wrap","life_chain"]: return target_names(run,id,detailed)
	match id:
		"gem_display":
			var count: int=ShopSupportRules.distinct(run,"gem")
			return "보석 %d종 · 판매 +%dG" % [count,ShopSupportRules.gem_cash(run)] if ShopSupportRules.gem_cash(run)>0 else "보석 %d/3종 · %d종 더 필요" % [count,3-count]
		"family_relay":
			var previous: String=ShopSupportRules.previous(run)
			return "직전: %s · 다른 계열 +120G" % ShopCatalog.FAMILIES[previous] if not previous.is_empty() else "직전 판매 없음 · 첫 판매 추가금 없음"
		"cash_safe":
			var preview: Dictionary=run.duplicate(true)
			if not id in preview.supports: preview.supports.append(id)
			return "현재 현금 기준 마감 +%dG" % ShopSupportRules.safe_cash(preview)
		"variety_sign": return "%d/5계열 · %d/10종 · %s" % [ShopSupportRules.families(run),ShopSupportRules.distinct(run),"모든 판매 +120G" if ShopSupportRules.variety_cash(run)>0 else "조건 미완성"]
	return "선택한 날부터 영업 종료까지 유지" if not id.begins_with("start_") else "선택하면 시작 상품·현금에 반영"

static func screen(v: Control) -> void:
	var run: Dictionary=v.game.run()
	var initial: bool=run.phase=="INITIAL_SUPPORT"
	var box: VBoxContainer=v._panel(v.content)
	box.add_child(v._label("시작할 방향을 골라요" if initial else "%d일차 영업 준비" % run.day,32,v.GOLD))
	box.add_child(v._wrap(ShopCatalog.condition_text(run.condition),26,v.MUTED))
	box.add_child(v._wrap("하나 선택 후 아래에서 확정해요." if initial else "현재 보유 기준 · 손님 배율 제외",26))
	var scroll: ShopScroll=ShopScroll.new();scroll.view=v;scroll.name="SupportScroll"
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size=Vector2.ZERO;scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	v.content.add_child(scroll);v.support_scroll=scroll
	var body: VBoxContainer=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",8);scroll.add_child(body)
	var seq: int=int(run.action_seq)
	for id in run.support_offers:
		var support: Dictionary=ShopCatalog.support(id)
		var chosen: bool=id==v.selected_support
		var b: Button=v._button("",func():
			v.support_scroll_position=scroll.scroll_vertical
			v.selected_support=id;v._render()
		,false,220)
		b.name="Support_"+id;b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		if chosen: b.add_theme_stylebox_override("normal",v._style(Color("3a5944"),v.GOLD,3))
		body.add_child(b)
		var margin: MarginContainer=MarginContainer.new();margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,12)
		margin.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(margin)
		var row: HBoxContainer=HBoxContainer.new();row.mouse_filter=Control.MOUSE_FILTER_IGNORE;margin.add_child(row)
		row.add_child(v._texture(ShopArt.icon(support.icon),72))
		var text: VBoxContainer=VBoxContainer.new();text.mouse_filter=Control.MOUSE_FILTER_IGNORE;text.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(text)
		text.add_child(v._wrap(("선택 · " if chosen else "")+support.name,30,v.GOLD))
		text.add_child(v._wrap(support.description,26,v.CREAM))
		text.add_child(v._wrap(status(run,id),26,v.GREEN))
	if not v.selected_support.is_empty() and v.selected_support in run.support_offers:
		var detail: VBoxContainer=v._panel(body)
		detail.add_child(v._wrap("선택한 지원 · "+ShopCatalog.support(v.selected_support).name,28,v.GOLD))
		detail.add_child(v._wrap(status(run,v.selected_support,true),26))
	if int(run.support_rules_version)==1: body.add_child(v._wrap("진행 중인 판은 기존 지원 유지\n새 게임부터 신규 지원 적용",26,v.MUTED))
	var confirm: Button=v._button("가게 열기" if initial else "오늘 영업 시작",func():
		var id: String=v.selected_support
		v._act(func(): return v.game.choose_support(id,seq))
	,true,80)
	confirm.name="ConfirmSupport";confirm.disabled=v.selected_support.is_empty() or not v.selected_support in run.support_offers;v.content.add_child(confirm)
	scroll.set_deferred("scroll_vertical",v.support_scroll_position)

static func chain_status(run: Dictionary) -> String:
	var parts: Array=[]
	if int(run.get("next_bonus",0)): parts.append("다음 기본가 +%dG" % run.next_bonus)
	if ShopSupportRules.enabled(run,"family_relay"):
		var previous: String=ShopSupportRules.previous(run)
		parts.append("직전 "+(ShopCatalog.FAMILIES[previous] if not previous.is_empty() else "없음"))
	if ShopSupportRules.reserved(run): parts.append("다음 판매 예약 +%dG" % ShopSupportRules.reserved(run))
	return " · ".join(parts)

static func record(v: Control, parent: Node, snapshot: Variant) -> void:
	if snapshot==null:
		parent.add_child(v._wrap("지원 기록 없음 · 업데이트 이전",26,v.MUTED));return
	if not snapshot.initial_support.is_empty(): parent.add_child(v._wrap("시작 · "+ShopCatalog.support(snapshot.initial_support).name,26,v.GOLD))
	if snapshot.supports.is_empty(): parent.add_child(v._wrap("운영 지원 선택 전 종료",26,v.MUTED))
	for id in snapshot.supports: parent.add_child(v._wrap("지원 · "+ShopCatalog.support(id).name,26,v.GREEN))
