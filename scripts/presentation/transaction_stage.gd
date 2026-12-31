class_name ShopTransactionStage
extends CanvasLayer

var event: ShopActionPresentation
var preferences: Dictionary={}
var anchors: Dictionary={}
var progress: float=0
var elapsed: float=0
var canvas: StageCanvas
var receipt: PanelContainer
var title: Label
var amount: Label
var customer_line: Label
var detail: Label
var hint: Label
var hint_panel: PanelContainer
var players: Array[AudioStreamPlayer]=[]
var played: Dictionary={}
var font: FontVariation
var muted_motion: bool=false
const AUDIO = {"stamp":preload("res://assets/audio/stamp.wav"),"package":preload("res://assets/audio/package.wav"),"bell":preload("res://assets/audio/bell.wav"),"combo":preload("res://assets/audio/combo.wav"),"big":preload("res://assets/audio/big.wav"),"final":preload("res://assets/audio/final.wav"),"coin":preload("res://assets/audio/coin.wav"),"day":preload("res://assets/audio/day.wav")}

func _ready() -> void:
	layer=30
	font=FontVariation.new();font.base_font=preload("res://assets/fonts/NotoSansKR.ttf");font.variation_opentype={2003265652:700.0}
	canvas=StageCanvas.new();canvas.stage=self;canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);canvas.mouse_filter=Control.MOUSE_FILTER_STOP;add_child(canvas)
	receipt=PanelContainer.new();receipt.mouse_filter=Control.MOUSE_FILTER_IGNORE;canvas.add_child(receipt)
	var style=StyleBoxFlat.new();style.bg_color=Color("203c30");style.border_color=Color("e4c782");style.set_border_width_all(3);style.set_corner_radius_all(18)
	style.content_margin_left=18;style.content_margin_right=18;style.content_margin_top=14;style.content_margin_bottom=14
	receipt.add_theme_stylebox_override("panel",style)
	var box=VBoxContainer.new();box.add_theme_constant_override("separation",5);receipt.add_child(box)
	title=label(32,Color("ffe3a2"));amount=label(44,Color("fff2cf"));detail=label(26,Color("c2dcc4"))
	customer_line=label(26,Color("f7edcf"));customer_line.name="ReceiptReaction"
	box.add_child(title);box.add_child(amount);box.add_child(customer_line);box.add_child(detail)
	hint_panel=PanelContainer.new();hint_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE;canvas.add_child(hint_panel)
	var hint_style=StyleBoxFlat.new();hint_style.bg_color=Color("203c30");hint_style.border_color=Color("7b8765");hint_style.set_border_width_all(1);hint_style.set_corner_radius_all(16)
	hint_style.content_margin_left=12;hint_style.content_margin_right=12;hint_style.content_margin_top=6;hint_style.content_margin_bottom=6
	hint_panel.add_theme_stylebox_override("panel",hint_style)
	hint=label(26,Color("eddfb2"));hint.text="터치하면 빠르게";hint.autowrap_mode=TextServer.AUTOWRAP_OFF;hint_panel.add_child(hint)
	for i in range(3):
		var player=AudioStreamPlayer.new();player.volume_db=-8;add_child(player);players.append(player)
	canvas.hide()

func _process(_delta: float) -> void:
	if not is_instance_valid(canvas) or not canvas.visible: return
	# Container minimum height depends on the wrapped text's settled width.
	# Shrink again after layout rather than retaining the previous panel's height.
	receipt.size.y=0
	hint_panel.size.y=0
	hint_panel.position.y=receipt.position.y+receipt.size.y+10
	hint_panel.modulate.a=receipt.modulate.a

func label(size: int,color: Color) -> Label:
	var node=Label.new();node.add_theme_font_override("font",font);node.add_theme_font_size_override("font_size",size);node.add_theme_color_override("font_color",color)
	node.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return node

func begin(payload: ShopActionPresentation, positions: Dictionary, settings: Dictionary) -> void:
	clear();event=payload;anchors=positions.duplicate(true);preferences=settings.duplicate(true);muted_motion=preferences.get("reduce_motion",false)
	canvas.size=get_viewport().get_visible_rect().size;canvas.show();progress=0;elapsed=0
	var width: float=minf(480,canvas.size.x-40)
	receipt.size=Vector2(width,0);receipt.position=Vector2((canvas.size.x-width)/2,canvas.size.y*0.41)
	var hint_width: float=minf(300,width)
	hint_panel.position=Vector2((canvas.size.x-hint_width)/2,canvas.size.y*0.41+250);hint_panel.size=Vector2(hint_width,0)
	update_frame(0,0,false)

