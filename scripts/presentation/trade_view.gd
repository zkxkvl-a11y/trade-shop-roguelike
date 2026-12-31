class_name ShopTradeView
extends RefCounted

static func customer_panel(v: Control,run: Dictionary,customer: Dictionary,selling: bool) -> void:
	var panel: Control=PanelContainer.new() if selling else v._button("",func(): ShopReceiptView.open(v),false,110)
	panel.set_meta("dock","top");v.content.add_child(panel)
	if selling: panel.add_theme_stylebox_override("panel",v._style(Color("1c3029"),Color("61745a"),1))
	else: panel.name="ReceiptDetails"
	var column: VBoxContainer=VBoxContainer.new();column.add_theme_constant_override("separation",0)
	if selling: panel.add_child(column)
	else:
		var margin: MarginContainer=MarginContainer.new();margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);margin.mouse_filter=Control.MOUSE_FILTER_IGNORE
		for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,8)
		panel.add_child(margin);margin.add_child(column)
	var row: HBoxContainer=HBoxContainer.new();row.add_theme_constant_override("separation",8);column.add_child(row)
	var portrait: TextureRect=v._texture(ShopArt.portrait(customer.icon),44);portrait.name="CustomerPortrait";row.add_child(portrait)
	var name_label: Label=v._label("%s · %s %d/10" % [customer.name,customer.title,int(run.customer_index)+1],26,v.MUTED)
	name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(name_label)
	if not selling: row.add_child(v._label("거래 보기 ›",26,v.GOLD))
	var speech: Label=v._wrap(ShopCustomerDialogue.panel_text(run,customer),26,v.CREAM)
	speech.name="CustomerSpeech";speech.custom_minimum_size.x=10;column.add_child(speech)
	if not selling:
		ShopScroll.pass_input(column)
		column.mouse_filter=Control.MOUSE_FILTER_IGNORE
		column.minimum_size_changed.connect(func():
			if is_instance_valid(panel): panel.custom_minimum_size.y=maxf(110,column.get_combined_minimum_size().y+16))

static func item_row(v: Control,id: String,selling: bool,parent: Node,callback: Callable = Callable()) -> void:
	var item: Dictionary=ShopCatalog.item(id); var run: Dictionary=v.game.run()
	var press: Callable=callback if callback.is_valid() else func(): v.selected=id; v.feedback.play(""); v._render()
	var b: Button=v._button("",press,false,ShopUiStyle.CARD); b.name="Offer_"+id
	parent.add_child(b)
	if selling and ShopBusiness.enabled(run) and run.business_display.item==id: b.add_theme_stylebox_override("normal",v._style(Color("2f483a"),v.GREEN,2))
	if v.selected==id:
		b.add_theme_stylebox_override("normal",v._style(Color("3e5140"),v.GOLD,3));ShopUiStyle.reveal(b,v.game.data.settings)
	var margin: MarginContainer=MarginContainer.new(); margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right"]: margin.add_theme_constant_override("margin_"+side,8)
	for side in ["top","bottom"]: margin.add_theme_constant_override("margin_"+side,4)
	margin.mouse_filter=Control.MOUSE_FILTER_IGNORE; b.add_child(margin)
	var row: HBoxContainer=HBoxContainer.new(); row.mouse_filter=Control.MOUSE_FILTER_IGNORE; row.add_theme_constant_override("separation",8); margin.add_child(row)
	var art: VBoxContainer=VBoxContainer.new();art.mouse_filter=Control.MOUSE_FILTER_IGNORE;row.add_child(art)
	art.add_child(v._texture(ShopArt.icon(item.icon),66))
	if v.selected==id:
		var badge: Label=v._label("선택",26,v.GOLD);badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;art.add_child(badge)
	var box: VBoxContainer=VBoxContainer.new(); box.size_flags_horizontal=Control.SIZE_EXPAND_FILL; box.mouse_filter=Control.MOUSE_FILTER_IGNORE; box.add_theme_constant_override("separation",0); row.add_child(box)
	var first: HBoxContainer=HBoxContainer.new(); first.mouse_filter=Control.MOUSE_FILTER_IGNORE; box.add_child(first)
	var name_label: Label=v._label(item.name,28,v.CREAM); name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL; if not selling and ShopSynergies.helps_goal(run,id): name_label.text="목표 · "+item.name
	name_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; name_label.custom_minimum_size.x=10; first.add_child(name_label)
	if not selling:
		var price: int=ShopPrices.buy(run,id)
		first.add_child(v._label("%sG" % v._money(price),29,v.GOLD if price<=int(run.cash) else v.RED))
	var goal_text: String="목표 연계 · " if not selling and ShopSynergies.helps_goal(run,id) else ""
	var effect: Label=v._label(goal_text+ShopInsights.short_effect(run,id),26,v.CREAM)
	effect.name="EffectSummary";effect.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;effect.custom_minimum_size.x=10;box.add_child(effect)
	var owned: int=int(run.inventory.get(id,0))
	var tag: String="%s · %s · %s · %s" % ["1개 소모" if item.consumable else "반복 판매","보유 %d" % owned if owned else "미보유",ShopCatalog.SUBTYPES[item.subtype],ShopCatalog.RARITIES[int(item.rarity)]]
	var tags: Label=v._label(tag,26,v.MUTED);tags.name="ItemTags";tags.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;tags.custom_minimum_size.x=10;box.add_child(tags)
	box.minimum_size_changed.connect(func():
		if is_instance_valid(b): b.custom_minimum_size.y=maxf(ShopUiStyle.CARD,box.get_combined_minimum_size().y+8))

