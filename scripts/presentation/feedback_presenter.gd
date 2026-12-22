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

func clear() -> void:
	if motion and motion.is_valid(): motion.kill()
	player.stop();player.stream=null;notice.hide()
