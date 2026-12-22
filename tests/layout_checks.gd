extends SceneTree
var failures: int=0
var fixtures: int=0
var geometry: Dictionary={}

func _initialize() -> void: call_deferred("check_layout")

func check_layout() -> void:
	var scene=load("res://scenes/shop/shop.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	# Godot expects the numeric OpenType tag; a string key silently leaves the font at Thin.
	var server=TextServerManager.get_primary_interface()
	for font_and_weight in [[scene.regular_font,550.0],[scene.bold_font,700.0]]:
		for rid in font_and_weight[0].get_rids():
			if server.font_get_variation_coordinates(rid).get(2003265652,100.0)!=font_and_weight[1]:
				failures+=1; push_error("FONT weight was not applied by TextServer")
	scene.game=ShopRunController.new(false)
	scene.game.start(77)
	scene.game.choose_support(scene.game.run().support_offers[0],scene.game.run().action_seq)
	scene.on_home=false
	for size in [Vector2i(320,568),Vector2i(360,800),Vector2i(412,915),Vector2i(768,900)]:
		# Logical canvas mirrors canvas_items/expand for each actual screen ratio.
		var logical=Vector2i(540,maxi(960,roundi(size.y*540.0/size.x)))
		if float(size.x)/size.y>540.0/960.0: logical=Vector2i(roundi(size.x*960.0/size.y),960)
		root.size=logical
		scene.size=logical
		var size_key: String="%dx%d" % [size.x,size.y]
		geometry[size_key]={}
		for phase in ["HOME","SELL","BUY","DAY_END","DAY_START","RESULT","INITIAL_SUPPORT"]:
			var run=scene.game.run()
			run.phase="RESULT" if phase=="HOME" else phase
			scene.on_home=phase=="HOME"
			run.buy_offers=["guild_sword","mechanical_crossbow","rainbow_crystal"]
			run.sale_offers=["apprentice_sword","wood_shield","health_potion"]
			run.day_summary={"change":1234,"day_bonus":140,"sales":1800,"buys":566,"rerolls":0,"bonuses":0,"perfect":4}
			run.result={"success":false,"cash":1234,"stats":run.stats}
			run.support_offers=["start_melee","start_magic","start_ranged"] if phase=="INITIAL_SUPPORT" else ["perfect_bonus","discount","capacity"]
			scene._render()
			await process_frame
			await process_frame
			fixtures+=1
			var buttons: Array=[]
			for button in scene.content.find_children("*","Button",true,false):
				var r: Rect2=button.get_global_rect()
				buttons.append({"name":str(button.name),"text":button.text,"x":r.get_center().x,"y":r.get_center().y})
			geometry[size_key][phase]={"canvas":[scene.get_viewport_rect().size.x,scene.get_viewport_rect().size.y],"buttons":buttons}
			var rect: Rect2=scene.content.get_global_rect()
			if rect.position.y < -1 or rect.end.y > logical.y+1 or rect.position.x < -1 or rect.end.x > logical.x+1:
				failures+=1; push_error("LAYOUT %s %s content=%s canvas=%s" % [size,phase,rect,logical])
			for node in scene.content.find_children("Offer_*","Button",true,false):
				for label in node.find_children("*","Label",true,false):
					var lr: Rect2=label.get_global_rect()
					if lr.end.y>node.get_global_rect().end.y+1 or lr.end.x>node.get_global_rect().end.x+1:
						failures+=1; push_error("OFFER overflow %s %s %s" % [size,phase,label.text])
	DirAccess.make_dir_recursive_absolute("res://build")
	var output=FileAccess.open("res://build/layout_geometry.json",FileAccess.WRITE)
	output.store_string(JSON.stringify(geometry)); output.close()
	if failures==0: print("LAYOUT_CHECKS_PASS: %d static screen fixtures; no automated playthrough" % fixtures)
	scene.queue_free()
	await process_frame
	quit(1 if failures else 0)
