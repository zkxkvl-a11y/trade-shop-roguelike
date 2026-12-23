extends SceneTree
var checks: int=0
var failures: int=0
var scene: Control
func _initialize() -> void: call_deferred("run_checks")
func expect(ok: bool,message: String) -> void:
	checks+=1
	if not ok: failures+=1;push_error("PATCH09_UI: "+message)
func settle() -> void:
	for i in range(6): await process_frame
func texts(node: Node) -> String:
	var rows: PackedStringArray=[]
	for label in node.find_children("*","Label",true,false):rows.append(label.text)
	return "\n".join(rows)
func run_checks() -> void:
	scene=load("res://scenes/shop/shop.tscn").instantiate();root.add_child(scene);await settle()
	scene.game=ShopRunController.new(false);scene.on_home=false
	var base: Dictionary=ShopSaveService.decode(FileAccess.get_file_as_string("res://build/evidence-buy-save.json"))
	for size in [Vector2i(540,960),Vector2i(540,1200),Vector2i(540,1199),Vector2i(819,960)]:
		root.size=size;scene.size=size;scene.game.data=base.duplicate(true);scene.on_home=false;scene.selected="fire_arrow";scene._render();await settle()
		var frozen: String=JSON.stringify(scene.game.data)
		var shelf: Button=scene.content.find_child("SynergyShelf",true,false)
		expect(shelf!=null and shelf.size.y>=76,"interactive goal shelf keeps touch area")
		if shelf==null: continue
		var label: Label=shelf.find_child("ShelfGoalText",true,false)
		expect(label.text.contains("훈련활") and label.text.contains("0G"),"goal continues after arrow loss")
		expect(shelf.get_global_rect().encloses(label.get_global_rect()),"goal wraps within shelf")
		var summary: Button=scene.content.find_child("SelectionSummary",true,false)
		expect(texts(summary).contains("보유 가산 0→160G"),"exact ownership change near confirm")
		var receipt: Button=scene.content.find_child("ReceiptDetails",true,false)
		expect(receipt!=null and receipt.get_global_rect().end.y<=size.y,"reaction opens receipt in viewport")
		expect(scene.content.find_child("CustomerSpeech",true,false) is Label,"authored reaction stays intact")
		ShopReceiptView.open(scene);await settle()
		var detail: String=texts(scene.modal)
		expect(detail.contains("1,120G") and detail.contains("훈련활") and detail.contains("160→0G"),"receipt shows committed total and actual source/loss")
		expect(not detail.contains("취향 적중 ×") and not detail.contains("좋아함"),"receipt does not expose verdict grades")
		scene.modal_scroll.scroll_vertical=999999;await settle()
		expect(scene.modal_footer.get_global_rect().end.y<=size.y,"receipt footer reachable")
		scene._close_modal();await settle()
		expect(scene.selected=="fire_arrow" and JSON.stringify(scene.game.data)==frozen,"receipt inspection preserves selection and every state field")
		for build in ShopSynergies.BUILDS:
			ShopSynergyView.item_detail(scene,build.items[0],func(): ShopSynergyView.open(scene));await settle()
			expect(texts(scene.modal).contains("관련 상품 예시"),"real recipe examples "+build.name)
			expect(scene.modal.get_global_rect().end.y<=size.y,"build details inside viewport")
			scene.modal_scroll.scroll_vertical=999999;await settle()
			expect(scene.modal_footer.get_global_rect().end.y<=size.y,"goal button remains reachable")
			scene._close_modal()
		ShopSynergyView.open(scene);await settle()
		scene.modal_scroll.scroll_vertical=350;scene.management_scroll.synergy=scene.modal_scroll.scroll_vertical
		var y: int=scene.management_scroll.synergy
		ShopSynergyView.item_detail(scene,"training_bow",func(): ShopSynergyView.open(scene));await settle()
		ShopSynergyView.open(scene);await settle()
		expect(scene.modal_scroll.scroll_vertical==y,"return restores recipe scroll")
		scene._close_modal()
		scene.game.run().last_sale.effect_trace=null;ShopReceiptView.open(scene);await settle()
		expect(texts(scene.modal).contains("효과 기록 없음"),"legacy receipt not reconstructed")
		scene._close_modal()
	scene.queue_free();await process_frame
	if failures==0:print("PATCH09_UI_PASS: %d goal, recipe, evidence and viewport assertions" % checks)
	quit(1 if failures else 0)
