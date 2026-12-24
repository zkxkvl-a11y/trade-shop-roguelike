extends SceneTree
var checks: int=0
var failures: int=0
var scene: Control
func _initialize() -> void: call_deferred("run_checks")
func expect(ok: bool,message: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error("PATCH10_UI: "+message)
func settle() -> void:
	for i in range(8):await process_frame
func inside(node: Control,size: Vector2i) -> bool:
	return Rect2(Vector2.ZERO,Vector2(size)).encloses(node.get_global_rect())
func run_checks() -> void:
	scene=load("res://scenes/shop/shop.tscn").instantiate();root.add_child(scene);await settle()
	scene.game=ShopRunController.new(false)
	scene.game.changed.connect(scene._changed)
	var buy: Dictionary=ShopSaveService.decode(FileAccess.get_file_as_string("res://build/evidence-buy-save.json"))
	var sell: Dictionary=ShopSaveService.decode(FileAccess.get_file_as_string("res://build/evidence-sell-save.json"))
	for size in [Vector2i(540,960),Vector2i(540,1200),Vector2i(540,1199),Vector2i(819,960)]:
		root.size=size;scene.size=size;scene._close_modal();scene.game.data=buy.duplicate(true);scene.on_home=true;scene._render();await settle()
		for key in ["ContinueGame","NewGame"]:
			var b: Button=scene.content.find_child(key,true,false)
			expect(b!=null and inside(b,size),"home entry visible "+key+str(size))
		var frozen: Dictionary=scene.game.data.duplicate(true)
		ShopNavigationView.request(scene);await settle()
		expect(inside(scene.modal,size) and scene.modal.size.y<=610,"compact restart dialog "+str(size))
		expect(scene.modal.find_child("ConfirmNewGame",true,false)!=null,"explicit confirm")
		scene.modal.find_child("CancelNewGame",true,false).pressed.emit();await settle()
		expect(scene.game.data==frozen and scene.on_home and not is_instance_valid(scene.modal),"home cancel immutable")
		for base in [sell,buy]:
			scene.game.data=base.duplicate(true);scene.on_home=false;scene.selected="";scene._render();await settle()
			var before_pos: Vector2=scene.content.find_child("SelectionSummary",true,false).get_global_rect().position
			scene.selected="fire_arrow";scene._render();await settle()
			var summary: Button=scene.content.find_child("SelectionSummary",true,false)
			expect(inside(summary,size),"selected summary visible")
			expect(before_pos.distance_to(summary.get_global_rect().position)<2,"selection keeps footer position")
			var visible_cards: int=0
			for card in scene.content.find_children("Offer_*","Button",true,false):
				if scene.main_scroll.get_global_rect().encloses(card.get_global_rect()):visible_cards+=1
			expect(visible_cards>=2,"two full cards "+str(size)+" "+str(base.run.phase)+" got "+str(visible_cards))
			var state: Dictionary=scene.game.data.duplicate(true);var selected: String=scene.selected
			scene.main_scroll.scroll_vertical=200;await settle();var scroll: int=scene.main_scroll.scroll_vertical
			scene._settings();await settle()
			var new_button: Button=scene.modal.find_child("MenuNewGame",true,false)
			expect(scene.modal_scroll.get_global_rect().encloses(new_button.get_global_rect()),"new game near menu top")
			new_button.pressed.emit();await settle();scene.modal.find_child("CancelNewGame",true,false).pressed.emit();await settle()
			expect(scene.modal.find_child("MenuNewGame",true,false)!=null,"cancel returns to menu")
			scene._close_modal();await settle()
			expect(scene.game.data==state and scene.selected==selected and scene.main_scroll.scroll_vertical==scroll,"menu roundtrip keeps trade")
		# Management closes and reopens on the same tab and scroll position.
		scene.game.data=buy.duplicate(true);scene.management_tab="synergy";scene._inventory();await settle()
		scene.modal_scroll.scroll_vertical=260;await settle();var position: int=scene.modal_scroll.scroll_vertical
		scene._close_modal();scene._inventory();await settle()
		expect(scene.modal_scroll.name=="SynergyScroll" and scene.modal_scroll.scroll_vertical==position,"management tab/scroll restored")
		scene._close_modal()
		ShopNavigationView.request(scene);await settle()
		scene.selected_order_family="melee";scene.inventory_family="ranged";scene.selected="fire_arrow"
		scene.modal.find_child("ConfirmNewGame",true,false).pressed.emit();await settle()
		expect(not scene.on_home and scene.game.run().phase=="INITIAL_SUPPORT","restart directly opens support selection")
		expect(scene.selected=="" and scene.inventory_family=="" and scene.management_tab=="inventory" and scene.selected_order_family=="","new run clears UI context")
		expect(not is_instance_valid(scene.modal) and not scene.input_locked,"new run clears modal and lock")
		expect(inside(scene.content.find_child("ConfirmSupport",true,false),size),"support confirmation reachable")
		scene.on_home=true;scene.game.data=ShopSaveService.blank();scene._render();await settle()
		expect(scene.content.find_child("ContinueGame",true,false)==null and inside(scene.content.find_child("NewGame",true,false),size),"empty home only start")
	scene.feedback.clear();scene.queue_free();scene=null;await process_frame
	# Native dummy audio releases the new-game cue on its next mixer cycle.
	await create_timer(maxf(0.25,AudioServer.get_time_to_next_mix()*2+0.05)).timeout
	if failures==0:print("PATCH10_UI_PASS: %d entry, layout, navigation and restart assertions" % checks)
	call_deferred("finish_checks")

func finish_checks() -> void:
	quit(1 if failures else 0)
