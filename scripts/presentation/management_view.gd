class_name ShopManagementView
extends RefCounted

static func tabs(v: Control, body: VBoxContainer, active: String) -> void:
	if ShopBusiness.enabled(v.game.run()):
		body.add_child(v._button("길드 의뢰 · 영업 수첩",func(): ShopBusinessView.open(v),false,76))
		body.add_child(v._button("주력 진열 · 하루 1회 80G",func(): ShopBusinessView.feature(v),false,76))
	var row: HBoxContainer=HBoxContainer.new();v.modal_header.add_child(row)
	for pair in [["inventory","보유"],["synergy","조합"],["order","발주"],["clear","정리"]]:
		var target: String=pair[0]
		var button: Button=v._button(pair[1],func():
			if active=="inventory": v.inventory_scroll=v.modal_scroll.scroll_vertical
			else: v.management_scroll[active]=v.modal_scroll.scroll_vertical
			if target=="inventory": ShopInventoryView.open(v)
			elif target=="synergy": ShopSynergyView.open(v)
			else: open(v,target)
		,target==active)
		button.name="ManagementTab_"+target;button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(button)

static func open(v: Control, tab: String) -> void:
	v.management_tab=tab
	var run: Dictionary=v.game.run();var body: VBoxContainer=v._popup("보유 · 관리")
	v.modal_scroll.name="ManagementScroll"
	tabs(v,body,tab)
	var cost: int=ShopManagement.order_fee(run) if tab=="order" else ShopManagement.CLEAR_FEE
	var left: int=int(run.management.orders_left if tab=="order" else run.management.clears_left)
	body.add_child(v._wrap("오늘 %d회 남음 · 수수료 %dG\n보유 현금 %sG" % [left,cost,v._money(run.cash)],28,v.GOLD))
	var error: String=ShopManagement.unavailable(run,tab)
	if not error.is_empty(): body.add_child(v._wrap(error,26,v.RED))
	if tab=="order":
		body.add_child(v._wrap("계열 매물 최대 3개 · 상품값 별도\n원하는 상품·희귀 등급은 보장하지 않아요.",26,v.MUTED))
		for family in ShopCatalog.FAMILIES:
			var count: int=ShopOffers.ordered_pool(run,family).size()
			var reason: String=ShopManagement.order_error(run,family)
			var label: String="%s · 가능 %d종 / 최대 %d개 제시" % [ShopCatalog.FAMILIES[family],count,mini(3,count)]
			if run.condition.id=="shortage" and run.condition.get("family","")==family: label=ShopCatalog.FAMILIES[family]+" · 오늘 품귀"
			var b: Button=v._button(label,func():
				v.management_scroll.order=v.modal_scroll.scroll_vertical
				order_confirm(v,family,int(run.action_seq))
			,false,92)
			if v.selected_order_family==family: b.add_theme_stylebox_override("normal",v._style(Color("3e5140"),v.GOLD,3))
			b.name="OrderFamily_"+family;b.add_theme_font_size_override("font_size",26);b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;b.disabled=not reason.is_empty();body.add_child(b)
	else:
		body.add_child(v._wrap("상품 1개 제거 · 환급 없음\n조건·할인·마지막 공유 중첩을 잃을 수 있어요.",26,v.MUTED))
		for id in ShopInsights.inventory_ids(run,v.game.customer(),"",0):
			var b: Button=v._button("%s ×%d · 1개 정리" % [ShopCatalog.item(id).name,run.inventory[id]],func():
				v.management_scroll.clear=v.modal_scroll.scroll_vertical
				clear_confirm(v,id,int(run.action_seq))
			,false,92)
			if v.selected_clear==id: b.add_theme_stylebox_override("normal",v._style(Color("3e5140"),v.GOLD,3))
			b.name="ClearItem_"+id;b.add_theme_font_size_override("font_size",26);b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;b.disabled=not ShopManagement.clear_error(run,id).is_empty();body.add_child(b)
		body.add_child(v._wrap("마지막 반복 판매 상품은 정리할 수 없어요.",26,v.MUTED))
	v.modal_scroll.set_deferred("scroll_vertical",int(v.management_scroll.get(tab,0)))

