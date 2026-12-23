class_name ShopInventoryView
extends RefCounted

static func open(v: Control) -> void:
	v.management_tab="inventory"
	var run: Dictionary=v.game.run(); var saved_scroll: int=v.inventory_scroll
	var body: VBoxContainer=v._popup("보유 · 관리")
	v.modal_scroll.name="InventoryScroll"
	ShopManagementView.tabs(v,body,"inventory")
	v.modal_header.add_child(v._wrap("%d/%d개 · %d종" % [ShopRunState.total(run),ShopRunState.capacity(run),run.inventory.size()],26,v.MUTED))
	var filter_row: HBoxContainer=HBoxContainer.new(); v.modal_header.add_child(filter_row)
	var families: Array=[""]+ShopCatalog.FAMILIES.keys()
	var filter: OptionButton=OptionButton.new(); filter.name="FamilyFilter"; filter.custom_minimum_size=Vector2(210,76); filter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	filter.add_item("전체")
	for family in ShopCatalog.FAMILIES: filter.add_item(ShopCatalog.FAMILIES[family])
	filter.selected=maxi(0,families.find(v.inventory_family)); filter_row.add_child(filter)
	filter.item_selected.connect(func(index: int): v.inventory_family=families[index]; v.inventory_scroll=0;v.inventory_anchor={};open(v))
	var order: OptionButton=OptionButton.new(); order.name="InventorySort"; order.custom_minimum_size=Vector2(210,76); order.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for label in ["계열순","등급순","수량순"]: order.add_item(label)
	order.selected=v.inventory_order; filter_row.add_child(order)
	order.item_selected.connect(func(index: int): v.inventory_order=index; v.inventory_scroll=0;v.inventory_anchor={};open(v))
	var effects: Button=v._button("가게 효과 접기" if v.show_store_effects else "가게 효과 · 지원·할인·마감",func():
		v.show_store_effects=not v.show_store_effects;v.inventory_scroll=v.modal_scroll.scroll_vertical;open(v)
	,false,76)
	effects.name="StoreEffects";body.add_child(effects)
	if v.show_store_effects: store_effects(v,body)
	var ids: Array=ShopInsights.inventory_ids(run,v.game.customer(),v.inventory_family,v.inventory_order)
	if ids.is_empty(): body.add_child(v._wrap("이 계열의 보유 상품이 없어요."))
	for id in ids:
		var item: Dictionary=ShopCatalog.item(id)
		var lines: Array=ShopSynergies.lines(run,id)
		var text: String="%s ×%d · %s" % [item.name,run.inventory[id],ShopCatalog.RARITIES[int(item.rarity)]]
		text+="\n"+"\n".join(lines)
		var b: Button=v._button(text,func():
			v.inventory_scroll=v.modal_scroll.scroll_vertical;v.inventory_anchor=v.modal_scroll.bookmark()
			ShopTradeView.detail(v,id,true,func(): open(v),ShopTradeContext.CATALOG)
		,false,130)
		b.name="Inventory_"+id;b.icon=ShopArt.icon(item.icon);b.expand_icon=true;b.add_theme_constant_override("icon_max_width",48)
		b.add_theme_font_size_override("font_size",26);b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;body.add_child(b)
	v.modal_scroll.set_deferred("scroll_vertical",saved_scroll)
	if not v.inventory_anchor.is_empty(): v.modal_scroll.restore(v.inventory_anchor)

static func store_effects(v: Control, body: VBoxContainer) -> void:
	var run: Dictionary=v.game.run()
	body.add_child(v._wrap("중복 수량은 판매 후보 확률을 늘리지 않아요.",26,v.MUTED))
	for family in ShopCatalog.FAMILIES:
		body.add_child(v._wrap("%s %d개 / %d종 · 정액 할인 %dG" % [ShopCatalog.FAMILIES[family],ShopEffects.metric(run,{"metric":"family","key":family}),ShopEffects.metric(run,{"metric":"distinct","key":family}),ShopEffects.purchase_discount(run,family)],26,v.MUTED))
	body.add_child(v._wrap("오늘: "+ShopCatalog.condition_text(run.condition)))
	for support in run.supports:
		body.add_child(v._wrap("지원 · "+ShopCatalog.support(support).name+"\n"+ShopCatalog.support(support).description,26,v.GREEN))
		if support in ShopSupportRules.NEW: body.add_child(v._wrap(ShopSupportView.status(run,support,true),26,v.MUTED))
	body.add_child(v._wrap("현재 재고·현금 기준 마감 %dG" % ShopEffects.day_cash(run),28,v.GOLD))
