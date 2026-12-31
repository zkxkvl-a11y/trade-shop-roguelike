class_name ShopBusinessView
extends RefCounted

static func bar(v: Control,parent: Node) -> void:
	var run: Dictionary=v.game.run()
	var row=HBoxContainer.new();row.name="BusinessBar";parent.add_child(row)
	var goal: Button=v._button("조합",func(): ShopSynergyView.open(v,true),false,76)
	goal.name="SynergyShelf";goal.custom_minimum_size.x=88;goal.add_theme_font_size_override("font_size",26);row.add_child(goal)
	var brief: String=ShopBusiness.brief(run)
	var contracts: Button=v._button(brief,func(): open(v),false,76)
	contracts.name="BusinessContracts";contracts.size_flags_horizontal=Control.SIZE_EXPAND_FILL;contracts.add_theme_font_size_override("font_size",26);row.add_child(contracts)
	var display: Button=v._button("진열 80G" if int(run.business_display.left)>0 else "진열 완료" if int(run.day)>1 else "진열 2일차",func(): feature(v),false,76)
	display.name="FeaturedDisplay";display.custom_minimum_size.x=160;display.add_theme_font_size_override("font_size",26);row.add_child(display)
	# BUY may inspect the rule, but cannot spend or change its candidates.

static func cost_changes(v: Control,body: VBoxContainer,cost: int) -> void:
	var run: Dictionary=v.game.run();var after: Dictionary=run.duplicate(true);after.cash-=cost
	body.add_child(v._wrap("지출 %dG · 남는 현금 %sG" % [cost,v._money(after.cash)],26,v.GOLD))
	for e in ShopBuildImpact.compare(run,after): body.add_child(v._wrap(e.text,26,v.RED if int(e.delta)<0 else v.MUTED))

static func open(v: Control) -> void:
	var run: Dictionary=v.game.run();var c: Dictionary=ShopBusiness.current(run)
	var body: VBoxContainer=v._popup("상인 길드 의뢰")
	v.modal_scroll.name="BusinessScroll"
	if c.is_empty() or c.get("status","")=="skipped":
		body.add_child(v._wrap("2·4일차 첫 판매 전에 한 건을 선택해요.\n기존 손님에게 판매하며 다섯 번째 손님까지 달성해요.\n의뢰 없이 영업해도 괜찮아요.",26,v.MUTED))
		summary(v,body,run.business_stats)
		return
	if c.status=="offered":
		body.add_child(v._wrap("다섯 번째 손님 판매까지 · 순서는 자유\n실패하면 맡긴 보증금만 잃어요.\n손님의 취향과는 별개의 길드 계약이에요.",26,v.MUTED))
		for o in c.offers:
			var button: Button=v._button("%s\n%s" % [ShopBusiness.definition(o.id).name,ShopBusiness.offer_text(o)],func():
				v.business_scroll=v.modal_scroll.scroll_vertical;v.selected_contract=o.id;open(v)
			,v.selected_contract==o.id,108)
			button.name="Contract_"+o.id;button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;button.add_theme_font_size_override("font_size",26);body.add_child(button)
		body.add_child(v._wrap("보증금 %dG · 성공 보수 %dG\n성공 입금 %dG (보증금 반환 포함)\n실패 시 추가 차감 없음" % [ShopBusiness.deposit(run.day),ShopBusiness.reward(run.day),ShopBusiness.deposit(run.day)+ShopBusiness.reward(run.day)],26,v.GOLD))
		cost_changes(v,body,ShopBusiness.deposit(run.day))
		var seq: int=run.action_seq;var rid: String=run.id;var id: String=v.selected_contract
		var reason: String=ShopBusiness.accept_error(run,id)
		var accept: Button=v._button("%dG · 수락" % ShopBusiness.deposit(run.day),func(): v._act(func(): return v.game.accept_contract(id,seq,rid)),true,76)
		accept.name="AcceptContract";accept.disabled=not reason.is_empty();accept.size_flags_horizontal=Control.SIZE_EXPAND_FILL;accept.add_theme_font_size_override("font_size",26);v.modal_footer.add_child(accept)
		body.add_child(v._button("이번은 넘기기",func(): v._act(func(): return v.game.decline_contract(seq,rid)),false,76))
		if not id.is_empty() and not reason.is_empty(): body.add_child(v._wrap(reason,26,v.RED))
	else:
		var o: Dictionary=ShopBusiness.selected(c);var progress: Dictionary=ShopBusiness.progress(c)
		body.add_child(v._wrap(ShopBusiness.offer_text(o),30,v.GOLD))
		body.add_child(v._wrap("도장 %d/%d · 다섯 번째 판매까지" % [progress.count,progress.goal],28))
		body.add_child(v._wrap("보증금 %dG · 성공 보수 %dG" % [o.deposit,o.reward],26,v.MUTED))
		body.add_child(v._wrap("의뢰 완료 · 보수와 보증금 지급됨" if c.status=="completed" else "의뢰 종료 · 맡긴 보증금 사용, 추가 차감 없음" if c.status=="failed" else "진행 중 · 수락 뒤 변경/환불 없음",26,v.GREEN if c.status=="completed" else v.MUTED))
		for event in c.events: body.add_child(v._wrap("%d번째 손님 · %s 판매" % [int(event.index)+1,ShopCatalog.item(event.item).name],26))
	v.modal_scroll.set_deferred("scroll_vertical",v.business_scroll)

