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
var game: ShopRunController
var feedback: ShopFeedback
var content: VBoxContainer
var overlay: Control
var selected: String = ""
var selected_replacement: String = ""
var on_home: bool = true
var input_locked: bool = false
var modal: PanelContainer
var notice_text: String = ""
var last_view_size: Vector2

func _ready() -> void:
	regular_font = FontVariation.new(); regular_font.base_font = FONT; regular_font.variation_opentype = {2003265652:550.0}
	bold_font = FontVariation.new(); bold_font.base_font = FONT; bold_font.variation_opentype = {2003265652:700.0}
	theme = Theme.new(); theme.default_font = regular_font; theme.default_font_size = 26
	game = ShopRunController.new()
	game.changed.connect(_changed)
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
	content.add_theme_constant_override("separation",6); center.add_child(content)
	overlay = Control.new(); overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(overlay)
	last_view_size = get_viewport_rect().size
	get_viewport().size_changed.connect(_resize)
	_render()
	if not game.saver.recovery_notice.is_empty(): _message("저장 복구",game.saver.recovery_notice)
	elif not game.saver.last_error.is_empty(): _message("기기 저장 안내",game.saver.last_error)

func _resize() -> void:
	if last_view_size == get_viewport_rect().size: return
	last_view_size = get_viewport_rect().size
	_render()

func _style(color: Color, border: Color = Color.TRANSPARENT, width: int = 0, radius: int = 16) -> StyleBoxFlat:
	var box = StyleBoxFlat.new(); box.bg_color = color
	box.border_color = border; box.set_border_width_all(width); box.set_corner_radius_all(radius)
	box.content_margin_left = 14; box.content_margin_right = 14; box.content_margin_top = 8; box.content_margin_bottom = 8
	return box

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

func _button(text: String, callback: Callable, primary: bool = false, height: int = 76) -> Button:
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
	b.pressed.connect(callback); return b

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
	_clear(content)
	content.custom_minimum_size.x = minf(508,get_viewport_rect().size.x-24)
	if on_home: _home(); return
	if game.run().is_empty(): on_home = true; _home(); return
	_hud()
	match game.run().phase:
		"INITIAL_SUPPORT", "DAY_START": _support_screen()
		"SELL", "BUY": _trade_screen()
		"DAY_END": _day_summary()
		"RESULT": _result_screen()

func _changed() -> void:
	selected = ""; selected_replacement = ""
	feedback.settings = game.data.settings
	_close_modal()
	_render()

func _act(action: Callable) -> void:
	if input_locked: return
	input_locked = true
	game.last_feedback = {}
	var ok: bool = action.call()
	if ok and not game.last_feedback.is_empty(): feedback.play(game.last_feedback.text,game.last_feedback.kind)
	if not ok: feedback.play("진행 상태를 다시 확인해 주세요.")
	await get_tree().create_timer(0.12 if game.data.settings.fast else 0.3).timeout
	input_locked = false

func _home() -> void:
	var eyebrow = _label("작은 가게, 커다란 한몫",28,GOLD); eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; content.add_child(eyebrow)
	var title = _label("한몫상점",76,CREAM); title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; content.add_child(title)
	var portraits = HBoxContainer.new(); portraits.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in [0,2,7]: portraits.add_child(_texture(ShopArt.portrait(i),142))
	content.add_child(portraits)
	var card = _panel(content,Color(0.12,0.2,0.16,0.94))
	card.add_child(_wrap("팔아서 벌고, 사서 조합하고.",32,GOLD))
	card.add_child(_wrap("5일 · 50명의 손님\n마지막에 현금 25,000G를 남겨보세요."))
	card.add_child(_wrap("일반 상품은 팔아도 남아요.\n1회용 상품만 한 개씩 소모돼요.",26,MUTED))
	if not game.run().is_empty() and game.run().phase != "RESULT":
		content.add_child(_button("이어 하기 · %d일차 %sG" % [game.run().day,_money(game.run().cash)],func(): on_home=false; _render(),true))
	else:
		content.add_child(_button("가게 열기",func(): _new_game(),true))
	var row = HBoxContainer.new(); content.add_child(row)
	for pair in [["상품 도감",_collection],["기록",_records],["설정",_settings]]:
		var b = _button(pair[0],pair[1]); b.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(b)
	var footer = _label("최고 현금 %sG  ·  PATCH 01 / v0.1.0" % _money(game.data.profile.best),24,MUTED)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; content.add_child(footer)