static func selection(v: Control) -> void:
	var run: Dictionary=v.game.run(); var selling: bool=run.phase=="SELL"
	var lines: Array=[]
	var offers: Array=run.sale_offers if selling else run.buy_offers
	if v.selected.is_empty() or not v.selected in offers:
		lines=["손님의 말을 읽고 상품을 골라요" if selling else "매물을 고르거나 다음 손님으로", "선택하면 거래 수령액을 확인해요" if selling else "매입 효과를 비교하거나 건너뛰세요"]
	else:
		var id: String=v.selected; var item: Dictionary=ShopCatalog.item(id)
		if selling:
			var quote: Dictionary=ShopTradeContext.quote(run,id,v.game.customer(),v.selected,ShopTradeContext.SALE_SELECTED)
			lines.append("이번 거래 수령 %sG" % v._money(quote.total))
			var trade_growth: Array=ShopPreview.sale_growth(run,id,v.game.customer())
			var new_growth: Array=trade_growth.filter(func(row: Dictionary): return row.id in ShopItemRules.NEW_ITEMS)
			lines.append(("1개 소모" if item.consumable else "반복 판매")+(" · "+str(new_growth[0].text) if not new_growth.is_empty() else " · 상세"))
			var risks: Array=ShopBuildImpact.sale_risks(run,id)
			# Consumption already has its own line; use the remaining slot for build loss.
			var effects: Array=risks.filter(func(row: Dictionary): return row.id!=id or row.kind=="stack_loss")
			if not risks.is_empty(): lines.append_array(ShopPreview.summary(effects if not effects.is_empty() else risks,1))
			elif quote.future or quote.future_cash: lines.append("다음 판매 예약 · 기본 +%dG / 고정 +%dG" % [quote.future,quote.future_cash])
			elif quote.support_cash or quote.reserved_cash: lines.append("지원 +%dG · 포장 예약 +%dG 포함" % [quote.support_cash,quote.reserved_cash])
			else:
				var growing: Array=ShopPreview.sale_growth(run,id,v.game.customer())
				lines.append("성장은 다음 판매부터 적용" if not new_growth.is_empty() else growing[0].text if not growing.is_empty() else ShopInsights.short_effect(run,id))
			var business: Dictionary=ShopBusiness.preview(run,id)
			if not business.is_empty():
				lines[1]="의뢰 %d/%d%s" % [business.count,business.goal," · 보수 +%dG / 반환 +%dG" % [business.reward,business.refund] if business.status=="completed" else " · 기한 종료" if business.status=="failed" else " · 상세"]
			if int(run.day)==5 and int(run.customer_index)==9:
				if lines.size()>=3: lines[2]="마지막 판매 · 이후 판매 없음"
				else: lines.append("마지막 판매 · 이후 판매 없음")
		else:
			var impact: Dictionary=ShopBuildImpact.buy(run,id)
			lines.append("지출 %sG · %s" % [v._money(impact.cost),("%dG 부족" % -int(impact.cash_after) if impact.cash_after<0 else "남는 %sG" % v._money(impact.cash_after))])
			if int(impact.quantity_before)>=3: lines.append("보유 상한 3개 · 더 살 수 없어요")
			elif impact.needs_replacement: lines.append("교체품 선택 후 정확한 변화 표시")
			elif impact.final:
				lines.append("마지막 매입 · 이후 판매 없음")
				var ending: Array=ShopPreview.summary(impact.entries,1)
				lines.append_array(ending)
			else:
				var summary: Array=ShopPreview.summary(impact.entries)
				lines.append_array(summary if not summary.is_empty() else ["기존 조합 변화 없음 · 상세 확인"])
	var b: Button=v._button("",func():
		if v.selected.is_empty(): v._help()
		else: v._item_detail(v.selected,selling)
	,false,ShopUiStyle.SUMMARY)
	b.name="SelectionSummary"; v.content.add_child(b)
	# A quote should be visible immediately after tapping even the top card.
	b.set_meta("dock","bottom")
	var margin: MarginContainer=MarginContainer.new(); margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left",10); margin.add_theme_constant_override("margin_right",10); margin.mouse_filter=Control.MOUSE_FILTER_IGNORE; b.add_child(margin)
	var box: VBoxContainer=VBoxContainer.new(); box.mouse_filter=Control.MOUSE_FILTER_IGNORE; box.alignment=BoxContainer.ALIGNMENT_CENTER; box.add_theme_constant_override("separation",0); margin.add_child(box)
	for i in range(mini(3,lines.size())):
		var label: Label=v._wrap(lines[i],26,v.GOLD if i==0 else v.MUTED)
		label.custom_minimum_size.x=10; box.add_child(label)
	box.minimum_size_changed.connect(func():
		if is_instance_valid(b): b.custom_minimum_size.y=maxf(ShopUiStyle.SUMMARY,box.get_combined_minimum_size().y+12)
	)

