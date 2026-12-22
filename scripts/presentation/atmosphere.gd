class_name ShopAtmosphere
extends Node2D

var reduced: bool=false
var time: float=0

func _process(delta: float) -> void:
	if not reduced: time+=delta
	queue_redraw()

func _draw() -> void:
	if reduced: return
	var screen: Vector2=get_viewport().get_visible_rect().size
	# Six slow dust motes behind all text and controls; no game RNG.
	for i in range(6):
		var x: float=screen.x*(0.12+0.15*i)+sin(time*0.22+i)*7
		var y: float=fposmod(screen.y*(0.11+0.15*i)-time*5,screen.y)
		draw_circle(Vector2(x,y),1.8,Color(0.97,0.85,0.54,0.18+0.08*sin(time+i)))
