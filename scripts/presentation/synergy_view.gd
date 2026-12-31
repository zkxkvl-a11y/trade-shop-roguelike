class_name ShopSynergyView
extends RefCounted

static func open(v: Control, focus: bool = false) -> void:
	v.management_tab="synergy"
	var run: Dictionary=v.game.run();var saved_scroll: int=int(v.management_scroll.get("synergy",0));var body: VBoxContainer=v._popup("가게의 조합")
	v.modal_scroll.name="SynergyScroll"
	ShopManagementView.tabs(v,body,"synergy")
	var goal: Dictionary=ShopSynergies.goal(run)
	if not goal.is_empty():
		v.modal_header.add_child(v._wrap("목표 · "+goal.text,26,v.GOLD))
		body.add_child(v._button("목표 해제",func(): v.game.pin_goal("");v._render();open(v)))
	body.add_child(v._wrap("지금 가진 상품으로 조합을 키워요.\n목표 표시는 매물 확률을 바꾸지 않아요.",26,v.MUTED))
	if ShopItemRules.version(run)==1: body.add_child(v._wrap("진행 중인 판은 기존 상품 효과 유지\n새 게임부터 신규 연결 2종 적용",26,v.MUTED))
	var builds: Array=ShopSynergies.BUILDS.duplicate()
	builds.sort_custom(func(a: Dictionary,b: Dictionary):
		var ca: int=0;var cb: int=0
		for id in a.items:
			if run.inventory.has(id): ca+=1
		for id in b.items:
			if run.inventory.has(id): cb+=1
		return ca>cb if ca!=cb else str(a.name)<str(b.name))
	for build in builds:
		var card: VBoxContainer=v._panel(body)
		card.add_child(v._label(build.name,30,v.GOLD));card.add_child(v._wrap(build.hint,26,v.MUTED))
		card.add_child(v._wrap("대표 상품과 실제 조건 · 추가 세트 보너스 없음",26,v.MUTED))
		var item_ids: Array=build.items.filter(func(id: String): return ShopItemRules.eligible(run,id))
		item_ids.sort_custom(func(a: String,b: String):
			var pa: int=2 if run.get("goal_item","")==a else 1 if run.inventory.has(a) else 0
			var pb: int=2 if run.get("goal_item","")==b else 1 if run.inventory.has(b) else 0
			return pa>pb if pa!=pb else build.items.find(a)<build.items.find(b))
		for id in item_ids:
			var item: Dictionary=ShopCatalog.item(id)
			var g: Dictionary=ShopBuildGoals.inspect(run,id)
			var text: String=item.name+" · "+g.state+"\n"+str(g.lines[0])
			var b: Button=v._button(text,func():
				v.management_scroll.synergy=v.modal_scroll.scroll_vertical
				item_detail(v,id,func(): open(v))
			,false,110)
			b.name="Build_"+id;b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;b.add_theme_font_size_override("font_size",26);card.add_child(b)
	v.modal_scroll.set_deferred("scroll_vertical",saved_scroll)
	if focus and not goal.is_empty():
		focus_goal.call_deferred(v,goal.id)
	body.add_child(v._button("계열 발주 보기 · 비용 확인",func(): ShopManagementView.open(v,"order")))

static func related(v: Control, body: VBoxContainer, id: String, back: Callable) -> void:
	var run: Dictionary=v.game.run()
	if run.is_empty(): return
	body.add_child(v._wrap("연결은 조건에 따라 적용돼요. 할인·성장·판매가 효과를 상품 상세에서 확인하세요.",26,v.MUTED))
	for incoming in [true,false]:
		body.add_child(v._label("나를 돕는 보유품" if incoming else "내가 돕는 보유품",28,v.GOLD))
		var ids: Array=ShopSynergies.related(run,id,incoming)
		if ids.is_empty(): body.add_child(v._wrap("현재 연결된 보유품 없음",26,v.MUTED))
		for other in ids:
			var b: Button=v._button("%s ×%d · %s" % [ShopCatalog.item(other).name,run.inventory[other],"소모품 판매 후 성장" if (id=="salvage_crossbow" and ShopCatalog.item(other).consumable) or (other=="salvage_crossbow" and ShopCatalog.item(id).consumable) else "관련 효과"],func(): item_detail(v,other,back),false,76)
			b.name="Related_"+("in_" if incoming else "out_")+other;b.add_theme_font_size_override("font_size",26);body.add_child(b)
	if not ShopItemRules.eligible(run,id): return
	var target: Button=v._button("목표 해제" if run.get("goal_item","")==id else "이 상품 목표 고정",func():
		v.game.pin_goal("" if run.get("goal_item","")==id else id);v._render();item_detail(v,id,back)
	,true,76)
	target.name="PinGoal";target.size_flags_horizontal=Control.SIZE_EXPAND_FILL;v.modal_footer.add_child(target)