static func impact_details(v: Control,body: VBoxContainer,id: String,replacement: String = "") -> void:
	var p: Dictionary=ShopBuildImpact.buy(v.game.run(),id,replacement)
	body.add_child(v._wrap("지출 %sG · 남는 현금 %sG\n보유 %d→%d개 · 창고 %d/%d" % [v._money(p.cost),v._money(p.cash_after),p.quantity_before,p.quantity_after,p.capacity_after,ShopRunState.capacity(v.game.run())],28,v.GOLD))
	if p.needs_replacement:
		body.add_child(v._wrap("교체품을 고르면 정확한 조합 변화가 표시돼요.",26,v.RED)); return
	body.add_child(v._wrap("마지막 매입 · 이후 판매 없음" if p.final else "남은 판매 %d회 · 재등장 보장 아님\n보유 효과 비교 · 손님 배율 적용 전" % p.remaining,26,v.MUTED))
	if not p.final: body.add_child(v._wrap("새 보유 효과 · "+ShopItemRules.description(v.game.run(),id),26))
	for line in ShopItemGrowth.lines(v.game.run(),id): body.add_child(v._wrap(line,26,v.MUTED))
	if p.entries.is_empty(): body.add_child(v._wrap("기존 조합의 현재 변화 없음"))
	var goal_text: String=ShopBuildGoals.candidate(v.game.run(),id,replacement)
	if not goal_text.is_empty(): body.add_child(v._wrap("목표 변화 · "+goal_text,26,v.GOLD))
	for e in p.entries:
		var text: String=e.text
		if e.kind=="price": text="%s: %d→%dG" % [ShopCatalog.item(e.id).name,e.before,e.after]
		body.add_child(v._wrap(text,26,v.RED if int(e.delta)<0 else v.GREEN))
	body.add_child(v._wrap("정액 할인 뒤 비율·최저가를 적용해요. 성장량은 이후 해당 이벤트마다, 정산은 보유를 유지할 때 적용돼요.",26,v.MUTED))

