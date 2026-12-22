class_name ShopFeedback
extends CanvasLayer

var player: AudioStreamPlayer
var notice: Label
var motion: Tween
var settings: Dictionary = {"sound":true,"fast":false}
const SOUNDS = {"tap":preload("res://assets/audio/tap.wav"),"coin":preload("res://assets/audio/coin.wav"),"day":preload("res://assets/audio/day.wav")}

func _ready() -> void:
	layer = 20
	player = AudioStreamPlayer.new(); add_child(player)
	notice = Label.new(); notice.visible = false
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_color_override("font_color",Color("ffe3a2"))
	notice.add_theme_color_override("font_shadow_color",Color("14251f"))
	notice.add_theme_constant_override("shadow_offset_x",3); notice.add_theme_constant_override("shadow_offset_y",3)
	notice.add_theme_font_size_override("font_size",38)
	var font = FontVariation.new(); font.base_font = preload("res://assets/fonts/NotoSansKR.ttf"); font.variation_opentype = {2003265652:700.0}
	notice.add_theme_font_override("font",font)
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(notice)

func play(text: String, kind: String = "tap") -> void:
	if settings.sound:
		player.stream = SOUNDS.get(kind,SOUNDS.tap); player.play()
	if text.is_empty(): return
	if motion and motion.is_valid(): motion.kill()
	var screen: Vector2 = get_viewport().get_visible_rect().size
	notice.position = Vector2((screen.x-520)/2, screen.y*.32)
	notice.size = Vector2(520,72); notice.text = text; notice.modulate.a = 1; notice.show()
	motion = create_tween()
	motion.tween_property(notice,"position:y",notice.position.y-22,0.15)
	motion.tween_interval(0.1 if settings.fast else 0.25)
	motion.tween_property(notice,"modulate:a",0.0,0.15)
	motion.tween_callback(notice.hide)