func _new_game() -> void:
	on_home = false
	game.start()
	feedback.play("가게 문을 열었어요.","day")

func _hud() -> void:
	var row = HBoxContainer.new(); row.add_theme_constant_override("separation",12); content.add_child(row)
	var box = VBoxContainer.new(); box.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(box)
	var run: Dictionary = game.run()
	box.add_child(_label("한몫상점  /  %d일차" % run.day,26,MUTED))
	box.add_child(_label("%s G" % _money(run.cash),42,GOLD))
	var menu = _button("메뉴",_settings,false,76); menu.custom_minimum_size.x=102; row.add_child(menu)
	var progress = ProgressBar.new(); progress.custom_minimum_size.y=8; progress.max_value=25000; progress.value=mini(run.cash,25000); progress.show_percentage=false
	progress.add_theme_stylebox_override("background",_style(Color("354536"),Color.TRANSPARENT,0,4))
	progress.add_theme_stylebox_override("fill",_style(GOLD,Color.TRANSPARENT,0,4)); content.add_child(progress)
	var goal = _label("목표 25,000G · %s" % ("최종 정산까지 계속 영업" if run.cash >= 25000 else "현금 %sG 더 모으기" % _money(25000-run.cash)),24,MUTED)
	content.add_child(goal)
	if not game.saver.last_error.is_empty(): content.add_child(_wrap("저장 실패 · 설정에서 백업 내보내기",26,RED))

func _support_screen() -> void:
	var run: Dictionary = game.run()
	var box = _panel(content)
	box.add_child(_label("시작할 방향을 골라요" if run.phase == "INITIAL_SUPPORT" else "%d일차 영업 준비" % run.day,32,GOLD))
	box.add_child(_wrap(ShopCatalog.condition_text(run.condition),26,MUTED))
	box.add_child(_wrap("하나를 골라 시작합니다." if run.phase == "INITIAL_SUPPORT" else "운영 지원은 끝까지 유지돼요."))
	for id in run.support_offers:
		var support: Dictionary = ShopCatalog.support(id)
		var b = _button("",func(): _act(func(): return game.choose_support(id,int(run.action_seq))),false,154)
		b.name="Support_"+id
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT; content.add_child(b)
		var margin = MarginContainer.new(); margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left",10); margin.add_theme_constant_override("margin_right",10); margin.add_theme_constant_override("margin_top",10); margin.add_theme_constant_override("margin_bottom",10)
		margin.mouse_filter=Control.MOUSE_FILTER_IGNORE; b.add_child(margin)
		var row = HBoxContainer.new(); row.mouse_filter=Control.MOUSE_FILTER_IGNORE; margin.add_child(row)
		row.add_child(_texture(ShopArt.icon(support.icon),104))
		var text = VBoxContainer.new(); text.mouse_filter=Control.MOUSE_FILTER_IGNORE; text.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(text)
		text.add_child(_label(support.name,30,GOLD)); text.add_child(_wrap(support.description,26,CREAM))
	content.add_child(_wrap("같은 상품을 모으면 조합이 강해져요.\n매번 3종 중 한 상품을 골라 거래해요.",26,MUTED))

