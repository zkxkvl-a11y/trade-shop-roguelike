extends Control

const CREAM = Color("f7edcf")
const MUTED = Color("c6c6a4")
const INK = Color("202d27")
const GOLD = Color("edc77b")
const GREEN = Color("8ec6a4")
const RED = Color("ed9a88")
const BG = preload("res://assets/art/shop.png")
const FONT = preload("res://assets/fonts/NotoSansKR.ttf")
var regular_font: FontVariation
var bold_font: FontVariation
var selected_contract: String=""
var selected_featured: String=""
var business_scroll: int=0
var feature_scroll: int=0
var game: ShopRunController
var feedback: ShopFeedback
var transitions: ShopTransitionDirector
var capturing_action: bool=false
var atmosphere: ShopAtmosphere
var main_scroll: ShopScroll
var main_scroll_position: int=0
var rendered_key: String=""
var modal_header: VBoxContainer
var inventory_anchor: Dictionary={}
var show_store_effects: bool=false
var diagnostic: bool=false
var diagnostic_clock: float=0
var content: VBoxContainer
var overlay: Control
var selected_support: String = ""
var support_scroll: ScrollContainer
var support_scroll_position: int = 0
var selected: String = ""
var selected_replacement: String = ""
var on_home: bool = true
var input_locked: bool = false
var gesture_block_until: int=0
var modal_height: float=910
var view_run_id: String=""
var modal: PanelContainer
var notice_text: String = ""
var last_view_size: Vector2
var modal_scroll: ScrollContainer
var inventory_family: String = ""
var inventory_order: int = 0
var inventory_scroll: int = 0
var modal_footer: HBoxContainer
var management_tab: String = "inventory"
var management_scroll: Dictionary = {"order":0,"clear":0}
var selected_order_family: String = ""
var selected_clear: String = ""

func _ready() -> void:
	regular_font = FontVariation.new(); regular_font.base_font = FONT; regular_font.variation_opentype = {2003265652:550.0}
	bold_font = FontVariation.new(); bold_font.base_font = FONT; bold_font.variation_opentype = {2003265652:700.0}
	theme = Theme.new(); theme.default_font = regular_font; theme.default_font_size = 26
	game = ShopRunController.new()
	game.changed.connect(_changed)
	view_run_id=str(game.run().get("id",""))
	feedback = ShopFeedback.new(); add_child(feedback); feedback.settings = game.data.settings
	var background = TextureRect.new(); background.texture = BG
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(background)
	var shade = ColorRect.new(); shade.color = Color(0.04,0.08,0.06,0.64)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); shade.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(shade)
	var center = CenterContainer.new(); center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(center)
	content = VBoxContainer.new(); content.custom_minimum_size.x = 508
	content.add_theme_constant_override("separation",4); center.add_child(content)
	overlay = Control.new(); overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(overlay)
	transitions=ShopTransitionDirector.new(); add_child(transitions);transitions.setup(self)
	atmosphere=ShopAtmosphere.new();add_child(atmosphere);move_child(atmosphere,3)
	last_view_size = get_viewport_rect().size
	get_viewport().size_changed.connect(_resize)
	diagnostic=OS.has_feature("web") and bool(JavaScriptBridge.eval("window.location.search.includes('ui_probe=1')"))
	_render()
	if not game.saver.recovery_notice.is_empty(): _message("저장 복구",game.saver.recovery_notice)
	elif not game.saver.last_error.is_empty(): _message("기기 저장 안내",game.saver.last_error)

func _resize() -> void:
	if last_view_size == get_viewport_rect().size: return
	last_view_size = get_viewport_rect().size
	for sc in find_children("*","ScrollContainer",true,false):
		if sc is ShopScroll: sc.cancel_gesture()
	if is_instance_valid(transitions): transitions.cancel()
	_render()
	if is_instance_valid(modal):
		var mark: Dictionary=modal_scroll.last_bookmark.duplicate()
		modal.custom_minimum_size=Vector2(minf(508,get_viewport_rect().size.x-24),minf(modal_height,get_viewport_rect().size.y-24))
		modal.size=modal.custom_minimum_size
		modal_scroll.restore(mark)

func _style(color: Color, border: Color = Color.TRANSPARENT, width: int = 0, radius: int = 16) -> StyleBoxFlat:
	return ShopUiStyle.box(color,border,width,radius)