func play_once(key: String, sound: String) -> void:
	if played.has(key): return
	played[key]=true
	if not preferences.get("sound",true): return
	for player in players:
		if not player.playing: player.stream=AUDIO[sound];player.play();return

func update_frame(p: float, time: float, _swapped: bool) -> void:
	progress=p;elapsed=time
	var v: Dictionary=event.value
	var closing_now: bool=v.closing and p>=0.48
	var visit_now: bool=v.new_customer and p>=0.68 and not v.closing
	var receipt_start: float=0.20 if not muted_motion else 0
	receipt.visible=p>=receipt_start
	receipt.modulate.a=1.0 if muted_motion else clampf((p-receipt_start)/0.08,0,1)*clampf((1-p)/0.10,0,1)
	hint_panel.visible=time>=0.18 and not muted_motion and p<0.90
	title.text=event.heading();amount.text=amount_text();detail.text="\n".join(event.detail_lines(visit_now))
	customer_line.text=str(v.get("customer_reaction",""));customer_line.visible=not customer_line.text.is_empty() and not visit_now and not closing_now
	if visit_now:
		title.text="반가운 새 손님"
		amount.text=ShopCatalog.customers[v.after.schedule[int(v.after.customer_index)]].name
		var customer: Dictionary=ShopCatalog.customers[v.after.schedule[int(v.after.customer_index)]]
		# The same request remains on the shop panel; visit growth stays in the receipt.
		customer_line.text=ShopCustomerDialogue.request_text(v.after,customer);customer_line.show()
	if closing_now:
		title.text="%d일차 영업 마감" % int(v.after.day)
		amount.text="마감 보너스 +%dG" % (int(v.after.cash)-int(v.transaction.cash))
		detail.text="거래 후 %sG → 마감 %sG" % [money(v.transaction.cash),money(v.after.cash)]
		var rows: Array=[]
		for row in v.details.get("closing_rows",[]):
			if row.amount>0: rows.append("%s +%dG" % [row.name,row.amount])
		if not rows.is_empty(): detail.text+="\n"+" · ".join(rows)
		if v.after.phase=="RESULT" and p>=0.76:
			title.text="한몫 해냈다!" if v.after.result.success else "5일의 가게 기록"
			amount.text="최종 %sG" % money(v.after.cash)
			detail.text="목표 달성 · 재고 미정산" if v.after.result.success else "목표 미달 · 재고 미정산"
	if p>=0.20: play_once("primary", "big" if v.tier=="big" else "combo" if v.tier=="combo" else "package" if v.action in ["buy","order","reroll"] else "day" if v.action in ["day","support"] else "stamp")
	if p>=0.34 and v.action=="sale": play_once("receipt","coin")
	if visit_now: play_once("visit","bell")
	if closing_now: play_once("closing","final" if v.after.phase=="RESULT" else "day")
	canvas.queue_redraw()

func amount_text() -> String:
	var v: Dictionary=event.value
	match v.action:
		"sale": return "+%sG" % money(v.details.quote.total)
		"buy","reroll","order","clear","display","contract": return "−%sG" % money(v.details.cost)
		"support":
			var diff: int=int(v.transaction.cash)-int(v.before.cash)
			return "+%sG · 영업 시작" % money(diff) if diff>0 else "지원 장착 완료"
		"day": return ShopCatalog.condition_text(v.after.condition)
		"abandon": return "최종 %sG" % money(v.after.cash)
	return ""

func cash_at(p: float) -> int:
	var v: Dictionary=event.value
	# Each segment ends in <=0.3s even with a very large amount. No per-coin loop.
	var transaction_progress: float=clampf((p-0.25)/minf(0.24,0.30/event.duration(preferences)),0,1)
	var cash: int=roundi(lerpf(float(v.before.cash),float(v.transaction.cash),transaction_progress))
	if v.closing and p>=0.50:
		var close_progress: float=clampf((p-0.50)/minf(0.18,0.30/event.duration(preferences)),0,1)
		cash=roundi(lerpf(float(v.transaction.cash),float(v.after.cash),close_progress))
	return cash