static func item_detail(v: Control, id: String, back: Callable) -> void:
	var run: Dictionary=v.game.run()
	var context: Dictionary=run if not run.is_empty() else ShopRunState.new_run(0)
	if run.is_empty(): context.inventory={};context.stacks={}
	var item: Dictionary=ShopCatalog.item(id)
	var body: VBoxContainer=v._popup(item.name,back)
	body.add_child(v._texture(ShopArt.icon(item.icon),100))
	body.add_child(v._wrap(ShopItemRules.description(context,id),28))
	var goal: Dictionary=ShopBuildGoals.inspect(context,id)
	body.add_child(v._wrap(goal.state,28,v.GOLD))
	for line in goal.lines: body.add_child(v._wrap(line,26,v.CREAM))
	if not run.is_empty():
		body.add_child(v._wrap(ShopBuildGoals.availability(run,id),26,v.MUTED))
		body.add_child(v._wrap("관련 상품 예시 · 조건에 맞는 다른 상품도 사용할 수 있어요.",26,v.MUTED))
		var examples: Array=ShopSynergies.related(run,id,true,false)
		for example in examples.slice(0,6):
			body.add_child(v._wrap("%s · %s\n%s" % [ShopCatalog.item(example).name,"보유 ×%d" % run.inventory[example] if run.inventory.has(example) else "미보유",ShopBuildGoals.availability(run,example)],26,v.MUTED))
		if examples.size()>6: body.add_child(v._wrap("관련 상품 외 %d종 · 같은 종류와 새 종류의 조건을 확인하세요." % (examples.size()-6),26,v.MUTED))
	body.add_child(v._wrap("현재 보유 기준 · 손님 배율 제외" if not run.is_empty() else "기본 효과 · 새 게임 규칙",26,v.MUTED))
	for line in ShopSynergies.lines(context,id): body.add_child(v._wrap(line,26,v.GREEN))
	if not run.is_empty(): related(v,body,id,back)

static func focus_goal(v: Control, id: String) -> void:
	await v.get_tree().process_frame
	await v.get_tree().process_frame
	if not is_instance_valid(v.modal_scroll): return
	var node=v.modal_scroll.find_child("Build_"+id,true,false)
	if node is Control: v.modal_scroll.ensure_control_visible(node)

static func shelf(v: Control, parent: Node) -> void:
	var run: Dictionary=v.game.run()
	var goal: Dictionary=ShopSynergies.goal(run)
	var ids: Array=ShopSynergies.shelf(run)
	if not goal.is_empty():
		ids=[goal.id]
		for source in ShopSynergies.related(run,goal.id,true):
			if not source in ids: ids.append(source)
	var b: Button=v._button("",func(): open(v,true),false,76);b.name="SynergyShelf";parent.add_child(b)
	var margin=MarginContainer.new();margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,4)
	margin.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(margin)
	var row=HBoxContainer.new();row.mouse_filter=Control.MOUSE_FILTER_IGNORE;margin.add_child(row)
	var compact: bool=v.get_viewport_rect().size.y<=960
	for id in ids.slice(0,1 if compact else 3):
		var icon=v._texture(ShopArt.icon(ShopCatalog.item(id).icon),44);icon.name="Shelf_"+id;row.add_child(icon)
	var label=v._wrap("주력 선반 · 조합 보기" if goal.is_empty() else "목표 · "+goal.text,26,v.MUTED if goal.is_empty() else v.GOLD)
	label.name="ShelfGoalText";label.custom_minimum_size.x=10;row.add_child(label)
	if not compact and ids.size()>3: label.text+=" · 외 %d종" % (ids.size()-3)
	label.minimum_size_changed.connect(func():
		if is_instance_valid(b): b.custom_minimum_size.y=maxf(76,label.get_combined_minimum_size().y+8))

static func summary(v: Control, parent: Node) -> void:
	var run: Dictionary=v.game.run()
	var active: Array=ShopInsights.conditions(run).filter(func(c: Dictionary): return c.active)
	if not active.is_empty():
		parent.add_child(v._label("마감 시 활성 조합",28,v.GOLD))
		for c in active: parent.add_child(v._wrap(c.text,26,v.GREEN))
	var stacks: Array=run.stacks.keys();stacks.sort_custom(func(a: String,b: String): return int(run.stacks[a])>int(run.stacks[b]))
	if not stacks.is_empty(): parent.add_child(v._wrap("성장 기록 · %s %d중첩" % [ShopCatalog.item(stacks[0]).name,run.stacks[stacks[0]]],26,v.GREEN))
	for id in ShopItemRules.NEW_ITEMS:
		if run.inventory.has(id): parent.add_child(v._wrap("거래 성장 · %s %d/%d중첩" % [ShopCatalog.item(id).name,int(run.stacks.get(id,0)),ShopItemGrowth.cap(id)],26,v.GREEN))

static func record(v: Control, parent: Node, snapshot: Variant) -> void:
	if snapshot==null:
		parent.add_child(v._wrap("조합 기록 없음 · 업데이트 이전",26,v.MUTED));return
	for id in snapshot.active: parent.add_child(v._wrap("최종 활성 · "+ShopCatalog.item(id).name,26,v.GREEN))
	if snapshot.amplifier: parent.add_child(v._wrap("궁시 연결 · 화살 가산 +20%",26,v.GREEN))
	var ids: Array=snapshot.stacks.keys();ids.sort_custom(func(a: String,b: String): return int(snapshot.stacks[a])>int(snapshot.stacks[b]))
	var shown: Array=ids.slice(0,3)
	for id in ids:
		if id in ShopItemRules.NEW_ITEMS and not id in shown: shown.append(id)
	for id in shown: parent.add_child(v._wrap("%s · %d중첩" % [ShopCatalog.item(id).name,snapshot.stacks[id]],26,v.MUTED))
	if snapshot.get("item_runtime",{}).has(ShopItemGrowth.LEDGER): parent.add_child(v._wrap("장부 최종 누적액 · %d/300G" % ShopItemGrowth.remainder(snapshot),26,v.MUTED))