static func feature(v: Control) -> void:
	var run: Dictionary=v.game.run();var body: VBoxContainer=v._popup("주력 진열")
	v.modal_scroll.name="FeaturedScroll"
	body.add_child(v._wrap("하루 1회 · 고정 80G\n보유 상품을 지금 판매 후보의 세 번째 칸에 놓아요.\n이번 손님의 재입고에서도 유지돼요.",26,v.MUTED))
	var error: String=ShopFeaturedDisplay.error(run)
	if not error.is_empty(): body.add_child(v._wrap(error,26,v.RED))
	var ids: Array=run.inventory.keys();ids.sort()
	for id in ids:
		var item: Dictionary=ShopCatalog.item(id)
		var button: Button=v._button("%s ×%d%s" % [item.name,run.inventory[id]," · 진열 중" if id in run.sale_offers else ""],func():
			v.feature_scroll=v.modal_scroll.scroll_vertical;v.selected_featured=id;feature(v)
		,v.selected_featured==id,88)
		button.name="Feature_"+id;button.disabled=not ShopFeaturedDisplay.error(run,id).is_empty();button.add_theme_font_size_override("font_size",26);button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;body.add_child(button)
	var id: String=v.selected_featured
	if run.inventory.has(id):
		body.add_child(v._texture(ShopArt.icon(ShopCatalog.item(id).icon),80))
		body.add_child(v._wrap(ShopItemRules.description(run,id),26))
		cost_changes(v,body,ShopFeaturedDisplay.COST)
	body.add_child(v._wrap("다른 상품을 팔아도 비용·횟수는 반환되지 않아요.\n다음 손님에게는 유지되지 않으며 매입 할인도 적용되지 않아요.",26,v.MUTED))
	var seq: int=run.action_seq;var rid: String=run.id
	var confirm: Button=v._button("80G · 진열",func(): v._act(func(): return v.game.feature_item(id,seq,rid)),true,76)
	confirm.name="ConfirmFeatured";confirm.disabled=id.is_empty() or not ShopFeaturedDisplay.error(run,id).is_empty();confirm.size_flags_horizontal=Control.SIZE_EXPAND_FILL;confirm.add_theme_font_size_override("font_size",26);v.modal_footer.add_child(confirm)
	v.modal_scroll.set_deferred("scroll_vertical",v.feature_scroll)

static func summary(v: Control,parent: Node,s: Dictionary) -> void:
	if s.is_empty(): return
	parent.add_child(v._wrap("길드 보수 +%dG · 보증금 −%dG\n보증금 반환 +%dG · 진열비 −%dG" % [s.reward_earned,s.deposit_paid,s.deposit_returned,s.display_spent],26,v.MUTED))
	if s.deposit_forfeited>0: parent.add_child(v._wrap("보증금 중 %dG 실패 확정 · 추가 차감 아님" % s.deposit_forfeited,26,v.MUTED))
static func record(v: Control,parent: Node,snapshot: Variant) -> void:
	if not snapshot is Dictionary: return
	summary(v,parent,snapshot.stats)
	for c in snapshot.contracts.values():
		if ShopBusiness.selected(c).is_empty(): continue
		parent.add_child(v._wrap("%d일차 · %s · %s" % [c.day,ShopBusiness.definition(c.selected).name,"완료" if c.status=="completed" else "실패"],26,v.MUTED))