func clear() -> void:
	for player in players: player.stop();player.stream=null
	played.clear()
	if is_instance_valid(canvas): canvas.hide();canvas.queue_redraw()

static func money(value: int) -> String:
	var digits: String=str(value);var result: String=""
	for i in range(digits.length()):
		if i>0 and (digits.length()-i)%3==0: result+=","
		result+=digits[i]
	return result

# Small original vector props, drawn alongside the unchanged item/customer art.
# No scene node allocation per frame, particle RNG, shaders, or full-screen flashes.
class StageCanvas extends Control:
	var stage # Avoid an outer-script / inner-script resource type cycle.
	func _draw() -> void:
		if stage.event==null: return
		var v: Dictionary=stage.event.value
		var p: float=stage.progress
		var reduce: bool=stage.muted_motion
		var center: Vector2=size*Vector2(0.5,0.34)
		var origin: Vector2=stage.anchors.get("item",center)
		var customer: Vector2=stage.anchors.get("customer",Vector2(size.x/2,size.y*0.2))
		var inventory: Vector2=stage.anchors.get("inventory",Vector2(size.x*.75,size.y*.3))
		var hud: Vector2=stage.anchors.get("cash",Vector2(size.x*.3,60))
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.03,0.08,0.05,0.26 if not reduce else 0.12))
		if reduce: return
		var fade: float=clampf((1-p)/0.12,0,1)
		if v.action=="sale":
			var travel: float=smoothstep(0.12,0.35,p)
			item(v.details.item,origin.lerp(customer,travel),88-24*travel,fade*(1-smoothstep(0.36,0.55,p)))
			if p>=0.28 and p<=0.68:
				for i in range(5):
					var flight: float=clampf((p-0.28-i*0.018)/0.27,0,1)
					var at: Vector2=customer.lerp(hud,flight*flight)+Vector2((i-2)*12,-sin(flight*PI)*42)
					coin(at,9,1-flight)
			if v.tier in ["perfect","big"] and p>=0.23:
				var ring: Color=Color("ffe3a2");ring.a=(1-smoothstep(0.25,0.70,p))*0.8
				draw_arc(customer,52+26*smoothstep(0.23,0.70,p),0,TAU,36,ring,3,true)
				stamp(Vector2(size.x*.77,size.y*.35),fade)
		elif v.action in ["buy","order","reroll","support"]:
			if p<0.61:
				package(center,p>=0.23,fade)
				if v.details.has("item") and p>=0.24:
					item(v.details.item,center.lerp(inventory,smoothstep(0.26,0.59,p)),80,fade)
				elif v.action=="support" and str(v.details.support).begins_with("start_") and p>=0.24:
					var grants: Array=ShopCatalog.support(v.details.support).items
					for i in range(mini(3,grants.size())): item(grants[i],(center+Vector2((i-1)*62,-30)).lerp(inventory,smoothstep(0.32,0.61,p)),55,fade)
				if v.details.get("replacement","")!="" and p<0.24: item(v.details.replacement,origin+Vector2(0,p*130),60,1-p/0.24)
			if p>=0.45 and not v.combos.is_empty():
				var glow: Color=Color("8ed5a4");glow.a=sin(clampf((p-0.45)/0.35,0,1)*PI)*0.9
				draw_arc(inventory,42,0,TAU,32,glow,4,true)
				var first: Dictionary=v.combos[0]
				for i in range(mini(3,first.items.size())): item(first.items[i],center+Vector2((i-1)*70,0),52,glow.a)
		elif v.action=="display":
			item(v.details.item,inventory.lerp(center,smoothstep(0,0.65,p)),80,fade)
			stamp(center+Vector2(58,0),fade)
		elif v.action=="contract":
			stamp(center,fade)
		elif v.action=="clear":
			item(v.details.item,origin+Vector2(0,p*90),80*(1-p*.4),1-p)
			stamp(center,fade)
		if v.action=="sale" and not v.transaction.last_sale.get("business_event",{}).is_empty() and p>=0.28:
			stamp(Vector2(size.x*.8,size.y*.3),fade)
		if not v.trade_growth.is_empty() and p>=0.28 and p<0.68:
			var growth_fade: float=sin(clampf((p-0.28)/0.40,0,1)*PI)
			var source: Vector2=center if v.action=="buy" else customer
			var glow: Color=Color("8ed5a4");glow.a=growth_fade
			for i in range(mini(3,v.trade_growth.size())):
				var point: Vector2=inventory+Vector2(-52-i*60,0)
				draw_line(source,point,glow,3,true)
				item(str(v.trade_growth[i].id),point,52,growth_fade)
		if v.new_customer and not v.closing:
			if p<0.70 and int(v.old_customer)>=0:
				portrait(v.old_customer,customer+Vector2(-smoothstep(0.48,0.70,p)*110,0),1-smoothstep(0.48,0.70,p))
			if p>=0.70 and int(v.next_customer)>=0:
				portrait(v.next_customer,customer+Vector2((1-smoothstep(0.70,0.94,p))*110,0),smoothstep(0.70,0.94,p))
		if v.closing and p>=0.48:
			var gold: Color=Color("edc77b");gold.a=fade
			draw_line(Vector2(size.x*.2,size.y*.34),Vector2(size.x*.8,size.y*.34),gold,3,true)
			stamp(center,fade)
		if v.action in ["sale","buy"] and p>=0.26 and p<=0.65:
			connections(v.evidence,clampf(sin((p-0.26)/0.39*PI),0,1))
	func connections(rows: Array, alpha: float) -> void:
		var linked: Array=rows.filter(func(r: Dictionary): return ShopCatalog.items.has(r.target) and r.sources.any(func(id: String): return id!=r.target))
		var shown: Array=ShopEffectEvidence.highlights(linked,2)
		var icons: Array=[]
		for r in shown:
			if not r.target in icons: icons.append(r.target)
			for source in r.sources:
				if not source in icons and icons.size()<3: icons.append(source)
		icons=icons.slice(0,3)
		var positions: Dictionary={}
		for i in range(icons.size()): positions[icons[i]]=Vector2(size.x/2+(i-(icons.size()-1)/2.0)*76,size.y*0.29)
		for r in shown:
			if not positions.has(r.target): continue
			var color: Color=Color("df9c80" if r.amount<0 else "a4dbb5");color.a=alpha
			for source in r.sources:
				if source!=r.target and positions.has(source): draw_line(positions[source],positions[r.target],color,4,true)
		for id in icons: item(id,positions[id],46,alpha)
	func item(id: String,at: Vector2,side: float,alpha: float) -> void:
		draw_texture_rect(ShopArt.icon(ShopCatalog.item(id).icon),Rect2(at-Vector2.ONE*side/2,Vector2.ONE*side),false,Color(1,1,1,alpha))
	func portrait(index: int,at: Vector2,alpha: float) -> void:
		draw_texture_rect(ShopArt.portrait(index),Rect2(at-Vector2(40,40),Vector2(80,80)),false,Color(1,1,1,alpha))
	func coin(at: Vector2,radius: float,alpha: float) -> void:
		draw_circle(at,radius,Color(0.97,0.77,0.29,alpha));draw_arc(at,radius-3,0,TAU,16,Color(1,0.93,0.6,alpha),2,true)
	func package(at: Vector2,opened: bool,alpha: float) -> void:
		var brown=Color(0.58,0.35,0.16,alpha);var gold=Color(0.85,0.65,0.32,alpha)
		draw_style_box(box_style(brown,gold),Rect2(at-Vector2(46,24),Vector2(92,64)))
		draw_line(at+Vector2(0,-24),at+Vector2(0,40),gold,12)
		if opened:
			draw_colored_polygon(PackedVector2Array([at+Vector2(-46,-24),at+Vector2(-64,-48),at+Vector2(-8,-35),at+Vector2(0,-24)]),gold)
			draw_colored_polygon(PackedVector2Array([at+Vector2(0,-24),at+Vector2(12,-35),at+Vector2(64,-48),at+Vector2(46,-24)]),gold)
		else: draw_line(at+Vector2(-46,-24),at+Vector2(46,-24),gold,9)
	func stamp(at: Vector2,alpha: float) -> void:
		var ink=Color(0.9,0.73,0.42,alpha)
		draw_arc(at,30,0,TAU,32,ink,3,true)
		draw_polyline(PackedVector2Array([at+Vector2(-14,0),at+Vector2(-3,11),at+Vector2(17,-13)]),ink,5,true)
	func box_style(fill: Color,border: Color) -> StyleBoxFlat:
		var style=StyleBoxFlat.new();style.bg_color=fill;style.border_color=border;style.set_border_width_all(3);style.set_corner_radius_all(4);return style