func _trade_screen() -> void:
	var run: Dictionary = game.run()
	var selling: bool = run.phase == "SELL"
	var customer: Dictionary = game.customer()
	var portrait_panel = PanelContainer.new(); portrait_panel.add_theme_stylebox_override("panel",_style(Color(0.12,0.2,0.16,0.92),Color("738264"),1)); content.add_child(portrait_panel)
	var customer_row = HBoxContainer.new(); customer_row.add_theme_constant_override("separation",10); portrait_panel.add_child(customer_row)
	customer_row.add_child(_texture(ShopArt.portrait(customer.icon),104 if selling else 64))
	var person = VBoxContainer.new(); person.size_flags_horizontal=Control.SIZE_EXPAND_FILL; customer_row.add_child(person)
	person.add_child(_label("%s · %s  (%d/10)" % [customer.name,customer.title,int(run.customer_index)+1],28,GOLD))
	person.add_child(_label("원함 %s  ×%s" % [ShopCatalog.SUBTYPES[customer.subtype],"1.7" if run.condition.id=="precise" else "1.4"],28,CREAM))
	if selling: person.add_child(_label("선호 %s · 기피 %s" % [ShopCatalog.FAMILIES[customer.like],ShopCatalog.FAMILIES[customer.dislike]],26,MUTED))
	if selling and get_viewport_rect().size.y >= 1040: person.add_child(_wrap(customer.line,26,MUTED))
	var phase_row = HBoxContainer.new(); phase_row.add_theme_constant_override("separation",8); content.add_child(phase_row)
	var phase_label = _label("판매할 상품" if selling else "매입할 상품",29,GOLD); phase_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL; phase_row.add_child(phase_label)
	var inventory = _button("보유 %d/%d" % [ShopRunState.total(run),ShopRunState.capacity(run)],_inventory,false,76)
	inventory.custom_minimum_size.x=194; phase_row.add_child(inventory)
	var offers: Array = run.sale_offers if selling else run.buy_offers
	for id in offers: _item_row(id,selling,content)
	if offers.is_empty(): content.add_child(_wrap("현재 매입 가능한 상품이 없어요.\n매입 없이 다음 손님을 맞아 주세요."))
	var choice_text: String = "상품을 골라 금액과 효과를 확인하세요."
	if not selected.is_empty() and selected in offers:
		if selling:
			var q: Dictionary = ShopPrices.sale(run,selected,customer)
			choice_text = "상세 · %sG 수령 / %s" % [_money(q.total),"1개 소모" if ShopCatalog.item(selected).consumable else "반복 판매"]
		else: choice_text = "상세 · %sG 지출 / %d → %d개" % [_money(ShopPrices.buy(run,selected)),int(run.inventory.get(selected,0)),int(run.inventory.get(selected,0))+1]
	var details = _button(choice_text,func():
		if selected.is_empty(): _help()
		else: _item_detail(selected,selling)
	,false,76)
	details.add_theme_font_size_override("font_size",26); content.add_child(details)
	var action_row = HBoxContainer.new(); content.add_child(action_row)
	var remaining: int = int(run.sale_rerolls if selling else run.buy_rerolls)
	var reroll_cost: int = ShopPrices.reroll(run)
	var reroll = _button("재입고 %dG" % reroll_cost if remaining else "재입고 완료",func(): _act(func(): return game.reroll(int(run.action_seq))),false,76)
	reroll.custom_minimum_size.x = 190; reroll.add_theme_font_size_override("font_size",26)
	reroll.disabled = remaining == 0 or int(run.cash)<reroll_cost; action_row.add_child(reroll)
	var confirm = _button("판매 확정" if selling else "매입 확정",_confirm_trade,true,76)
	confirm.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	confirm.disabled = selected.is_empty() or (not selling and ShopPrices.buy(run,selected)>int(run.cash))
	action_row.add_child(confirm)
	if not selling: content.add_child(_button("매입 없이 다음 손님",func(): _act(func(): return game.skip_buy(int(run.action_seq))),false,76))
	if selling and get_viewport_rect().size.y >= 1000:
		content.add_child(_label("판매·매입 재입고 각 1회 / 손님",26,MUTED))