func _label(text: String, size: int = 26, color: Color = CREAM) -> Label:
	var label = Label.new(); label.text = text
	label.add_theme_font_override("font",bold_font if size>=30 else regular_font)
	label.add_theme_color_override("font_shadow_color",Color(0.04,0.08,0.05,0.7))
	label.add_theme_constant_override("shadow_offset_y",1)
	label.add_theme_font_size_override("font_size",size); label.add_theme_color_override("font_color",color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _wrap(text: String, size: int = 26, color: Color = CREAM) -> Label:
	var label = _label(text,size,color); label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label

func _button(text: String, callback: Callable, primary: bool = false, height: int = ShopUiStyle.TOUCH) -> Button:
	var b = Button.new(); b.text = text; b.custom_minimum_size.y = height
	b.add_theme_font_size_override("font_size",28)
	b.add_theme_color_override("font_color",INK if primary else CREAM)
	b.add_theme_color_override("font_hover_color",INK if primary else CREAM)
	b.add_theme_color_override("font_pressed_color",INK if primary else CREAM)
	b.add_theme_color_override("font_disabled_color",Color("888c7b"))
	b.add_theme_stylebox_override("normal",_style(GOLD if primary else Color("344c40"),Color("7b8765"),1))
	b.add_theme_stylebox_override("hover",_style(Color("f5dca6") if primary else Color("42614e"),GOLD,2))
	b.add_theme_stylebox_override("pressed",_style(Color("cfa655") if primary else Color("24392f"),GOLD,2))
	b.add_theme_stylebox_override("disabled",_style(Color("2b352d"),Color("525b4c"),1))
	b.add_theme_stylebox_override("focus",_style(Color(0,0,0,0),GOLD,2))
	b.mouse_filter=Control.MOUSE_FILTER_PASS
	b.pressed.connect(func():
		if not input_locked and Time.get_ticks_msec()>=gesture_block_until and ShopScroll.may_click(b): callback.call()
	); return b

func _texture(texture: Texture2D, side: int) -> TextureRect:
	var image = TextureRect.new(); image.texture = texture; image.custom_minimum_size = Vector2(side,side)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE; return image

func _panel(parent: Node, color: Color = Color("263e33")) -> VBoxContainer:
	var panel = PanelContainer.new(); panel.add_theme_stylebox_override("panel",_style(color,Color("58654d"),1))
	parent.add_child(panel)
	var box = VBoxContainer.new(); box.add_theme_constant_override("separation",4); panel.add_child(box); return box

func _clear(node: Node) -> void:
	for child in node.get_children(): node.remove_child(child); child.queue_free()

func _render() -> void:
	if not is_instance_valid(content): return
	var view_key: String="home" if on_home or game.run().is_empty() else str(game.run().phase)+":"+str(game.run().action_seq)
	if is_instance_valid(main_scroll): main_scroll_position=main_scroll.scroll_vertical if rendered_key==view_key else 0
	rendered_key=view_key;main_scroll=null
	_clear(content)
	content.custom_minimum_size.y=0
	if is_instance_valid(atmosphere): atmosphere.reduced=game.data.settings.get("reduce_motion",false)
	content.custom_minimum_size.x = minf(508,get_viewport_rect().size.x-24)
	if on_home: _home(); return
	if game.run().is_empty(): on_home = true; _home(); return
	_hud()
	match game.run().phase:
		"INITIAL_SUPPORT", "DAY_START": _support_screen()
		"SELL", "BUY": _trade_screen()
		"DAY_END": _day_summary()
		"RESULT": _result_screen()
	_layout_main()

func _changed() -> void:
	if capturing_action: return
	if view_run_id!=str(game.run().get("id","")): _reset_run_view()
	if is_instance_valid(transitions):
		if transitions.active: transitions.finish(false)
		transitions.last_key="" # A restored earlier backup starts a new presentation history.
	input_locked=false
	_apply_changed()

func _apply_changed() -> void:
	selected_support="";support_scroll_position=0
	if not game.last_feedback.get("preserve_selection",false) or not selected in game.run().get("buy_offers",[]): selected=""
	selected_replacement=""
	feedback.settings=game.data.settings
	_close_modal()
	_render()
	_suppress_portrait()

func _suppress_portrait() -> void:
	if not is_instance_valid(transitions) or not transitions.active or transitions.settings.get("reduce_motion",false): return
	if transitions.event.value.new_customer and not transitions.event.value.closing:
		var portrait=content.find_child("CustomerPortrait",true,false)
		if portrait is CanvasItem: portrait.modulate.a=0

func _anchors() -> Dictionary:
	var screen: Vector2=get_viewport_rect().size
	var result: Dictionary={"item":screen*Vector2(0.5,0.55),"customer":screen*Vector2(0.5,0.23),"cash":screen*Vector2(0.3,0.08),"inventory":screen*Vector2(0.75,0.3)}
	for key in ["item","customer","cash","inventory"]:
		var target=content.find_child({"item":"Offer_"+selected,"customer":"CustomerPortrait","cash":"CashLabel","inventory":"InventoryAnchor"}[key],true,false)
		if target is Control: result[key]=target.get_global_rect().get_center()
	# Scrolled confirmation dialogs use an on-screen source, never off-screen list coordinates.
	var shelf=content.find_child("SynergyShelf",true,false)
	if shelf is Control and shelf.get_global_rect().position.y>=0 and shelf.get_global_rect().end.y<screen.y: result.inventory=shelf.get_global_rect().get_center()
	if is_instance_valid(modal): result.item=screen*Vector2(0.5,0.35)
	return result

func _display_cash(cash: int) -> void:
	var label=content.find_child("CashLabel",true,false)
	if label is Label: label.text="%sG · %d/5일" % [_money(cash),game.run().day]
	var goal=content.find_child("GoalLabel",true,false)
	if goal is Label: goal.text="목표 달성 중" if cash>=25000 else "목표까지 %sG" % _money(25000-cash)

func _display_arrival(progress: float, time: float, swap_time: float) -> void:
	if not transitions.active or transitions.settings.get("reduce_motion",false): return
	if time-swap_time>=0.035:
		var positions: Dictionary=_anchors()
		for key in ["customer","inventory","cash"]: transitions.stage.anchors[key]=positions[key]
	var offers: Array=content.find_children("Offer_*","Button",true,false)
	for i in range(offers.size()):
		offers[i].modulate.a=clampf((time-swap_time-i*0.04)/0.07,0,1) if progress<1 else 1

func _act(action: Callable) -> void:
	if input_locked: return
	input_locked=true;capturing_action=true
	game.last_feedback={};game.last_presentation={};game.business_error=""
	feedback.clear()
	var anchors: Dictionary=_anchors()
	var ok: bool=action.call()
	capturing_action=false
	if ok and not game.last_presentation.is_empty():
		if transitions.begin(ShopActionPresentation.new(game.last_presentation),anchors,game.data.settings):
			_suppress_portrait()
			return
	_apply_changed();input_locked=false
	if not ok: feedback.play(game.business_error if not game.business_error.is_empty() else "진행 상태를 다시 확인해 주세요.")

func _home() -> void:
	ShopNavigationView.home(self)

func _new_game() -> void:
	ShopNavigationView.request(self)

func _reset_run_view() -> void:
	if is_instance_valid(transitions):
		transitions.finish(false);transitions.last_key=""
	for sc in find_children("*","ScrollContainer",true,false):
		if sc is ShopScroll: sc.cancel_gesture()
	feedback.clear();_close_modal(false)
	selected="";selected_support="";selected_replacement=""
	inventory_family="";inventory_order=0;inventory_scroll=0;inventory_anchor={}
	management_tab="inventory";management_scroll={"order":0,"clear":0,"synergy":0}
	selected_order_family="";selected_clear="";show_store_effects=false
	selected_contract="";selected_featured="";business_scroll=0;feature_scroll=0
	main_scroll_position=0;support_scroll_position=0;rendered_key="";gesture_block_until=0
	view_run_id=str(game.run().get("id",""))

func _hud() -> void:
	var run: Dictionary=game.run()
	var row=HBoxContainer.new(); content.add_child(row)
	var box=VBoxContainer.new(); box.size_flags_horizontal=Control.SIZE_EXPAND_FILL; box.add_theme_constant_override("separation",0); row.add_child(box)
	var cash_label=_label("%sG · %d/5일" % [_money(run.cash),run.day],30,GOLD);cash_label.name="CashLabel";box.add_child(cash_label)
	var goal_label=_label("목표 달성 중" if run.cash>=25000 else "목표까지 %sG" % _money(25000-run.cash),26,MUTED);goal_label.name="GoalLabel";box.add_child(goal_label)
	var menu=_button("메뉴",_settings,false,76); menu.custom_minimum_size.x=90; row.add_child(menu);row.set_meta("dock","top")
	if not game.saver.last_error.is_empty(): content.add_child(_label("저장 실패 · 메뉴에서 백업",26,RED))

func _support_screen() -> void:
	ShopSupportView.screen(self)

func _trade_screen() -> void:
	var run: Dictionary=game.run(); var selling: bool=run.phase=="SELL"; var customer: Dictionary=game.customer()
	ShopTradeView.customer_panel(self,run,customer,selling)
	var phase_row=HBoxContainer.new(); phase_row.set_meta("dock","top");content.add_child(phase_row)
	var title_text: String="상품 판매" if selling else "매입 · 남은 판매 %d회" % ShopBuildImpact.remaining(run)
	if not selling and run.management.offer_mode=="ordered": title_text=ShopCatalog.FAMILIES[run.management.offer_family]+" 발주"
	var title=_label(title_text,28,GOLD); title.size_flags_horizontal=Control.SIZE_EXPAND_FILL; phase_row.add_child(title)
	var inventory=_button("보유 %d/%d" % [ShopRunState.total(run),ShopRunState.capacity(run)],_inventory,false,76)
	inventory.name="InventoryAnchor";inventory.add_theme_font_size_override("font_size",26); inventory.custom_minimum_size.x=180; phase_row.add_child(inventory)
	if ShopBusiness.enabled(run) and int(run.day)>1: ShopBusinessView.bar(self,content)
	else: ShopSynergyView.shelf(self,content)
	var chain: String=ShopSupportView.chain_status(run)
	if not chain.is_empty(): content.add_child(_wrap(chain,26,GREEN))
	var offers: Array=run.sale_offers if selling else run.buy_offers
	for id in offers: _item_row(id,selling,content)
	if offers.is_empty(): content.add_child(_wrap("현재 매입 가능한 상품이 없어요. 매입 없이 넘어가세요."))
	ShopTradeView.selection(self)
	var action_row=HBoxContainer.new();action_row.set_meta("dock","bottom"); content.add_child(action_row)
	var remaining: int=int(run.sale_rerolls if selling else run.buy_rerolls); var cost: int=ShopPrices.reroll(run)
	var reroll=_button("재입고 %dG" % cost if remaining else "재입고 완료",func(): _act(func(): return game.reroll(int(run.action_seq))),false,76)
	reroll.custom_minimum_size.x=190; reroll.add_theme_font_size_override("font_size",26); reroll.disabled=remaining==0 or int(run.cash)<cost; action_row.add_child(reroll)
	if remaining>0 and int(run.cash)<cost: reroll.text="재입고\n%dG 부족" % (cost-int(run.cash))
	var full: bool=not selling and ShopRunState.total(run)>=ShopRunState.capacity(run)
	var confirm=_button("판매 확정" if selling else "교체 후 매입" if full else "매입 확정",_confirm_trade,true,76); confirm.name="ConfirmTrade";confirm.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	confirm.disabled=selected.is_empty() or (not selling and (ShopPrices.buy(run,selected)>int(run.cash) or int(run.inventory.get(selected,0))>=3)); action_row.add_child(confirm)
	if not selling:
		var skip=_button("매입 없이 다음 손님",func(): _act(func(): return game.skip_buy(int(run.action_seq))),false,76)
		skip.set_meta("dock","bottom");content.add_child(skip)
	if get_viewport_rect().size.y>=1130:
		var conditions: Array=ShopInsights.conditions(run)
		content.add_child(_wrap(conditions[0].text if not conditions.is_empty() else ShopCatalog.condition_text(run.condition),26,MUTED))


func _item_row(id: String, selling: bool, parent: Node, callback: Callable = Callable()) -> void:
	ShopTradeView.item_row(self,id,selling,parent,callback)

func _confirm_trade() -> void:
	if selected.is_empty(): return
	var id: String = selected
	var seq: int = int(game.run().action_seq)
	if game.run().phase == "SELL": _act(func(): return game.sell(id,seq))
	elif ShopRunState.total(game.run()) >= ShopRunState.capacity(game.run()): _replacement(id,seq)
	else: _act(func(): return game.buy(id,seq))

func _popup(title: String, on_close: Callable = Callable(), preferred_height: float=910) -> VBoxContainer:
	_close_modal(false)
	modal_height=preferred_height
	var dim = ColorRect.new(); dim.name="Dim"; dim.color=Color(0.02,0.05,0.03,0.85)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); overlay.add_child(dim)
	var center = CenterContainer.new(); center.name="Center"; center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); overlay.add_child(center)
	modal = PanelContainer.new(); modal.custom_minimum_size=Vector2(minf(508,get_viewport_rect().size.x-24),minf(modal_height,get_viewport_rect().size.y-24))
	modal.add_theme_stylebox_override("panel",_style(Color("22392e"),GOLD,2,20)); center.add_child(modal)
	var outer = VBoxContainer.new(); outer.add_theme_constant_override("separation",10); modal.add_child(outer)
	modal_header=VBoxContainer.new();outer.add_child(modal_header)
	modal_header.add_child(_label(title,34,GOLD))
	var scroll=ShopScroll.new();scroll.view=self;scroll.name="ModalScroll";modal_scroll=scroll;scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;outer.add_child(scroll)
	var body = VBoxContainer.new(); body.size_flags_horizontal=Control.SIZE_EXPAND_FILL; body.add_theme_constant_override("separation",12); scroll.add_child(body)
	modal_footer=HBoxContainer.new();outer.add_child(modal_footer)
	var close_button=_button("보유 목록으로" if on_close.is_valid() else "닫기",on_close if on_close.is_valid() else _close_modal,false,76)
	close_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;modal_footer.add_child(close_button)
	ShopUiStyle.reveal(modal,game.data.settings)
	return body

