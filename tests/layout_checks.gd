extends SceneTree
var failures: int=0
var fixtures: int=0
var geometry: Dictionary={}
func _initialize() -> void: call_deferred("check_layout")
func capture(scene: Control,size: Vector2i,logical: Vector2i,name: String) -> void:
 await process_frame;await process_frame
 fixtures+=1
 var key: String="%dx%d" % [size.x,size.y]
 var buttons: Array=[]
 var container: Control=scene.modal if is_instance_valid(scene.modal) else scene.content
 for button in container.find_children("*","Button",true,false):
  var r: Rect2=button.get_global_rect()
  buttons.append({"name":str(button.name),"text":button.text,"x":r.get_center().x,"y":r.get_center().y})
  if r.size.y*size.y/logical.y<44 or r.size.x*size.x/logical.x<44:
   failures+=1;push_error("TOUCH too small "+name+" "+button.text)
 geometry[key][name]={"canvas":[scene.get_viewport_rect().size.x,scene.get_viewport_rect().size.y],"buttons":buttons}
 var rect: Rect2=container.get_global_rect()
 if rect.position.y < -1 or rect.end.y>logical.y+1 or rect.position.x< -1 or rect.end.x>logical.x+1:
  failures+=1;push_error("LAYOUT %s %s content=%s canvas=%s" % [size,name,rect,logical])
 for node in scene.content.find_children("Offer_*","Button",true,false)+scene.content.find_children("SelectionSummary","Button",true,false)+scene.content.find_children("Support_*","Button",true,false):
  for label in node.find_children("*","Label",true,false):
   var lr: Rect2=label.get_global_rect()
   if lr.end.y>node.get_global_rect().end.y+1 or lr.end.x>node.get_global_rect().end.x+1:
    failures+=1;push_error("OFFER overflow %s %s %s" % [size,name,label.text])
   if label.get_theme_font_size("font_size")*float(size.y)/logical.y<15:
    failures+=1;push_error("FONT CSS smaller than 15px "+label.text)
