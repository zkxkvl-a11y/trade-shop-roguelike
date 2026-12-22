class_name ShopFeedback
extends CanvasLayer

var player: AudioStreamPlayer
var notice: Label
var effects: Node2D
var motion: Tween
var settings: Dictionary = {"sound":true,"fast":false}
const SOUNDS = {"tap":preload("res://assets/audio/tap.wav"),"coin":preload("res://assets/audio/coin.wav"),"day":preload("res://assets/audio/day.wav")}

func _ready() -> void:
	layer=20
	player=AudioStreamPlayer.new(); add_child(player)
	effects=Node2D.new(); add_child(effects)
	notice=Label.new(); notice.visible=false; notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_color_override("font_color",Color("ffe3a2")); notice.add_theme_color_override("font_shadow_color",Color("14251f"))
	notice.add_theme_constant_override("shadow_offset_x",3); notice.add_theme_constant_override("shadow_offset_y",3)
	notice.add_theme_font_size_override("font_size",30)
	var font=FontVariation.new(); font.base_font=preload("res://assets/fonts/NotoSansKR.ttf"); font.variation_opentype={2003265652:700.0}
	notice.add_theme_font_override("font",font); notice.mouse_filter=Control.MOUSE_FILTER_IGNORE
	notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; add_child(notice)

func play(text: String,kind: String="tap") -> void:
	if settings.sound: player.stream=SOUNDS.get(kind,SOUNDS.tap); player.play()
	if not text.is_empty(): _show(text,0.25 if settings.fast else 0.5)

func _show(text: String,duration: float) -> void:
	if motion and motion.is_valid(): motion.kill()
	for child in effects.get_children(): effects.remove_child(child); child.queue_free()
	var screen: Vector2=get_viewport().get_visible_rect().size
	notice.position=Vector2((screen.x-500)/2,screen.y*0.32); notice.size=Vector2(500,0)
	notice.text=text; notice.modulate.a=1; notice.show()
	motion=create_tween(); motion.tween_interval(duration*0.6)
	motion.tween_property(notice,"modulate:a",0.0,duration*0.4); motion.tween_callback(notice.hide)

func play_event(event: Dictionary,origin: Vector2) -> float:
	var extra: Array=[]
	if event.get("best",false): extra.append("이번 판 최고 거래!")
	elif event.get("perfect",false): extra.append("취향 적중!")
	var rows: Array=event.get("events",[])
	for row in rows:
		if extra.size()>=2: break
		extra.append(str(row.text))
	if rows.size()>2: extra.append("추가 변화 %d개" % (rows.size()-2))
	var text: String=event.get("text","")
	if not extra.is_empty(): text+="\n"+" · ".join(extra)
	var duration: float=(0.25 if extra.is_empty() else 0.35) if settings.fast else (0.45 if extra.is_empty() else 0.7)
	if settings.sound: player.stream=SOUNDS.get(event.get("kind","tap"),SOUNDS.tap); player.play()
	_show(text,duration)
	var screen: Vector2=get_viewport().get_visible_rect().size
	if event.get("kind","")=="coin":
		for i in range(5):
			var coin=Polygon2D.new(); var points=PackedVector2Array()
			for j in range(16): points.append(Vector2.from_angle(TAU*j/16.0)*9)
			coin.polygon=points; coin.color=Color("f9d36d"); coin.position=origin+Vector2((i-2)*14,0); effects.add_child(coin)
			var tween=create_tween(); tween.set_parallel(true)
			tween.tween_property(coin,"position",Vector2((screen.x-500)/2+100,screen.y*.08),duration*0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tween.tween_property(coin,"modulate:a",0.0,duration)
	if event.get("perfect",false) and event.has("customer"):
		var portrait=Sprite2D.new(); portrait.texture=ShopArt.portrait(int(event.customer)); portrait.position=Vector2(screen.x/2,screen.y*.27)
		portrait.scale=Vector2.ONE*70/portrait.texture.get_size().x; effects.add_child(portrait)
		var tween=create_tween(); tween.tween_property(portrait,"position:y",portrait.position.y-12,duration*.35); tween.tween_property(portrait,"modulate:a",0.0,duration*.65)
	elif event.has("item"):
		var icon=Sprite2D.new(); icon.texture=ShopArt.icon(ShopCatalog.item(event.item).icon); icon.position=Vector2(screen.x/2,screen.y*.27)
		icon.scale=Vector2.ONE*60/icon.texture.get_size().x; effects.add_child(icon)
		create_tween().tween_property(icon,"modulate:a",0.0,duration)
	return duration
