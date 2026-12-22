class_name ShopInventoryView
extends RefCounted

static func open(v: Control) -> void:
	v.management_tab="inventory"
	var run: Dictionary=v.game.run(); var saved_scroll: int=v.inventory_scroll
	var body: VBoxContainer=v._popup("보유 · 관리")
	v.modal_scroll.name="InventoryScroll"
	ShopManagementView.tabs(v,body,"inventory")
	body.add_child(v._wrap("%d/%d개 · 서로 다른 %d종\n중복 수량은 후보 확률을 늘리지 않아요." % [ShopRunState.total(run),ShopRunState.capacity(run),run.inventory.size()],26,v.MUTED))
	var filter_row: HBoxContainer=HBoxContainer.new(); body.add_child(filter_row)
	var families: Array=[""]+ShopCatalog.FAMILIES.keys()
	var filter: OptionButton=OptionButton.new(); filter.name="FamilyFilter"; filter.custom_minimum_size=Vector2(210,76); filter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	filter.add_item("전체")
	for family in ShopCatalog.FAMILIES: filter.add_item(ShopCatalog.FAMILIES[family])
	filter.selected=maxi(0,families.find(v.inventory_family)); filter_row.add_child(filter)
	filter.item_selected.connect(func(index: int): v.inventory_family=families[index]; v.inventory_scroll=0; open(v))
	var order: OptionButton=OptionButton.new(); order.name="InventorySort"; order.custom_minimum_size=Vector2(210,76); order.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for label in ["계열순","현재 판매가순","수량순"]: order.add_item(label)
	order.selected=v.inventory_order; filter_row.add_child(order)
	order.item_selected.connect(func(index: int): v.inventory_order=index; v.inventory_scroll=0; open(v))
	var counts: Array=[]
	for family in ShopCatalog.FAMILIES: counts.append("%s %d개/%d종" % [ShopCatalog.FAMILIES[family],ShopEffects.metric(run,{"metric":"family","key":family}),ShopEffects.metric(run,{"metric":"distinct","key":family})])
	body.add_child(v._wrap(" · ".join(counts),26,v.GOLD))
	body.add_child(v._wrap("오늘: "+ShopCatalog.condition_text(run.condition)))
	for support in run.supports:
		body.add_child(v._wrap("지원 · "+ShopCatalog.support(support).name+"\n"+ShopCatalog.support(support).description,26,v.GREEN))
		if support in ShopSupportRules.NEW: body.add_child(v._wrap(ShopSupportView.status(run,support,true),26,v.MUTED))
	body.add_child(v._wrap("현재 재고·현금 기준 마감 %dG" % ShopEffects.day_cash(run),28,v.GOLD))
	for family in ShopCatalog.FAMILIES:
		var discount: int=ShopEffects.purchase_discount(run,family)
		if discount: body.add_child(v._wrap("%s 정액 할인 %dG" % [ShopCatalog.FAMILIES[family],discount],26,v.MUTED))
	for c in ShopInsights.conditions(run): body.add_child(v._wrap(c.text,26,v.GREEN if c.active else v.MUTED))
	var ids: Array=ShopInsights.inventory_ids(run,v.game.customer(),v.inventory_family,v.inventory_order)
	if ids.is_empty(): body.add_child(v._wrap("이 계열의 보유 상품이 없어요."))
	for id in ids:
		var item: Dictionary=ShopCatalog.item(id)
		var b: Button=v._button("%s ×%d · %dG\n%s" % [item.name,run.inventory[id],ShopPrices.sale(run,id,v.game.customer()).total,ShopInsights.short_effect(run,id)],func():
			v.inventory_scroll=v.modal_scroll.scroll_vertical
			ShopTradeView.detail(v,id,true,func(): open(v))
		,false,120)
		b.name="Inventory_"+id; b.add_theme_font_size_override("font_size",26); b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; body.add_child(b)
		var growth: int=ShopEffects.growth_rate(run,id)
		if growth:
			body.add_child(v._wrap("현재 공유 중첩 %d · %s +%d" % [int(run.stacks.get(id,0)),"손님마다" if item.effects.growth.event=="customer_start" else "취향 적중마다",growth],26,v.GREEN))
	v.modal_scroll.set_deferred("scroll_vertical",saved_scroll)