func _item_row(id: String, selling: bool, parent: Node, callback: Callable = Callable()) -> void:
	var item: Dictionary = ShopCatalog.item(id)
	var run: Dictionary = game.run()
	var quote: Dictionary = ShopPrices.sale(run,id,game.customer()) if selling else {}
	var price: int = quote.total if selling else ShopPrices.buy(run,id)
	var press: Callable = callback if callback.is_valid() else func(): selected=id; feedback.play(""); _render()
	var b = _button("",press,false,108)
	b.name = "Offer_" + id
	if selected == id: b.add_theme_stylebox_override("normal",_style(Color("485e3e"),GOLD,3))
	parent.add_child(b)
	var margin = MarginContainer.new(); margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left",8); margin.add_theme_constant_override("margin_right",12); margin.add_theme_constant_override("margin_top",5); margin.add_theme_constant_override("margin_bottom",5)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(margin)
	var row = HBoxContainer.new(); row.add_theme_constant_override("separation",10); row.mouse_filter=Control.MOUSE_FILTER_IGNORE; margin.add_child(row)
	row.add_child(_texture(ShopArt.icon(item.icon),86))
	var text = VBoxContainer.new(); text.size_flags_horizontal=Control.SIZE_EXPAND_FILL; text.mouse_filter=Control.MOUSE_FILTER_IGNORE; text.add_theme_constant_override("separation",0); row.add_child(text)
	var first = HBoxContainer.new(); first.mouse_filter=Control.MOUSE_FILTER_IGNORE; text.add_child(first)
	var name_label = _label(item.name,28,CREAM); name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL; first.add_child(name_label)
	first.add_child(_label("%sG" % _money(price),31,GOLD if selling or price <= int(run.cash) else RED))
	var tag: String = "%s · %s" % [ShopCatalog.RARITIES[int(item.rarity)], "1회용" if item.consumable else "반복 판매"]
	if selling: tag += " · " + quote.taste
	else: tag += " · 보유 %d" % int(run.inventory.get(id,0))
	text.add_child(_label(tag,26,GREEN if selling and quote.perfect else MUTED))
	var summary: String = _short_effect(item)
	var detail = _label(summary,26,MUTED); detail.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS; detail.custom_minimum_size.x=10
	# The full effect is in the selected item sheet; keep three offers readable.
	detail.queue_free()

func _short_effect(item: Dictionary) -> String:
	return str(item.description).split(" · ")[0].replace("판매가 ","").replace("보유 ","").replace("서로 다른 ","종류별 ")

func _confirm_trade() -> void:
	if selected.is_empty(): return
	var id: String = selected
	var seq: int = int(game.run().action_seq)
	if game.run().phase == "SELL": _act(func(): return game.sell(id,seq))
	elif ShopRunState.total(game.run()) >= ShopRunState.capacity(game.run()): _replacement(id,seq)
	else: _act(func(): return game.buy(id,seq))

func _popup(title: String) -> VBoxContainer:
	_close_modal()
	var dim = ColorRect.new(); dim.name="Dim"; dim.color=Color(0.02,0.05,0.03,0.85)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); overlay.add_child(dim)
	var center = CenterContainer.new(); center.name="Center"; center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); overlay.add_child(center)
	modal = PanelContainer.new(); modal.custom_minimum_size=Vector2(minf(508,get_viewport_rect().size.x-24),0)
	modal.add_theme_stylebox_override("panel",_style(Color("22392e"),GOLD,2,20)); center.add_child(modal)
	var outer = VBoxContainer.new(); outer.add_theme_constant_override("separation",10); modal.add_child(outer)
	outer.add_child(_label(title,34,GOLD))
	var scroll = ScrollContainer.new(); scroll.custom_minimum_size=Vector2(472,minf(660,get_viewport_rect().size.y-210)); scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; outer.add_child(scroll)
	var body = VBoxContainer.new(); body.size_flags_horizontal=Control.SIZE_EXPAND_FILL; body.add_theme_constant_override("separation",12); scroll.add_child(body)
	outer.add_child(_button("닫기",_close_modal,false,76))
	return body

func _close_modal() -> void:
	if is_instance_valid(overlay): _clear(overlay)
	modal = null

func _message(title: String, text: String) -> void:
	var body = _popup(title); body.add_child(_wrap(text))