func _close_modal(remember: bool=true) -> void:
	if remember and is_instance_valid(modal_scroll):
		match str(modal_scroll.name):
			"BusinessScroll": business_scroll=modal_scroll.scroll_vertical
			"FeaturedScroll": feature_scroll=modal_scroll.scroll_vertical
			"InventoryScroll": inventory_scroll=modal_scroll.scroll_vertical;inventory_anchor=modal_scroll.bookmark()
			"SynergyScroll": management_scroll.synergy=modal_scroll.scroll_vertical
			"ManagementScroll": management_scroll[management_tab]=modal_scroll.scroll_vertical
	if is_instance_valid(overlay): _clear(overlay)
	modal = null; modal_scroll=null; modal_footer=null;modal_header=null

func _message(title: String, text: String) -> void:
	var body = _popup(title,Callable(),430); body.add_child(_wrap(text))

func _item_detail(id: String, selling: bool) -> void:
	ShopTradeView.detail(self,id,selling)

func _inventory() -> void:
	match management_tab:
		"synergy": ShopSynergyView.open(self)
		"order", "clear": ShopManagementView.open(self,management_tab)
		_: ShopInventoryView.open(self)

func _replacement(id: String, seq: int) -> void:
	selected_replacement=""
	var body = _popup("빈자리를 만들어요")
	body.add_child(_wrap("%s 매입: %dG\n버릴 상품 1개를 고른 뒤 확정하세요.\n닫으면 지출·상품 변화가 없어요." % [ShopCatalog.item(id).name,ShopPrices.buy(game.run(),id)]))
	for owned in game.run().inventory:
		var item: Dictionary = ShopCatalog.item(owned)
		var b = _button("%s ×%d 교체" % [item.name,game.run().inventory[owned]],func(): _replacement_confirm(id,owned,seq))
		b.disabled=not ShopRunState.removable(game.run(),owned); body.add_child(b)
	body.add_child(_wrap("마지막 반복 판매 상품은 보존해요. 처분 보상은 없어요.",26,MUTED))

