extends SceneTree

var failures: int=0
var checks: int=0
var scene: Control
func _initialize() -> void: call_deferred("run_checks")
func expect(ok: bool,message: String) -> void:
	checks+=1
	if not ok: failures+=1;push_error("P7_UI: "+message)
func settle() -> void:
	await process_frame;await process_frame;await process_frame
func texts(node: Node) -> String:
	var result: PackedStringArray=[]
	for label in node.find_children("*","Label",true,false): result.append(label.text)
	return "\n".join(result)
func run_checks() -> void:
	scene=load("res://scenes/shop/shop.tscn").instantiate();root.add_child(scene);await settle()
	scene.game=ShopRunController.new(false);scene.on_home=false
	var base: Dictionary=ShopSaveService.decode(FileAccess.get_file_as_string("res://build/dialogue-save.json"))
	scene.game.data=base.duplicate(true)
	for size in [Vector2i(540,960),Vector2i(540,1200),Vector2i(540,1199),Vector2i(819,960)]:
		root.size=size;scene.size=size
		for cid in ShopCatalog.customers:
			for visit in range(3):
				scene.game.data=base.duplicate(true);scene.game.run().customer_index=visit;scene.game.run().schedule[visit]=cid
				scene.on_home=false;scene.selected="";scene._render();await settle()
				var speech: Label=scene.content.find_child("CustomerSpeech",true,false)
				expect(speech!=null and speech.text==ShopCustomerDialogue.request_text(scene.game.run(),scene.game.customer()),"request present "+cid+str(size))
				if speech==null: continue
				var bounds: Rect2=speech.get_global_rect()
				expect(bounds.position.x>=0 and bounds.end.x<=size.x and bounds.position.y>=0 and bounds.end.y<=size.y,"request on screen")
				expect(speech.get_line_count()<=3 and speech.get_visible_line_count()==speech.get_line_count(),"request fully readable in at most three lines "+cid)
				expect(speech.text_overrun_behavior==TextServer.OVERRUN_NO_TRIMMING,"request never ellipsized")
				var pos: Vector2=bounds.position;scene.main_scroll.scroll_vertical=99999;await settle()
				expect(speech.get_global_rect().position==pos,"request fixed while cards scroll")
				for card in scene.content.find_children("Offer_*","Button",true,false):
					var tags: Label=card.find_child("ItemTags",true,false)
					expect(tags.get_theme_color("font_color")==scene.MUTED,"no perfect color")
					for forbidden in ["좋아함","보통","꺼려함","취향 적중"]: expect(not tags.text.contains(forbidden),"card no judgement "+forbidden)
					# A sale price was a standalone G label; effect amounts remain valid information.
					var first: HBoxContainer=tags.get_parent().get_child(0)
					expect(first.get_child_count()==1,"no all-candidate sale price")
				for forbidden in ["원함 ","선호 ","기피 ","×1.4","×1.7"]: expect(not texts(scene.content).contains(forbidden),"no answer table "+forbidden)
		# Inspection gates across selected detail, catalog detail and back navigation.
		scene.game.data=base.duplicate(true);scene.selected="";scene._render();await settle()
		var frozen: String=JSON.stringify(scene.game.data)
		expect(not texts(scene.content).contains("이번 거래 수령"),"no quote before selection")
		scene.selected="training_bow";scene._render();await settle()
		var quote: Dictionary=ShopPrices.sale(scene.game.run(),scene.selected,scene.game.customer())
		expect(texts(scene.content).contains("이번 거래 수령 %sG" % scene._money(quote.total)),"exact selected quote")
		var summary: Button=scene.content.find_child("SelectionSummary",true,false)
		expect(summary.get_global_rect().position.y>=0 and summary.get_global_rect().end.y<=size.y,"quote immediately on screen")
		var summary_pos: Vector2=summary.get_global_rect().position;scene.main_scroll.scroll_vertical=99999;await settle()
		expect(summary.get_global_rect().position==summary_pos,"quote remains fixed during scroll")
		scene._item_detail("training_bow",true);await settle()
		expect(scene.modal.find_child("SelectedQuote",true,false)!=null,"selected offer details quote")
		expect(not texts(scene.modal).contains("취향 적중 ×"),"detail hides taste formula")
		scene._close_modal();ShopTradeView.detail(scene,"training_bow",true,Callable(),ShopTradeContext.CATALOG);await settle()
		expect(scene.modal.find_child("SelectedQuote",true,false)==null and not texts(scene.modal).contains("이번 거래 수령"),"catalog cannot quote even selected offer")
		scene._close_modal();scene._item_detail("pearl_staff",true);await settle()
		expect(scene.modal.find_child("SelectedQuote",true,false)==null,"non-offer details no quote")
		scene._close_modal();scene._inventory();await settle()
		var order: OptionButton=scene.modal.find_child("InventorySort",true,false)
		expect(order.get_item_text(1)=="등급순","inventory uses known item rank")
		expect(JSON.stringify(scene.game.data)==frozen,"inspection, scroll and selection immutable")
		scene._close_modal();scene.game.run().phase="BUY";scene.game.run().last_sale={"id":"training_bow","total":quote.total,"perfect":true,"taste":"취향 적중"}
		scene.game.run().buy_offers=["wood_shield","health_potion","tri_crystal"];scene.selected="";scene._render();await settle()
		expect(scene.content.find_child("CustomerSpeech",true,false).text==ShopCustomerDialogue.entries.hunter.reactions.perfect,"BUY retains reaction")
		for card in scene.content.find_children("Offer_*","Button",true,false):
			var tags: Label=card.find_child("ItemTags",true,false)
			expect(tags.get_parent().get_child(0).get_child_count()==2,"all purchase costs visible")
	scene.queue_free();await process_frame
	if failures==0:print("PATCH07_UI_PASS: %d request, quote, catalog, scroll and reaction checks" % checks)
	quit(1 if failures else 0)
