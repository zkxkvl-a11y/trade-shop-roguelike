class_name ShopSynergyView
extends RefCounted

static func open(v: Control) -> void:
	v.management_tab="synergy"
	var run: Dictionary=v.game.run();var body: VBoxContainer=v._popup("가게의 조합")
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
		return ca>cb)
	for build in builds:
		var card: VBoxContainer=v._panel(body)
		card.add_child(v._label(build.name,30,v.GOLD));card.add_child(v._wrap(build.hint,26,v.MUTED))
		for id in build.items:
			var item: Dictionary=ShopCatalog.item(id)
			var status: String="보유 ×%d" % run.inventory[id] if run.inventory.has(id) else "미보유"
			var text: String=item.name+" · "+status
			var c: Dictionary=ShopEffects.condition(run,id)
			if not c.is_empty(): text+="\n%s %d/%d · %s" % [ShopInsights.metric_name(c.rule),c.count,c.required,"활성" if run.inventory.has(id) and c.active else "대기"]
			var b: Button=v._button(text,func(): item_detail(v,id,func(): open(v)),false,100)
			b.name="Build_"+id;b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;b.add_theme_font_size_override("font_size",26);card.add_child(b)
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
			var b: Button=v._button("%s ×%d · 관련 효과" % [ShopCatalog.item(other).name,run.inventory[other]],func(): item_detail(v,other,back),false,76)
			b.name="Related_"+("in_" if incoming else "out_")+other;b.add_theme_font_size_override("font_size",26);body.add_child(b)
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
	body.add_child(v._wrap("현재 보유 기준 · 손님 배율 제외" if not run.is_empty() else "기본 효과 · 새 게임 규칙",26,v.MUTED))
	for line in ShopSynergies.lines(context,id): body.add_child(v._wrap(line,26,v.GREEN))
	if not run.is_empty(): related(v,body,id,back)

static func shelf(v: Control, parent: Node) -> void:
	var run: Dictionary=v.game.run()
	var row=HBoxContainer.new();row.name="SynergyShelf";row.add_theme_constant_override("separation",8);parent.add_child(row)
	for id in ShopSynergies.shelf(run):
		var icon=v._texture(ShopArt.icon(ShopCatalog.item(id).icon),48);icon.name="Shelf_"+id;row.add_child(icon)
	var label=v._wrap("주력 선반 · 보유·관리에서 조합 보기",26,v.MUTED);row.add_child(label)
	var goal: Dictionary=ShopSynergies.goal(run)
	if not goal.is_empty(): label.text="목표 · "+goal.text;label.add_theme_color_override("font_color",v.GOLD)

static func summary(v: Control, parent: Node) -> void:
	var run: Dictionary=v.game.run()
	var active: Array=ShopInsights.conditions(run).filter(func(c: Dictionary): return c.active)
	if not active.is_empty():
		parent.add_child(v._label("마감 시 활성 조합",28,v.GOLD))
		for c in active: parent.add_child(v._wrap(c.text,26,v.GREEN))
	var stacks: Array=run.stacks.keys();stacks.sort_custom(func(a: String,b: String): return int(run.stacks[a])>int(run.stacks[b]))
	if not stacks.is_empty(): parent.add_child(v._wrap("성장 기록 · %s %d중첩" % [ShopCatalog.item(stacks[0]).name,run.stacks[stacks[0]]],26,v.GREEN))

static func record(v: Control, parent: Node, snapshot: Variant) -> void:
	if snapshot==null:
		parent.add_child(v._wrap("조합 기록 없음 · 업데이트 이전",26,v.MUTED));return
	for id in snapshot.active: parent.add_child(v._wrap("최종 활성 · "+ShopCatalog.item(id).name,26,v.GREEN))
	if snapshot.amplifier: parent.add_child(v._wrap("궁시 연결 · 화살 가산 +20%",26,v.GREEN))
	var ids: Array=snapshot.stacks.keys();ids.sort_custom(func(a: String,b: String): return int(snapshot.stacks[a])>int(snapshot.stacks[b]))
	for id in ids.slice(0,3): parent.add_child(v._wrap("%s · %d중첩" % [ShopCatalog.item(id).name,snapshot.stacks[id]],26,v.MUTED))