func _replacement_confirm(id: String, old: String, seq: int) -> void:
	selected_replacement=old
	var body=_popup("교체 확인")
	body.add_child(_wrap("%s 1개 처분 → %s 1개 매입\n처분 보상 0G · 취소하면 변화 없음" % [ShopCatalog.item(old).name,ShopCatalog.item(id).name],28))
	ShopTradeView.impact_details(self,body,id,old)
	modal_footer.add_child(_button("교체하고 매입",func(): _act(func(): return game.buy(id,seq,old)),true))
	body.add_child(_button("다른 상품 고르기",func(): _replacement(id,seq)))

func _day_summary() -> void:
	var run: Dictionary = game.run()
	var box = _panel(content)
	box.add_child(_label("%d일차 영업 마감" % run.day,40,GOLD))
	box.add_child(_wrap("오늘 현금 변화 %s%dG" % ["+" if run.day_summary.change>=0 else "",run.day_summary.change],32))
	_stats(box,run.day_summary,run.day_summary.get("service_stats",ShopManagement.stats()))
	ShopBusinessView.summary(self,box,run.day_summary.get("business_stats",{}))
	_ledger(box,run.day_summary.get("ledger",ShopLedger.blank(true)))
	box.add_child(_wrap("마감 보너스 %dG 포함" % run.day_summary.day_bonus,26,GREEN))
	var next=_button("내일 영업 준비",func(): _act(func(): return game.next_day(int(run.action_seq))),true);next.set_meta("dock","bottom");content.add_child(next)
	var review=_button("보유 조합 돌아보기",_inventory);review.set_meta("dock","bottom");content.add_child(review)
	ShopSynergyView.summary(self,box)