func _item_detail(id: String, selling: bool) -> void:
	var item: Dictionary = ShopCatalog.item(id)
	var body = _popup(item.name)
	body.add_child(_texture(ShopArt.icon(item.icon),150))
	body.add_child(_wrap("%s · %s / %s" % [ShopCatalog.RARITIES[int(item.rarity)],ShopCatalog.FAMILIES[item.family],ShopCatalog.SUBTYPES[item.subtype]],28,GOLD))
	body.add_child(_wrap(item.description,28))
	body.add_child(_wrap("판매 시 1개가 사라져요. 마지막 1개면 중첩도 사라져요." if item.consumable else "판매해도 상품과 중첩이 남아요.",26,GREEN))
	if selling:
		var q: Dictionary = ShopPrices.sale(game.run(),id,game.customer())
		for reason in q.reasons: body.add_child(_label(reason,26,MUTED))
		body.add_child(_label("최종 수령 %sG" % _money(q.total),34,GOLD))
		if q.future: body.add_child(_wrap("이번 판매 후 다음 판매에 +%dG를 예약해요." % q.future))
		if game.run().stacks.has(id): body.add_child(_label("현재 공유 중첩 %d" % game.run().stacks[id],26,GREEN))
	else:
		body.add_child(_label("실제 지출 %sG" % _money(ShopPrices.buy(game.run(),id)),32,GOLD))
		body.add_child(_wrap("보유 %d → %d개 · 같은 종류 최대 3개" % [int(game.run().inventory.get(id,0)),int(game.run().inventory.get(id,0))+1]))
		if ShopRunState.total(game.run())>=ShopRunState.capacity(game.run()):
			body.add_child(_wrap("창고가 가득 찼어요. 매입 확정에서 교체품을 먼저 골라요. 조합 변화는 교체품에 따라 달라져요.",26,RED))
		else:
			var changes: Array = ShopPrices.buy_changes(game.run(),id,game.customer())
			body.add_child(_wrap("현재 손님 기준 · 매입 직후 가격 비교\n다음 손님 취향은 달라져요.",26,MUTED))
			if changes.is_empty(): body.add_child(_wrap("기존 상품의 현재 가격 변화 없음"))
			for change in changes: body.add_child(_wrap("%s: %d → %dG" % [ShopCatalog.item(change.id).name,change.before,change.after],26,GREEN))

func _inventory() -> void:
	var body = _popup("보유 상품 · 조합")
	var run: Dictionary = game.run()
	body.add_child(_wrap("%d/%d칸 · 같은 종류 최대 3개\n중복 수량은 조합을 강화하고, 판매 후보 확률은 늘리지 않아요." % [ShopRunState.total(run),ShopRunState.capacity(run)],26,MUTED))
	var counts: Array = []
	for family in ShopCatalog.FAMILIES: counts.append("%s %d" % [ShopCatalog.FAMILIES[family],ShopEffects.metric(run,{"metric":"family","key":family})])
	body.add_child(_wrap(" / ".join(counts),28,GOLD))
	body.add_child(_wrap("오늘: " + ShopCatalog.condition_text(run.condition)))
	if not run.supports.is_empty():
		var names: Array=[]
		for id in run.supports: names.append(ShopCatalog.support(id).name)
		body.add_child(_wrap("운영 지원: " + " · ".join(names),26,GREEN))
	for id in run.inventory:
		var item: Dictionary = ShopCatalog.item(id)
		var card = _panel(body)
		var row = HBoxContainer.new(); card.add_child(row); row.add_child(_texture(ShopArt.icon(item.icon),82))
		var text = VBoxContainer.new(); text.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(text)
		text.add_child(_label("%s ×%d" % [item.name,run.inventory[id]],28,GOLD))
		text.add_child(_wrap(item.description))
		if run.stacks.has(id): card.add_child(_label("공유 중첩 %d · 추가 구매해도 유지" % run.stacks[id],26,GREEN))

func _replacement(id: String, seq: int) -> void:
	var body = _popup("빈자리를 만들어요")
	body.add_child(_wrap("%s 매입: %dG\n버릴 상품 1개를 고른 뒤 확정하세요.\n닫으면 지출·상품 변화가 없어요." % [ShopCatalog.item(id).name,ShopPrices.buy(game.run(),id)]))
	for owned in game.run().inventory:
		var item: Dictionary = ShopCatalog.item(owned)
		var b = _button("%s ×%d 교체" % [item.name,game.run().inventory[owned]],func(): _replacement_confirm(id,owned,seq))
		b.disabled=not ShopRunState.removable(game.run(),owned); body.add_child(b)
	body.add_child(_wrap("마지막 반복 판매 상품은 보존해요. 처분 보상은 없어요.",26,MUTED))