static func confirmation(v: Control, title: String, tab: String, action: Callable, enabled: bool) -> VBoxContainer:
	var body: VBoxContainer=v._popup(title,func(): open(v,tab))
	var back: Button=v.modal_footer.get_child(0);back.text="돌아가기";back.name="CancelManagement";back.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var confirm: Button=v._button("발주 확정" if tab=="order" else "정리 확정",func(): v._act(action),true)
	confirm.name="ConfirmManagement";confirm.size_flags_horizontal=Control.SIZE_EXPAND_FILL;confirm.disabled=not enabled;v.modal_footer.add_child(confirm)
	return body

static func order_confirm(v: Control, family: String, seq: int) -> void:
	v.selected_order_family=family
	var run: Dictionary=v.game.run();var error: String=ShopManagement.order_error(run,family)
	var body: VBoxContainer=confirmation(v,"계열 발주 확인","order",func(): return v.game.place_order(family,seq),error.is_empty() and seq==int(run.action_seq))
	var p: Dictionary=ShopManagement.preview(run,v.game.customer())
	body.add_child(v._wrap("%s 매물 · 수수료 %dG\n남는 현금 %sG · 상품값 별도" % [ShopCatalog.FAMILIES[family],p.cost,v._money(p.cash_after)],30,v.GOLD))
	body.add_child(v._wrap("현재 매물을 교체해요.\n구매하지 않아도 수수료·횟수는 소모돼요.\n재입고도 이번에는 같은 계열에서 뽑아요.",26))
	var count: int=ShopOffers.ordered_pool(run,family).size()
	body.add_child(v._wrap("발주 가능 %d종 · 최대 %d개 제시\n상품·등급 확정 아님 · 결제 후 구매 자금이 부족할 수 있어요." % [count,mini(3,count)],26,v.MUTED))
	if not error.is_empty(): body.add_child(v._wrap(error,26,v.RED))
	changes(v,body,p.entries)

static func clear_confirm(v: Control, id: String, seq: int) -> void:
	v.selected_clear=id
	var run: Dictionary=v.game.run();var error: String=ShopManagement.clear_error(run,id)
	var body: VBoxContainer=confirmation(v,"재고 정리 확인","clear",func(): return v.game.clear_stock(id,seq),error.is_empty() and seq==int(run.action_seq))
	var p: Dictionary=ShopManagement.preview(run,v.game.customer(),id)
	body.add_child(v._texture(ShopArt.icon(ShopCatalog.item(id).icon),90))
	body.add_child(v._wrap("%s %d→%d개\n정리 100G · 환급 없음\n남는 현금 %sG · 창고 %d→%d개" % [ShopCatalog.item(id).name,p.quantity_before,p.quantity_after,v._money(p.cash_after),p.total_before,p.total_after],28,v.GOLD))
	body.add_child(v._wrap("다음 판매 후보: 남은 한 종류의 포함 확률\n%s → %s · 보유 %d→%d종\n실제 후보·다음 판매가는 보장하지 않아요." % [ShopManagement.inclusion(p.types_before),ShopManagement.inclusion(p.types_after),p.types_before,p.types_after],26,v.MUTED))
	if not error.is_empty(): body.add_child(v._wrap(error,26,v.RED))
	changes(v,body,p.entries)

static func changes(v: Control, body: VBoxContainer, entries: Array) -> void:
	body.add_child(v._wrap("보유 효과 · 행동 직후 비교\n손님 배율 제외 · 미래 성장은 조건에 따라 적용돼요.",26,v.MUTED))
	if entries.is_empty(): body.add_child(v._wrap("현재 조합 효과 변화 없음",26))
	for e in entries:
		var label: String=e.text
		if e.kind=="price": label="%s %d→%dG" % [ShopCatalog.item(e.id).name,e.before,e.after]
		body.add_child(v._wrap(label,26,v.RED if int(e.delta)<0 else v.GREEN))

static func expenses(v: Control, stats: Dictionary, details: Dictionary) -> void:
	var body: VBoxContainer=v._popup("운영비 상세")
	body.add_child(v._wrap("재입고 −%sG\n발주 %d회 · −%sG\n정리 %d회 · −%sG" % [v._money(stats.get("rerolls",0)),details.get("order_count",0),v._money(details.get("order_spent",0)),details.get("clear_count",0),v._money(details.get("clear_spent",0))],28))
	body.add_child(v._wrap("운영비 합계 −%sG" % v._money(int(stats.get("rerolls",0))+int(stats.get("services",0))),30,v.GOLD))
	body.add_child(v._wrap("상품 매입과 별도 지출이에요.\n상품별 판매 수령액에는 포함하지 않아요.",26,v.MUTED))