func _stats(parent: Node, stats: Dictionary, details: Dictionary = {}) -> void:
	for entry in [["상품 판매",stats.get("sales",0)],["상품 매입",stats.get("buys",0)],["운영비",int(stats.get("rerolls",0))+int(stats.get("services",0))],["추가 수익",stats.get("bonuses",0)]]:
		var row=HBoxContainer.new(); parent.add_child(row)
		var name_label=_label(entry[0]); name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(name_label); row.add_child(_label("%s%sG" % ["−" if entry[0] in ["상품 매입","운영비"] else "+",_money(entry[1])],28,GOLD))
	var detail_button: Button=_button("적중 %d회 · 운영비 상세" % stats.get("perfect",0),func(): ShopManagementView.expenses(self,stats,details),false,76)
	detail_button.name="ExpenseDetails";parent.add_child(detail_button)

func _result_screen() -> void:
	var result: Dictionary = game.run().result
	var box = _panel(content)
	box.add_child(_label("한몫 해냈다!" if result.get("success",false) else "가게의 기록",38,GOLD))
	box.add_child(_wrap("중도 마감 · 재고 미정산" if result.get("abandoned",false) else "목표 달성 · 재고 미정산" if result.get("success",false) else "목표 미달 · 재고 미정산",28))
	box.add_child(_label("최종 현금 %sG" % _money(result.cash),38,CREAM))
	_stats(box,result.stats,result.get("service_stats",ShopManagement.stats()))
	ShopBusinessView.record(self,box,result.get("business_snapshot",null))
	_ledger(box,result.get("ledger",ShopLedger.blank(true)))
	ShopSynergyView.summary(self,box)
	var restart=_button("새 게임 시작",_new_game,true);restart.set_meta("dock","bottom");content.add_child(restart)
	var row=HBoxContainer.new();row.set_meta("dock","bottom"); content.add_child(row)
	var inventory=_button("보유 조합",_inventory); inventory.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(inventory)
	var supports=_button("선택 지원",func(): ShopSupportView.record(self,_popup("선택한 지원"),result.get("support_snapshot",null)));supports.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(supports)
	var home=_button("홈으로",func(): on_home=true; _render()); home.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(home)

