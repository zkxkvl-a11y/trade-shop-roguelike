class_name ShopUiStyle
extends RefCounted

const TOUCH: int=76
const CARD: int=122
const SUMMARY: int=130

static func box(color: Color,border: Color,width: int,radius: int) -> StyleBoxFlat:
	var style: StyleBoxFlat=StyleBoxFlat.new();style.bg_color=color;style.border_color=border
	style.set_border_width_all(width);style.set_corner_radius_all(radius)
	style.content_margin_left=12;style.content_margin_right=12;style.content_margin_top=6;style.content_margin_bottom=6
	return style

static func reveal(node: Control, settings: Dictionary) -> void:
	if settings.get("reduce_motion",false): return
	node.modulate.a=0.72
	var tween: Tween=node.create_tween();tween.tween_property(node,"modulate:a",1.0,0.08 if settings.get("fast",false) else 0.12)
