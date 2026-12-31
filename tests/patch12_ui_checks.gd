extends SceneTree
var checks: int=0
var failures: int=0
var scene: Control
func _initialize() -> void: call_deferred("run_checks")
func expect(ok: bool,message: String) -> void:
	checks+=1
	if not ok: failures+=1;push_error("PATCH12_UI: "+message)
func settle() -> void:
	for i in range(8): await process_frame
func labels(node: Node) -> String:
	var lines: PackedStringArray=[]
	for label in node.find_children("*","Label",true,false): lines.append(label.text)
	return "\n".join(lines)
func run_checks() -> void:
	scene=load("res://scenes/shop/shop.tscn").instantiate();root.add_child(scene);await settle()
	scene.game=ShopRunController.new(false);scene.on_home=false
	for size in [Vector2i(540,960),Vector2i(540,1200),Vector2i(540,1199),Vector2i(819,960)]:
		root.size=size;scene.size=size
		for kind in ["offered","complete","deadline","display"]:
			scene.game.data=ShopSaveService.decode(FileAccess.get_file_as_string("res://build/patch12-"+kind+".json"))
			scene.selected="";scene.on_home=false;scene._render();await settle()
			var before: Dictionary=scene.game.data.duplicate(true)
			expect(not labels(scene.content).contains("이번 거래 수령"),"unselected quote hidden")
			var bar: Control=scene.content.find_child("BusinessBar",true,false)
			expect(bar!=null and bar.size.y<=88,"one compact business row")
			scene.selected=scene.game.run().sale_offers[0];scene._render();await settle()
			var count: int=0
			for card in scene.content.find_children("Offer_*","Button",true,false):
				if scene.main_scroll.get_global_rect().encloses(card.get_global_rect()): count+=1
			expect(count>=2,"two full cards "+kind+str(size)+": "+str(count))
			var summary: Control=scene.content.find_child("SelectionSummary",true,false)
			expect(Rect2(Vector2.ZERO,Vector2(size)).encloses(summary.get_global_rect()),"selection fully visible")
			for label in summary.find_children("*","Label",true,false): expect(label.get_line_count()==label.get_visible_line_count(),"all summary lines visible")
			expect(not labels(scene.content).contains("좋아함") and not labels(scene.content).contains("취향저격"),"no customer grades")
			ShopBusinessView.open(scene);await settle()
			if kind=="offered":
				for id in ["repeat_goods","supply_demo","family_tour"]: expect(scene.modal.find_child("Contract_"+id,true,false)!=null,"route selectable")
				scene.selected_contract="repeat_goods";ShopBusinessView.open(scene);await settle()
				var accept: Control=scene.modal.find_child("AcceptContract",true,false)
				expect(not accept.disabled and Rect2(Vector2.ZERO,Vector2(size)).encloses(accept.get_global_rect()),"accept footer reachable")
				expect(labels(scene.modal).contains("보증금 120G") and labels(scene.modal).contains("성공 보수 450G"),"explicit stakes and reward")
				var scroll=scene.modal_scroll;scroll.scroll_vertical=99999;await settle();expect(scroll.scroll_vertical>0,"contract details scroll")
			scene._close_modal();ShopBusinessView.feature(scene);await settle()
			expect(not labels(scene.modal).contains("이번 거래 수령") and not labels(scene.modal).contains("좋아함"),"inventory selector no customer quotes")
			scene.selected_featured="regulars_sword";ShopBusinessView.feature(scene);await settle()
			var confirm: Control=scene.modal.find_child("ConfirmFeatured",true,false)
			expect(Rect2(Vector2.ZERO,Vector2(size)).encloses(confirm.get_global_rect()),"display confirm reachable")
			scene.modal_scroll.scroll_vertical=99999;await settle();expect(scene.modal_scroll.scroll_vertical>0,"inventory selector scrolls")
			var feature_position: int=scene.modal_scroll.scroll_vertical
			scene._close_modal();ShopBusinessView.feature(scene);await settle()
			expect(scene.modal_scroll.scroll_vertical==feature_position,"featured list reopens at same position")
			scene._close_modal();await settle()
			expect(scene.game.data==before,"inspection preserves state/RNG")
	scene.feedback.clear();scene.queue_free();scene=null;await process_frame
	await create_timer(0.3).timeout
	if failures==0: print("PATCH12_UI_PASS: %d contract/display, privacy and mobile layout assertions" % checks)
	quit(1 if failures else 0)