func _replacement_confirm(id: String, old: String, seq: int) -> void:
	var body = _popup("교체 확인")
	body.add_child(_wrap("%s 1개 처분 → %s 1개 매입\n지출 %dG · 처분 보상 0G" % [ShopCatalog.item(old).name,ShopCatalog.item(id).name,ShopPrices.buy(game.run(),id)],28))
	if int(game.run().inventory[old])==1 and game.run().stacks.has(old): body.add_child(_wrap("%s의 중첩 %d가 모두 사라져요." % [ShopCatalog.item(old).name,game.run().stacks[old]],28,RED))
	var changes: Array = ShopPrices.buy_changes(game.run(),id,game.customer(),old)
	for change in changes: body.add_child(_wrap("%s: %d → %dG" % [ShopCatalog.item(change.id).name,change.before,change.after]))
	body.add_child(_button("교체하고 매입",func(): _act(func(): return game.buy(id,seq,old)),true))
	body.add_child(_button("다른 상품 고르기",func(): _replacement(id,seq)))

func _day_summary() -> void:
	var run: Dictionary = game.run()
	var box = _panel(content)
	box.add_child(_label("%d일차 영업 마감" % run.day,40,GOLD))
	box.add_child(_wrap("오늘 현금 변화 %s%dG" % ["+" if run.day_summary.change>=0 else "",run.day_summary.change],32))
	_stats(box,run.day_summary)
	box.add_child(_wrap("하루 종료 보너스 %dG 포함\n상품은 내일도 그대로 남아요." % run.day_summary.day_bonus,26,GREEN))
	content.add_child(_button("내일 영업 준비",func(): _act(func(): return game.next_day(int(run.action_seq))),true))
	content.add_child(_button("보유 조합 돌아보기",_inventory))

func _stats(parent: Node, stats: Dictionary) -> void:
	for entry in [["상품 판매",stats.get("sales",0)],["상품 매입",stats.get("buys",0)],["재입고 지출",stats.get("rerolls",0)],["추가 수익",stats.get("bonuses",0)]]:
		var row=HBoxContainer.new(); parent.add_child(row)
		var name_label=_label(entry[0]); name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(name_label); row.add_child(_label("%sG" % _money(entry[1]),28,GOLD))
	parent.add_child(_label("세부 취향 적중 %d회" % stats.get("perfect",0),28,GREEN))

func _result_screen() -> void:
	var result: Dictionary = game.run().result
	var box = _panel(content)
	box.add_child(_label("한몫 해냈다!" if result.get("success",false) else "가게의 기록",44,GOLD))
	box.add_child(_wrap("영업을 일찍 마쳤어요." if result.get("abandoned",false) else "5일 영업을 마쳤어요. 목표 달성!" if result.get("success",false) else "목표에는 모자랐지만, 다음 조합이 기다려요.",28))
	box.add_child(_label("최종 현금 %sG" % _money(result.cash),38,CREAM))
	_stats(box,result.stats)
	box.add_child(_wrap("남은 상품은 자동으로 팔지 않아요.\n기본 밑천과 초기 지원금은 판매 수익에 포함되지 않아요.",26,MUTED))
	content.add_child(_button("다시 가게 열기",_new_game,true))
	var row=HBoxContainer.new(); content.add_child(row)
	var inventory=_button("마지막 조합",_inventory); inventory.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(inventory)
	var home=_button("처음 화면",func(): on_home=true; _render()); home.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(home)

