class_name ShopReceiptView
extends RefCounted

static func attach(v: Control, parent: Node, speech: Label) -> void:
	var b: Button=v._button("",func(): open(v),false,76)
	b.name="ReceiptDetails";parent.add_child(b)
	var margin=MarginContainer.new();margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,6)
	margin.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(margin);margin.add_child(speech)
	speech.minimum_size_changed.connect(func():
		if is_instance_valid(b): b.custom_minimum_size.y=maxf(76,speech.get_combined_minimum_size().y+12))

static func open(v: Control) -> void:
	var run: Dictionary=v.game.run()
	if run.phase!="BUY" or run.last_sale.is_empty(): return
	var last: Dictionary=run.last_sale
	var body: VBoxContainer=v._popup("직전 거래")
	v.modal_scroll.name="ReceiptScroll"
	body.add_child(v._wrap("%s · 실제 수령 %sG" % [ShopCatalog.item(last.id).name,v._money(int(last.total))],30,v.GOLD))
	var business: Dictionary=last.get("business_event",{})
	if not business.is_empty(): body.add_child(v._wrap(ShopBusiness.event_text(business),26,v.GOLD))
	var trace: Variant=last.get("effect_trace",null)
	if trace==null:
		body.add_child(v._wrap("이 거래의 효과 기록 없음 · 업데이트 이전",26,v.MUTED));return
	body.add_child(v._wrap("확정 당시 기록 · 이후 매입·정리와 별개\n기본가 가산은 최종 수령액 증가와 달라요.",26,v.MUTED))
	for stage in ["sale","after"]:
		body.add_child(v._label("이번 판매에 적용" if stage=="sale" else "거래 뒤 변화",28,v.GOLD))
		var count: int=0
		for r in trace.rows:
			if r.stage!=stage: continue
			count+=1
			var card: VBoxContainer=v._panel(body)
			card.add_child(v._wrap(r.text,26,v.RED if r.amount<0 else v.CREAM))
			var names: Array=[]
			for id in r.sources: names.append(ShopCatalog.item(id).name)
			if not names.is_empty(): card.add_child(v._wrap("연결 · "+" · ".join(names),26,v.MUTED))
		if count==0: body.add_child(v._wrap("추가 변화 없음",26,v.MUTED))