func _collection() -> void:
	var body = _popup("상품 도감 %d/%d" % [game.data.profile.discovered.size(),ShopCatalog.items.size()])
	body.add_child(_wrap("매입 후보에 등장하거나 보유하면 발견돼요.\n발견 여부로 매입 후보를 잠그지 않아요.",26,MUTED))
	for id in ShopCatalog.items:
		var item: Dictionary = ShopCatalog.item(id)
		var card=_panel(body); var row=HBoxContainer.new(); card.add_child(row)
		if id in game.data.profile.discovered:
			row.add_child(_texture(ShopArt.icon(item.icon),82))
			var text=VBoxContainer.new(); text.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(text)
			text.add_child(_label(item.name,30,GOLD))
			var context: Dictionary=game.run() if not game.run().is_empty() else ShopRunState.new_run(0)
			text.add_child(_wrap(ShopItemRules.description(context,id)))
			card.add_child(_button("효과·관련 장비",func(): ShopSynergyView.item_detail(self,id,_collection)))
			card.add_child(_wrap("%s · %s · %s" % [ShopCatalog.FAMILIES[item.family],ShopCatalog.RARITIES[int(item.rarity)],"1회용" if item.consumable else "반복 판매"],26,MUTED))
		else: card.add_child(_label("미발견 · %s 상품" % ShopCatalog.FAMILIES[item.family],28,MUTED))