func check_layout() -> void:
 var scene=load("res://scenes/shop/shop.tscn").instantiate();root.add_child(scene);await process_frame
 var server=TextServerManager.get_primary_interface()
 for font_and_weight in [[scene.regular_font,550.0],[scene.bold_font,700.0]]:
  for rid in font_and_weight[0].get_rids():
   if server.font_get_variation_coordinates(rid).get(2003265652,100.0)!=font_and_weight[1]:failures+=1;push_error("FONT weight not applied")
 scene.game=ShopRunController.new(false);scene.game.start(77);scene.game.choose_support(scene.game.run().support_offers[0],scene.game.run().action_seq)
 ShopTestFixtures.legacy_customers(scene.game.run())
 var initial: Dictionary=scene.game.data.duplicate(true)
 for size in [Vector2i(320,568),Vector2i(360,800),Vector2i(412,915),Vector2i(768,900)]:
  var logical=Vector2i(540,maxi(960,roundi(size.y*540.0/size.x)))
  if float(size.x)/size.y>540.0/960.0:logical=Vector2i(roundi(size.x*960.0/size.y),960)
  root.size=logical;scene.size=logical;geometry["%dx%d" % [size.x,size.y]]={}
  scene.game.data=initial.duplicate(true);scene._close_modal()
  for phase in ["HOME","SELL","BUY","DAY_END","DAY_START","RESULT","INITIAL_SUPPORT"]:
   var run: Dictionary=scene.game.run();run.phase="RESULT" if phase=="HOME" else phase;scene.on_home=phase=="HOME";scene.selected=""
   run.buy_offers=["guild_sword","mechanical_crossbow","rainbow_crystal"];run.sale_offers=["apprentice_sword","wood_shield","health_potion"]
   run.day_summary={"change":1234,"day_bonus":140,"sales":1800,"buys":566,"rerolls":0,"bonuses":0,"perfect":4,"ledger":ShopLedger.blank(true)}
   run.result={"success":false,"cash":1234,"stats":run.stats,"ledger":ShopLedger.blank(true)}
   run.support_offers=["start_melee","start_magic","start_ranged"] if phase=="INITIAL_SUPPORT" else ["perfect_bonus","discount","capacity"]
   scene._render();await capture(scene,size,logical,phase)
   if phase=="INITIAL_SUPPORT":
    scene.selected_support="start_ranged";scene._render();await capture(scene,size,logical,"INITIAL_SUPPORT_SELECTED")
    scene.selected_support="";scene.support_scroll_position=0
  var run: Dictionary=scene.game.run();scene.on_home=false;run.phase="SELL";scene.selected=run.sale_offers[0];scene._render();await capture(scene,size,logical,"SELL_SELECTED")
  run.phase="BUY";scene.selected="guild_sword";scene._render();await capture(scene,size,logical,"BUY_SELECTED")
  scene._item_detail("guild_sword",false);await capture(scene,size,logical,"ITEM_DETAIL");scene._close_modal()
  ShopInventoryView.open(scene);await capture(scene,size,logical,"INVENTORY");scene._close_modal()
  run.cash=0;scene._render();await capture(scene,size,logical,"NO_CASH")
  run.cash=999999;run.inventory={"growth_staff":1,"apprentice_sword":3,"wood_shield":3,"ember_wand":3,"health_potion":3,"pebble_charm":3,"training_bow":2};run.stacks={"growth_staff":77}
  scene._render();await capture(scene,size,logical,"FULL")
  scene._replacement("guild_sword",run.action_seq);await capture(scene,size,logical,"REPLACEMENT");scene._replacement_confirm("guild_sword","growth_staff",run.action_seq);await capture(scene,size,logical,"REPLACEMENT_CONFIRM")
  if scene.selected_replacement!="growth_staff":failures+=1;push_error("Replacement selection lost")
  scene._close_modal();run.day=5;run.customer_index=9;scene._render();await capture(scene,size,logical,"FINAL_BUY")
  var ledger: Dictionary=ShopLedger.blank(false)
  for id in ["cosmic_staff","rainbow_crystal","mechanical_crossbow"]:ShopLedger.record(ledger,id,{"total":12345,"taste":"취향 적중"})
  run.phase="RESULT";run.result={"success":true,"cash":999999,"stats":run.stats,"ledger":ledger};scene._render();await capture(scene,size,logical,"RESULT_FULL")
  # Static PATCH 03 fixtures: no automated run or transactions.
  scene._close_modal();scene.game.data=ShopSaveService.decode(FileAccess.get_file_as_string("res://build/management-save.json"));run=scene.game.run();scene.on_home=false;scene.selected="";scene._render()
  await capture(scene,size,logical,"MG_BUY")
  ShopInventoryView.open(scene);await capture(scene,size,logical,"MG_INVENTORY")
  ShopManagementView.open(scene,"order");await capture(scene,size,logical,"MG_ORDER")
  ShopManagementView.order_confirm(scene,"melee",run.action_seq);await capture(scene,size,logical,"MG_ORDER_CONFIRM")
  ShopManagementView.open(scene,"clear");await capture(scene,size,logical,"MG_CLEAR")
  ShopManagementView.clear_confirm(scene,"wood_shield",run.action_seq);await capture(scene,size,logical,"MG_CLEAR_CONFIRM")
  if scene.selected_order_family!="melee" or scene.selected_clear!="wood_shield":failures+=1;push_error("Management target lost")
  scene._close_modal();run.cash=99
  ShopManagementView.open(scene,"order");await capture(scene,size,logical,"MG_NO_CASH")
  run.cash=1000;run.condition={"id":"shortage","family":"melee"}
  ShopManagementView.open(scene,"order");await capture(scene,size,logical,"MG_SHORTAGE")
  run.condition={"id":"neutral"};run.inventory={"health_potion":3,"linen_bandage":3,"honey_bottle":3};run.stacks={}
  ShopManagementView.open(scene,"order");await capture(scene,size,logical,"MG_SMALL_POOL")
  run.inventory={"apprentice_sword":1,"fire_arrow":2}
  ShopManagementView.open(scene,"clear");await capture(scene,size,logical,"MG_LAST_PERMANENT")
  run.inventory={"apprentice_sword":1,"growth_staff":1,"moon_book":1,"guild_sword":1,"wood_shield":1,"iron_axe":1,"ledger_scroll":1};run.stacks={"growth_staff":77}
  ShopManagementView.clear_confirm(scene,"growth_staff",run.action_seq);await capture(scene,size,logical,"MG_STACK_LOSS")
  run.day=5;run.customer_index=9;run.management=ShopManagement.state(5)
  ShopManagementView.open(scene,"clear");await capture(scene,size,logical,"MG_FINAL_DISABLED")
  scene._close_modal();run.phase="DAY_END";run.day=2;run.management=ShopManagement.state(2)
  run.day_summary={"change":1234,"day_bonus":140,"sales":1800,"buys":266,"rerolls":0,"services":300,"service_stats":{"order_spent":200,"order_count":1,"clear_spent":100,"clear_count":1},"bonuses":0,"perfect":4,"ledger":ledger}
  scene._render();await capture(scene,size,logical,"MG_DAY_END_FULL")
  ShopManagementView.expenses(scene,run.day_summary,run.day_summary.service_stats);await capture(scene,size,logical,"MG_EXPENSES")
  scene._close_modal()
  # PATCH 04: static support selection, chain, impact and historical records.
  scene.game.data=ShopSaveService.decode(FileAccess.get_file_as_string("res://build/support-save.json"));run=scene.game.run();scene.selected_support="";scene.support_scroll_position=0;scene._render()
  await capture(scene,size,logical,"P4_DAY_START")
  var frozen: String=JSON.stringify(scene.game.data)
  var confirm: Button=scene.content.find_child("ConfirmSupport",true,false)
  if not confirm.disabled:failures+=1;push_error("Support confirmation needs explicit selection")
  var candidate: Button=scene.content.find_child("Support_life_chain",true,false);candidate.pressed.emit()
  await capture(scene,size,logical,"P4_DAY_SELECTED")
  confirm=scene.content.find_child("ConfirmSupport",true,false)
  if confirm.disabled or frozen!=JSON.stringify(scene.game.data):failures+=1;push_error("Support inspection mutated state or failed selection")
  scene.support_scroll.scroll_vertical=99999;await process_frame;await process_frame
  await capture(scene,size,logical,"P4_SUPPORT_SCROLLED")
  var third: Button=scene.content.find_child("Support_stock_bundle",true,false)
  if not scene.support_scroll.get_global_rect().intersects(third.get_global_rect()):failures+=1;push_error("Last support must be reachable by scrolling")
  run.support_offers=["perfect_copy","consumable_wrap","variety_sign"];run.inventory={"growth_staff":3,"cosmic_staff":1,"fire_arrow":3,"iron_bolt":1,"violet_elixir":1,"health_potion":1,"wood_shield":1};scene.selected_support="perfect_copy";scene.support_scroll_position=0;scene._render();await capture(scene,size,logical,"P4_LONG_SUPPORT")
  scene.game.data=ShopSaveService.decode(FileAccess.get_file_as_string("res://build/support-chain-save.json"));run=scene.game.run();scene.selected="fire_arrow";scene._render();await capture(scene,size,logical,"P4_CHAIN")
  scene._item_detail("fire_arrow",true);await capture(scene,size,logical,"P4_CHAIN_DETAIL");scene._close_modal()
  run.phase="BUY";run.supports=["stock_bundle","gem_display","variety_sign","cash_safe"];run.cash=1050;run.inventory={"apprentice_sword":2,"wood_shield":1,"ember_wand":1,"training_bow":1,"health_potion":1,"pebble_charm":1,"tri_crystal":1,"amber":1,"honey_bottle":1,"branch_wand":1};scene.selected="";scene._render();await capture(scene,size,logical,"P4_BUY")
  ShopManagementView.clear_confirm(scene,"pebble_charm",run.action_seq);await capture(scene,size,logical,"P4_CLEAR_MULTI");scene._close_modal()
  ShopManagementView.order_confirm(scene,"melee",run.action_seq);await capture(scene,size,logical,"P4_SAFE_ORDER");scene._close_modal()
  ShopInventoryView.open(scene);await capture(scene,size,logical,"P4_FOUR_SUPPORTS");scene._close_modal()
  var body: VBoxContainer=scene._popup("선택한 지원");ShopSupportView.record(scene,body,{"initial_support":"start_magic","supports":run.supports});await capture(scene,size,logical,"P4_SUPPORT_RECORD");scene._close_modal()
  body=scene._popup("이전 지원 기록");ShopSupportView.record(scene,body,null);await capture(scene,size,logical,"P4_UNKNOWN_RECORD");scene._close_modal()
 DirAccess.make_dir_recursive_absolute("res://build")
 var output=FileAccess.open("res://build/layout_geometry.json",FileAccess.WRITE);output.store_string(JSON.stringify(geometry));output.close()
 if failures==0:print("LAYOUT_CHECKS_PASS: %d static screen fixtures; CSS text/touch and modal bounds; no automated playthrough" % fixtures)
 scene.queue_free();await process_frame;quit(1 if failures else 0)
