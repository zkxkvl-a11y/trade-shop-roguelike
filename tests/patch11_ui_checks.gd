extends SceneTree
var checks: int=0
var failures: int=0
var scene: Control
func _initialize() -> void: call_deferred("run_checks")
func expect(ok: bool, message: String) -> void:
	checks+=1
	if not ok: failures+=1;push_error("PATCH11_UI: "+message)
func settle() -> void:
	for i in range(8): await process_frame
func text(node: Node) -> String:
	var rows: PackedStringArray=[]
	for label in node.find_children("*","Label",true,false): rows.append(label.text)
	return "\n".join(rows)
func run_checks() -> void:
	scene=load("res://scenes/shop/shop.tscn").instantiate();root.add_child(scene);await settle()
	scene.game=ShopRunController.new(false);scene.on_home=false
	for index in [36,37,38]:
		var icon: AtlasTexture=ShopArt.icon(index)
		expect(icon.atlas==ShopArt.growth_atlas and Rect2(Vector2.ZERO,icon.atlas.get_size()).encloses(icon.region),"new icon uses valid separate atlas "+str(index))
	for size in [Vector2i(540,960),Vector2i(540,1200),Vector2i(540,1199),Vector2i(819,960)]:
		root.size=size;scene.size=size
		for kind in ["sword","salvage","ledger"]:
			scene.game.data=ShopSaveService.decode(FileAccess.get_file_as_string("res://build/patch11-"+kind+"-save.json"));scene.selected="";scene.on_home=false;scene._render();await settle()
			var before: Dictionary=scene.game.data.duplicate(true)
			var id: String={"sword":"regulars_sword","salvage":"fire_arrow","ledger":"training_bow"}[kind]
			if kind!="ledger": expect(not text(scene.content).contains("이번 거래 수령"),"unselected quote hidden")
			scene.selected=id;scene._render();await settle()
			var summary: Control=scene.content.find_child("SelectionSummary",true,false)
			expect(Rect2(Vector2.ZERO,Vector2(size)).encloses(summary.get_global_rect()),"selected summary visible "+kind+str(size))
			var count: int=0
			for card in scene.content.find_children("Offer_*","Button",true,false):
				if scene.main_scroll.get_global_rect().encloses(card.get_global_rect()): count+=1
			expect(count>=2,"two full cards "+kind+str(size)+" got "+str(count))
			if kind=="sword": expect(text(summary).count("중첩 4→5")==1 and text(summary).contains("다음 판매부터"),"growth preview appears once")
			if kind=="salvage": expect(text(summary).contains("회수 쇠뇌") and text(summary).contains("훈련활"),"separate growth and bow loss in selection")
			if kind=="ledger": expect(text(summary).contains("장부 2→3") and text(summary).contains("250→82"),"selected actual ledger growth and remainder")
			for label in summary.find_children("*","Label",true,false):
				expect(label.get_line_count()==label.get_visible_line_count() and summary.get_global_rect().encloses(label.get_global_rect()),"summary wraps without clipping")
			scene._item_detail(id,kind!="ledger");await settle()
			expect(scene.modal_scroll.get_v_scroll_bar().max_value>scene.modal_scroll.size.y,"long detail scrolls")
			scene.modal_scroll.scroll_vertical=99999;await settle()
			expect(scene.modal_scroll.scroll_vertical>0,"detail lower content reachable")
			scene._close_modal();await settle()
			ShopSynergyView.open(scene,true);await settle()
			var summary_box: VBoxContainer=VBoxContainer.new()
			ShopSynergyView.summary(scene,summary_box)
			expect(text(summary_box).contains("거래 성장"),"new stack included even when old growth is larger")
			summary_box.free()
			var goal: String=scene.game.run().goal_item
			expect(scene.modal.find_child("Build_"+goal,true,false)!=null,"goal exists in six-build view")
			scene._close_modal();await settle()
			expect(scene.game.data==before,"inspection no game or RNG mutation")
		# Three new grants stay readable and reachable as static support candidates.
		scene.game.start(117);scene.game.run().support_offers=ShopItemRules.NEW_INITIAL.duplicate();scene.selected="";scene._render();await settle()
		expect(Rect2(Vector2.ZERO,Vector2(size)).encloses(scene.content.find_child("ConfirmSupport",true,false).get_global_rect()),"new support confirm reachable")
	scene.feedback.clear();scene.queue_free();scene=null;await process_frame
	await create_timer(maxf(0.25,AudioServer.get_time_to_next_mix()*2+0.05)).timeout
	if failures==0:print("PATCH11_UI_PASS: %d new item, summary, scroll and support layout assertions" % checks)
	call_deferred("finish_checks")
func finish_checks() -> void: quit(1 if failures else 0)