func _records() -> void:
	var body=_popup("최근 영업 기록")
	body.add_child(_label("최고 현금 %sG" % _money(game.data.profile.best),32,GOLD))
	if game.data.profile.records.is_empty(): body.add_child(_wrap("영업을 마치면 기록이 남아요."))
	for record in game.data.profile.records:
		var box=_panel(body)
		box.add_child(_label("%s · %sG" % ["중도 마감" if record.get("abandoned",false) else "목표 달성" if record.get("success",false) else "영업 완료",_money(record.cash)],30,GOLD))
		_stats(box,record.stats,record.get("service_stats",ShopManagement.stats()))
		ShopBusinessView.record(self,box,record.get("business_snapshot",null))
		_ledger(box,record.get("ledger",ShopLedger.blank(true)))
		ShopSupportView.record(self,box,record.get("support_snapshot",null))
		ShopSynergyView.record(self,box,record.get("build_snapshot",null))

func _settings() -> void:
	ShopNavigationView.menu(self)

func _help() -> void:
	var body=_popup("작은 상점 설명서")
	for line in ["① 손님의 말을 읽고 상품을 골라요. 고른 상품의 거래 수령액을 확인한 뒤 확정해요.","② 반복 판매 상품은 팔아도 남아요. ‘1회용’만 한 개 사라져요.","③ 판매 뒤 손님의 반응을 보며 매물 하나를 사거나, 매입 없이 넘어가요.","④ 상품을 모으면 보유 수량·종류·중첩으로 조합이 강해져요. 카드를 고른 뒤 금액 줄을 눌러 자세히 봐요.","⑤ 재입고는 판매 60G, 매입 100G부터. 손님마다 각각 한 번, 기존 후보도 다시 나올 수 있어요.","⑥ 5일 50손님을 마치고 현금 25,000G면 성공! 중간에 목표를 넘겨도 끝까지 영업해요."]:
		body.add_child(_wrap(line,28))

func _abandon_confirm() -> void:
	var seq: int = int(game.run().action_seq)
	var body=_popup("이번 영업을 마칠까요?")
	body.add_child(_wrap("현재 영업은 종료되고 중도 마감 기록이 남아요. 도감과 이전 기록은 유지돼요.",28,RED))
	modal_footer.add_child(_button("이번 영업 종료",func(): on_home=false; _act(func(): return game.abandon(seq)),true))

func _export_backup() -> void:
	var raw: String = JSON.stringify(game.data,"\t")
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(raw.to_utf8_buffer(),"hanmok-shop-backup.json","application/json")
		_message("백업 내보내기","백업 파일 다운로드를 시작했어요. 기기의 다운로드 폴더에서 확인해 주세요.")
	else:
		var file=FileAccess.open("user://hanmok-shop-backup.json",FileAccess.WRITE)
		if file: file.store_string(raw); file.close(); _message("백업 내보내기",ProjectSettings.globalize_path("user://hanmok-shop-backup.json"))
		else: _message("내보내기 실패","파일을 쓸 수 없어요.")

func _import_screen() -> void:
	var body=_popup("백업 가져오기")
	body.add_child(_wrap("JSON 백업 내용을 붙여넣어 주세요. 검증 후 현재 저장 전체를 교체해요. 잘못된 파일은 적용하지 않아요.",26,RED))
	var input=TextEdit.new(); input.custom_minimum_size=Vector2(0,240); input.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY; input.placeholder_text="백업 JSON 붙여넣기"; body.add_child(input)
	if OS.has_feature("web"):
		body.add_child(_button("기기에서 백업 파일 선택",func():
			JavaScriptBridge.eval("(()=>{const i=document.createElement('input');i.type='file';i.accept='.json,application/json';i.onchange=()=>{const f=i.files[0];if(f&&f.size<=2000000){f.text().then(t=>window.hanmokImport=t)}};i.click()})()")
			_poll_import_file(input)
		))
	body.add_child(_button("검증하고 저장 교체",func():
		var error: String = game.import_backup(input.text)
		if error.is_empty(): on_home=false; _render(); _message("복구 완료","백업의 상품·현금·현재 후보를 복구했어요.")
		else: _message("복구하지 않았어요",error)
	,true))

