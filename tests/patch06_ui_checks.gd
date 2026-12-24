extends SceneTree
var failures: int=0
var checks: int=0
var scene: Control
func _initialize() -> void: call_deferred("run_checks")
func expect(ok: bool, message: String) -> void:
	checks+=1
	if not ok: failures+=1;push_error("P6_UI: "+message)
func drag(sc: ScrollContainer, amount: float) -> void:
	var start: Vector2=sc.get_global_rect().position+Vector2(sc.size.x*0.5,sc.size.y*0.75)
	var touch=InputEventScreenTouch.new();touch.index=0;touch.position=start;touch.pressed=true;root.push_input(touch,true)
	for i in range(8):
		var move=InputEventScreenDrag.new();move.index=0;move.position=start+Vector2(0,amount*(i+1)/8);move.relative=Vector2(0,amount/8);root.push_input(move,true);await process_frame
	touch=InputEventScreenTouch.new();touch.index=0;touch.position=start+Vector2(0,amount);touch.pressed=false;root.push_input(touch,true)
	await process_frame
func settle() -> void:
	await process_frame;await process_frame;await process_frame
func run_checks() -> void:
	scene=load("res://scenes/shop/shop.tscn").instantiate();root.add_child(scene);await settle()
	scene.game=ShopRunController.new(false)
	var base: Dictionary=ShopSaveService.decode(FileAccess.get_file_as_string("res://build/synergy-save.json"))
	for size in [Vector2i(540,960),Vector2i(540,1200),Vector2i(540,1199),Vector2i(819,960)]:
		root.size=size;scene.size=size
		for screen in ["inventory","synergy","collection","settings","support","trade"]:
			scene._close_modal();scene.game.data=base.duplicate(true);scene.on_home=false;scene.gesture_block_until=0;scene.inventory_scroll=0;scene.inventory_anchor={};scene.selected="";scene._render()
			var sc: ShopScroll
			match screen:
				"inventory":ShopInventoryView.open(scene);sc=scene.modal_scroll
				"synergy":ShopSynergyView.open(scene);sc=scene.modal_scroll
				"collection":scene._collection();sc=scene.modal_scroll
				"settings":scene._settings();sc=scene.modal_scroll
				"support":
					scene.game.data=ShopSaveService.decode(FileAccess.get_file_as_string("res://build/support-save.json"));scene._render();sc=scene.support_scroll
				"trade":sc=scene.main_scroll
			await settle()
			var before: String=JSON.stringify(scene.game.data)
			var old_selection: String=scene.selected;var old_support: String=scene.selected_support
			var range: float=sc.get_v_scroll_bar().max_value-sc.get_v_scroll_bar().page
			if range>0:
				await drag(sc,-minf(210,sc.size.y*0.55))
				expect(sc.scroll_vertical>0,"touch moves "+screen+str(size))
				expect(not ShopScroll.may_click(sc.find_children("*","Button",true,false)[0]),"release suppresses click "+screen)
				expect(scene.selected==old_selection and scene.selected_support==old_support,"drag not select "+screen)
				expect(before==JSON.stringify(scene.game.data),"drag immutable "+screen)
				sc.scroll_vertical=999999;await settle()
				var body: Control=sc.get_child(2) if sc.get_child_count()>2 else null
				for child in sc.get_children():
					if not child is ScrollBar: body=child
				expect(body.get_global_rect().end.y<=sc.get_global_rect().end.y+2,"last content reachable "+screen)
				var old_value: int=sc.scroll_vertical;await drag(sc,minf(160,sc.size.y*0.5))
				expect(sc.scroll_vertical<old_value,"reverse drag "+screen)
			var container: Control=scene.modal if is_instance_valid(scene.modal) else scene.content
			expect(container.get_global_rect().position.y>=0 and container.get_global_rect().end.y<=size.y+1,"screen bounded "+screen)
			if is_instance_valid(scene.modal_footer):expect(scene.modal_footer.get_global_rect().end.y<=size.y,"footer visible "+screen)
			await create_timer(0.20).timeout
		# Exact anchor restore after an item detail and responsive layout.
		scene._close_modal();scene.game.data=base.duplicate(true);ShopInventoryView.open(scene);await settle()
		scene.modal_scroll.scroll_vertical=520;await settle()
		var mark: Dictionary=scene.modal_scroll.bookmark();scene.inventory_anchor=mark;scene.inventory_scroll=scene.modal_scroll.scroll_vertical
		ShopTradeView.detail(scene,"pearl_staff",true,func(): ShopInventoryView.open(scene));await settle()
		ShopInventoryView.open(scene);await settle();await settle()
		var restored: Dictionary=scene.modal_scroll.bookmark()
		expect(restored.get("name")==mark.get("name") and absf(float(restored.get("offset",0))-float(mark.get("offset",0)))<3,"inventory anchor back")
	scene.queue_free();await process_frame
	if failures==0:print("PATCH06_UI_PASS: %d touch, bounds, state and anchor checks" % checks)
	quit(1 if failures else 0)