static func detail(v: Control,id: String,selling: bool,back: Callable = Callable(),context: int = ShopTradeContext.SALE_SELECTED) -> void:
	var item: Dictionary=ShopCatalog.item(id); var body: VBoxContainer=v._popup(item.name,back)
	body.add_child(v._texture(ShopArt.icon(item.icon),110))
	body.add_child(v._wrap("%s · %s / %s" % [ShopCatalog.RARITIES[int(item.rarity)],ShopCatalog.FAMILIES[item.family],ShopCatalog.SUBTYPES[item.subtype]],28,v.GOLD))
	body.add_child(v._wrap(ShopItemRules.description(v.game.run(),id),28))
	body.add_child(v._wrap("판매 시 1개 소모 · 마지막 중첩도 소멸" if item.consumable else "판매해도 상품·중첩이 남아요.",26,v.GREEN))
	if not selling:
		impact_details(v,body,id)
		ShopSynergyView.related(v,body,id,back if back.is_valid() else func(): v._item_detail(id,selling))
		return
	var q: Dictionary=ShopTradeContext.quote(v.game.run(),id,v.game.customer(),v.selected,context)
	if q.is_empty():
		body.add_child(v._wrap("기본 가치 %dG · 손님·조합 효과 적용 전" % int(item.sell),26,v.MUTED))
		for line in ShopSynergies.lines(v.game.run(),id): body.add_child(v._wrap(line,26,v.GREEN))
		ShopSynergyView.related(v,body,id,back if back.is_valid() else func(): detail(v,id,true,Callable(),ShopTradeContext.CATALOG))
		return
	var receipt: Label=v._wrap("이번 거래 수령 %sG" % v._money(q.total),28,v.GOLD)
	receipt.name="SelectedQuote";body.add_child(receipt)
	var business: Dictionary=ShopBusiness.preview(v.game.run(),id)
	if not business.is_empty(): body.add_child(v._wrap(ShopBusiness.event_text(business),26,v.GOLD))
	if q.support_cash or q.reserved_cash: body.add_child(v._wrap("지원 +%dG · 포장 예약 +%dG 포함" % [q.support_cash,q.reserved_cash],26,v.MUTED))
	if q.future: body.add_child(v._wrap("다음 판매 기본가에 +%dG 예약" % q.future))
	if q.future_cash: body.add_child(v._wrap("다음 실제 판매에 고정 +%dG 예약 · 배율로 증폭하지 않아요." % q.future_cash))
	for risk in ShopBuildImpact.sale_risks(v.game.run(),id): body.add_child(v._wrap(risk.text+" (보유 효과 비교)",26,v.RED))

	for growth in ShopPreview.sale_growth(v.game.run(),id,v.game.customer()): body.add_child(v._wrap("판매 후 · "+growth.text,26,v.GREEN))
	if int(v.game.run().day)==5 and int(v.game.run().customer_index)==9: body.add_child(v._wrap("마지막 판매 · 이후 판매 없음",26,v.MUTED))
	# All item effects, including the second effect and the new cross-family event.
	for line in ShopSynergies.lines(v.game.run(),id): body.add_child(v._wrap(line,26,v.GREEN))
	ShopSynergyView.related(v,body,id,back if back.is_valid() else func(): v._item_detail(id,selling))