func _poll_import_file(input: TextEdit) -> void:
	for _attempt in range(120):
		await get_tree().create_timer(0.5).timeout
		if not is_instance_valid(input): return
		var value = JavaScriptBridge.eval("(()=>{const t=window.hanmokImport||'';window.hanmokImport='';return t})()")
		if value != null and not str(value).is_empty(): input.text=str(value); return

func _money(value: int) -> String:
	var digits: String = str(value)
	var result: String = ""
	for i in range(digits.length()):
		if i>0 and (digits.length()-i)%3==0: result += ","
		result += digits[i]
	return result


func _ledger(parent: Node, ledger: Dictionary) -> void:
	var top: Array=ShopLedger.top(ledger)
	if top.is_empty():
		parent.add_child(_wrap("상세 거래 기록 없음 · 업데이트 이전" if ledger.partial else "아직 상품 판매 기록이 없어요.",26,MUTED)); return
	parent.add_child(_label("거래 수령액 상위 · " + ("업데이트 이후 집계" if ledger.partial else "판매+적중금"),26,GOLD))
	for id in top:
		parent.add_child(_label("%s · %d회 · %sG" % [ShopCatalog.item(id).name,ledger.counts[id],_money(ledger.receipts[id])],26,CREAM))
	if not ledger.best.is_empty(): parent.add_child(_wrap("최고 거래 %s %sG · %s" % [ShopCatalog.item(ledger.best.id).name,_money(ledger.best.amount),ledger.best.taste],26,GREEN))

func _layout_main() -> void:
	content.custom_minimum_size.y=get_viewport_rect().size.y-24
	if not on_home and game.run().phase in ["INITIAL_SUPPORT","DAY_START"]: return
	var children: Array=content.get_children()
	for child in children: content.remove_child(child)
	var header=VBoxContainer.new();header.add_theme_constant_override("separation",4);content.add_child(header)
	main_scroll=ShopScroll.new();main_scroll.view=self;main_scroll.name="MainScroll";content.add_child(main_scroll)
	var body=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",6);main_scroll.add_child(body)
	var footer=VBoxContainer.new();footer.add_theme_constant_override("separation",4);content.add_child(footer)
	for child in children:
		match str(child.get_meta("dock","")):
			"top": header.add_child(child)
			"bottom": footer.add_child(child)
			_: body.add_child(child)
	if on_home: body.alignment=BoxContainer.ALIGNMENT_CENTER
	main_scroll.set_deferred("scroll_vertical",main_scroll_position)

func _process(delta: float) -> void:
	if not diagnostic: return
	diagnostic_clock+=delta
	if diagnostic_clock<0.10: return
	diagnostic_clock=0
	var container: Control=modal if is_instance_valid(modal) else content
	var scrolls: Array=[];var buttons: Array=[];var labels: Array=[]
	for sc in container.find_children("*","ScrollContainer",true,false):
		var r: Rect2=sc.get_global_rect()
		scrolls.append({"name":str(sc.name),"value":sc.scroll_vertical,"max":maxf(0,sc.get_v_scroll_bar().max_value-sc.get_v_scroll_bar().page),"x":r.position.x,"y":r.position.y,"w":r.size.x,"h":r.size.y})
	for b in container.find_children("*","Button",true,false):
		var r: Rect2=b.get_global_rect()
		var parent: Node=b.get_parent();var scroll_name: String=""
		while parent and parent!=container:
			if parent is ScrollContainer: scroll_name=str(parent.name);break
			parent=parent.get_parent()
		buttons.append({"scroll":scroll_name,"name":str(b.name),"text":b.text,"x":r.get_center().x,"y":r.get_center().y,"w":r.size.x,"h":r.size.y,"disabled":b.disabled})
	# Diagnostic mirrors rendered text only; no hidden customer/rule data is published.
	for label in container.find_children("*","Label",true,false):
		var r: Rect2=label.get_global_rect()
		labels.append({"name":str(label.name),"text":label.text,"x":r.position.x,"y":r.position.y,"w":r.size.x,"h":r.size.y})
	var snapshot: Dictionary={"canvas":[get_viewport_rect().size.x,get_viewport_rect().size.y],"scrolls":scrolls,"buttons":buttons,"labels":labels,"selected":selected,"support":selected_support,"locked":input_locked}
	JavaScriptBridge.eval("document.getElementById('canvas').dataset.hanmokUi="+JSON.stringify(JSON.stringify(snapshot)))