func _collection() -> void:
	var body = _popup("상품 도감 %d/36" % game.data.profile.discovered.size())
	body.add_child(_wrap("매입 후보에 등장하거나 보유하면 발견돼요.\n발견 여부로 매입 후보를 잠그지 않아요.",26,MUTED))
	for id in ShopCatalog.items:
		var item: Dictionary = ShopCatalog.item(id)
		var card=_panel(body); var row=HBoxContainer.new(); card.add_child(row)
		if id in game.data.profile.discovered:
			row.add_child(_texture(ShopArt.icon(item.icon),82))
			var text=VBoxContainer.new(); text.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(text)
			text.add_child(_label(item.name,30,GOLD)); text.add_child(_wrap(item.description))
			card.add_child(_wrap("%s · %s · %s" % [ShopCatalog.FAMILIES[item.family],ShopCatalog.RARITIES[int(item.rarity)],"1회용" if item.consumable else "반복 판매"],26,MUTED))
		else: card.add_child(_label("미발견 · %s 상품" % ShopCatalog.FAMILIES[item.family],28,MUTED))

func _records() -> void:
	var body=_popup("최근 영업 기록")
	body.add_child(_label("최고 현금 %sG" % _money(game.data.profile.best),32,GOLD))
	if game.data.profile.records.is_empty(): body.add_child(_wrap("영업을 마치면 기록이 남아요."))
	for record in game.data.profile.records:
		var box=_panel(body)
		box.add_child(_label("%s · %sG" % ["중도 마감" if record.get("abandoned",false) else "목표 달성" if record.get("success",false) else "영업 완료",_money(record.cash)],30,GOLD))
		_stats(box,record.stats)

func _settings() -> void:
	var body=_popup("상점 메뉴")
	body.add_child(_label("PATCH 01 · v0.1.0",26,MUTED))
	body.add_child(_button("소리: " + ("켜짐" if game.data.settings.sound else "꺼짐"),func(): game.setting("sound",not game.data.settings.sound); feedback.settings=game.data.settings; _settings()))
	body.add_child(_button("빠른 연출: " + ("켜짐" if game.data.settings.fast else "꺼짐"),func(): game.setting("fast",not game.data.settings.fast); feedback.settings=game.data.settings; _settings()))
	body.add_child(_button("거래 방법 다시 보기",_help))
	body.add_child(_button("발견 도감",_collection))
	body.add_child(_button("최근 기록",_records))
	body.add_child(_button("저장 백업 내보내기",_export_backup))
	body.add_child(_button("저장 백업 가져오기",_import_screen))
	if not game.run().is_empty() and game.run().phase != "RESULT":
		body.add_child(_button("이번 영업 포기",_abandon_confirm))
		body.add_child(_button("처음 화면 · 진행 유지",func(): on_home=true; _close_modal(); _render()))
	body.add_child(_wrap("결정마다 이 기기에 자동 저장해요. 다른 주소·브라우저와는 공유되지 않아요. 브라우저 데이터 삭제 전에 백업해 주세요.",26,MUTED))
	if not game.saver.last_error.is_empty(): body.add_child(_wrap(game.saver.last_error,26,RED))

func _help() -> void:
	var body=_popup("작은 상점 설명서")
	for line in ["① 손님 취향을 보고 상품을 골라요. 카드 금액이 실제 받을 돈이에요.","② 반복 판매 상품은 팔아도 남아요. ‘1회용’만 한 개 사라져요.","③ 판매 뒤 3개 매물 중 하나를 사거나, 매입 없이 넘어가요.","④ 상품을 모으면 보유 수량·종류·중첩으로 조합이 강해져요. 카드를 고른 뒤 금액 줄을 눌러 자세히 봐요.","⑤ 재입고는 판매 60G, 매입 100G부터. 손님마다 각각 한 번, 기존 후보도 다시 나올 수 있어요.","⑥ 5일 50손님을 마치고 현금 25,000G면 성공! 중간에 목표를 넘겨도 끝까지 영업해요."]:
		body.add_child(_wrap(line,28))

func _abandon_confirm() -> void:
	var seq: int = int(game.run().action_seq)
	var body=_popup("이번 영업을 마칠까요?")
	body.add_child(_wrap("현재 영업은 종료되고 중도 마감 기록이 남아요. 도감과 이전 기록은 유지돼요.",28,RED))
	body.add_child(_button("이번 영업 종료",func(): on_home=false; _act(func(): return game.abandon(seq)),true))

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
	var input=TextEdit.new(); input.custom_minimum_size=Vector2(450,240); input.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY; input.placeholder_text="백업 JSON 붙여넣기"; body.add_child(input)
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
