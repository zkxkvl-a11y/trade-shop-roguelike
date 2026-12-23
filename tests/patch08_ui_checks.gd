extends SceneTree

var checks: int=0
var failures: int=0
var scene: Control
func _initialize() -> void: call_deferred("run_checks")
func expect(ok: bool,message: String) -> void:
	checks+=1
	if not ok: failures+=1;push_error("PATCH08_UI: "+message)
func settle() -> void:
	for i in range(5): await process_frame
func texts(node: Node) -> String:
	var rows: PackedStringArray=[]
	for label in node.find_children("*","Label",true,false):rows.append(label.text)
	return "\n".join(rows)
func visible(label: Label,size: Vector2i) -> void:
	var box: Rect2=label.get_global_rect()
	expect(box.position.x>=0 and box.end.x<=size.x and box.position.y>=0 and box.end.y<=size.y,"text stays inside viewport: "+label.text)
	expect(label.get_line_count()==label.get_visible_line_count(),"whole text visible")
func run_checks() -> void:
	scene=load("res://scenes/shop/shop.tscn").instantiate();root.add_child(scene);await settle()
	scene.game=ShopRunController.new(false);scene.on_home=false
	var base: Dictionary=ShopSaveService.decode(FileAccess.get_file_as_string("res://build/visit-save.json"))
	scene.game.data=base.duplicate(true)
	for size in [Vector2i(540,960),Vector2i(540,1200),Vector2i(540,1199),Vector2i(819,960)]:
		root.size=size;scene.size=size
		for nid in ShopNeeds.entries:
			var need: Dictionary=ShopNeeds.entries[nid]
			for request in ShopNeeds.requests(nid):
				scene.game.data=base.duplicate(true);var run: Dictionary=scene.game.run()
				run.schedule[0]=need.customer_id;run.visit_plan[0]={"customer_id":need.customer_id,"need_id":nid,"request_id":request.id}
				scene.selected="";scene.on_home=false;scene._render();await settle()
				var speech: Label=scene.content.find_child("CustomerSpeech",true,false)
				expect(speech!=null and speech.text==request.text,"saved request displayed "+request.id)
				if speech==null: continue
				visible(speech,size);expect(speech.get_line_count()<=3,"short request fits three lines")
				var pos: Vector2=speech.get_global_rect().position;scene.main_scroll.scroll_vertical=99999;await settle()
				expect(pos==speech.get_global_rect().position,"request fixed while scrolling")
				expect(not texts(scene.content).contains("이번 거래 수령"),"unselected quote stays hidden")
			scene.game.run().phase="BUY"
			var item_id: String=""
			for id in ShopCatalog.items:
				if ShopCatalog.item(id).subtype==need.subtype:item_id=id;break
			scene.game.run().last_sale={"id":item_id,"total":100,"perfect":true,"taste":"취향 적중","need_id":nid,"customer_id":need.customer_id}
			scene.game.run().buy_offers=["training_bow","fire_arrow","linen_bandage"]
			scene.selected="";scene._render();await settle()
			var speech: Label=scene.content.find_child("CustomerSpeech",true,false)
			expect(speech.text==ShopCustomerDialogue.reaction(scene.game.customer(),scene.game.run().last_sale),"purpose-specific BUY reaction")
			visible(speech,size)
		# Inspect the actual arrow demand fixture, then its committed receipt.
		scene.game.data=base.duplicate(true);scene.selected="fire_arrow";scene._render();await settle()
		var frozen: String=JSON.stringify(scene.game.data)
		expect(texts(scene.content).contains("이번 거래 수령 1,120G"),"exact selected arrow quote")
		var summary: Button=scene.content.find_child("SelectionSummary",true,false)
		expect(texts(summary).contains("훈련활") and texts(summary).contains("160→0G"),"selection summary prioritizes actual build loss over repeated consumption notice")
		for label in summary.find_children("*","Label",true,false):
			visible(label,size);expect(summary.get_global_rect().encloses(label.get_global_rect()),"summary wraps inside its panel")
		expect(JSON.stringify(scene.game.data)==frozen,"selection did not mutate state")
		scene.game.sell("fire_arrow",scene.game.run().action_seq)
		scene.game.run().buy_offers=["fire_arrow","wood_shield","linen_bandage"]
		scene.selected="fire_arrow";scene._render();await settle()
		expect(not texts(scene.content).contains("직전 거래 손님") and texts(scene.content).contains("남은 판매"),"BUY ownership summary")
		summary=scene.content.find_child("SelectionSummary",true,false)
		for label in summary.find_children("*","Label",true,false):
			visible(label,size);expect(summary.get_global_rect().encloses(label.get_global_rect()),"BUY summary wraps inside panel")
		var pos: Vector2=summary.get_global_rect().position;scene.main_scroll.scroll_vertical=99999;await settle()
		expect(summary.get_global_rect().position==pos,"BUY summary fixed near confirmation")
		scene._item_detail("fire_arrow",false);await settle()
		var detail: String=texts(scene.modal)
		expect(detail.contains("보유 가산 0→160G") and detail.contains("손님 배율 적용 전"),"base addend explained")
		expect(not detail.contains("환산") and not detail.contains("직전 거래 손님"),"BUY details never quote obsolete customer")
		scene._close_modal()
	scene.queue_free();await process_frame
	if failures==0:print("PATCH08_UI_PASS: %d purpose, reaction and ownership layout assertions" % checks)
	quit(1 if failures else 0)
