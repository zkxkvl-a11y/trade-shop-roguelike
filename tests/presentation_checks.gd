extends SceneTree

var failures: int=0
var checks: int=0
var scene: Control
var geometry: Dictionary={}

func _initialize() -> void: call_deferred("run_checks")
func expect(value: bool, message: String) -> void:
	checks+=1
	if not value: failures+=1;push_error(message)

func fixture(kind: String) -> ShopRunController:
	var game=ShopRunController.new(false);game.start(77);game.choose_support(game.run().support_offers[0],game.run().action_seq)
	ShopTestFixtures.legacy_customers(game.run())
	var run: Dictionary=game.run()
	run.day=3;run.cash=6000;run.condition={"id":"neutral"};run.management=ShopManagement.state(3)
	run.inventory={"apprentice_sword":1,"wood_shield":1,"growth_staff":1,"cosmic_staff":1,"honey_bottle":1,"fire_arrow":1}
	run.stacks={"growth_staff":6,"cosmic_staff":7}
	run.sale_offers=["apprentice_sword","fire_arrow","honey_bottle"];run.buy_offers=["apprentice_sword","guild_sword","rainbow_crystal"]
	run.supports=["stock_bundle","day_bonus"]
	run.phase="SELL" if kind in ["sale","big","consume","perfect"] else "BUY"
	if kind=="big": run.sale_offers=["cosmic_staff"];run.stacks.cosmic_staff=500
	if kind=="perfect":
		for id in ShopCatalog.customers:
			if ShopCatalog.customers[id].subtype==ShopCatalog.item("apprentice_sword").subtype: run.schedule[0]=id;break
	if kind=="support": run.phase="DAY_START";run.supports=[];run.support_offers=["stock_bundle","day_bonus","cash_safe"]
	if kind=="initial":
		game.start(77)
	if kind in ["closing","final"]:
		run.customer_index=9;run.supports=["day_bonus","cash_safe"];run.cash=3900
		if kind=="final":run.day=5;run.management=ShopManagement.state(5)
	if kind=="day":
		run.customer_index=9;game.skip_buy(run.action_seq)
	return game

func perform(game: ShopRunController,kind: String) -> bool:
	var seq: int=game.run().action_seq
	match kind:
		"sale","perfect":return game.sell("apprentice_sword",seq)
		"big":return game.sell("cosmic_staff",seq)
		"consume":return game.sell("fire_arrow",seq)
		"buy","closing","final":return game.buy("apprentice_sword",seq)
		"skip":return game.skip_buy(seq)
		"reroll":return game.reroll(seq)
		"order":return game.place_order("melee",seq)
		"clear":return game.clear_stock("wood_shield",seq)
		"support":return game.choose_support("stock_bundle",seq)
		"initial":return game.choose_support(game.run().support_offers[0],seq)
		"day":return game.next_day(seq)
		"abandon":return game.abandon(seq)
	return false

func restore(data: Dictionary) -> void:
	scene.transitions.cancel();scene.game.data=data.duplicate(true);scene.game.persist_enabled=false
	scene.game.last_feedback={};scene.game.last_presentation={};scene.on_home=false;scene.input_locked=false
	scene._close_modal();scene._render()

func run_checks() -> void:
	scene=load("res://scenes/shop/shop.tscn").instantiate();root.add_child(scene);await process_frame
	scene.game.persist_enabled=false;scene.transitions.set_process(false)
	var size: Vector2i=Vector2i(540,1200);root.size=size;scene.size=size
	for kind in ["sale","perfect","big","consume","buy","skip","reroll","order","clear","support","initial","closing","final","day","abandon"]:
		var game: ShopRunController=fixture(kind)
		var before: Dictionary=game.data.duplicate(true)
		expect(perform(game,kind),kind+" fixed action allowed")
		var expected: String=JSON.stringify(game.run())
		var payload=ShopActionPresentation.new(game.last_presentation)
		expect(payload.value.is_read_only() and payload.value.before.inventory.is_read_only(),kind+" immutable snapshot")
		expect(ShopSaveService.validate(game.data).is_empty(),kind+" valid committed save")
		if kind=="big":expect(payload.value.tier=="big","first day threshold is a big sale")
		if kind=="buy":
			expect(payload.value.trade_growth.is_empty() and not payload.value.visit_growth.is_empty(),"purchase and visit growth have separate causes")
			expect(payload.value.combos.filter(func(row: Dictionary):return row.source_id=="stock_bundle").size()==1,"bundle activation grouped once")
		if kind=="closing":expect(payload.value.after.cash==payload.value.transaction.cash+ShopEffects.day_cash(payload.value.transaction),"closing uses cash after purchase")
		if kind=="final":expect(payload.value.tier=="result" and payload.duration({})==1.7,"final replaces ordinary close duration")
		if kind=="sale":expect(game.run().inventory.apprentice_sword==before.run.inventory.apprentice_sword,"persistent sale never removes copy")
		if kind=="consume":expect(not game.run().inventory.has("fire_arrow"),"consumable removes exactly last copy")
		for mode in [{"fast":false,"sound":false},{"fast":true,"sound":false},{"reduce_motion":true,"sound":false}]:
			restore(before);scene.game.data.settings.merge(mode,true);scene.selected="apprentice_sword"
			await process_frame;await process_frame
			var old_content: int=scene.content.get_child(0).get_instance_id()
			scene._act(func(): return perform(scene.game,kind))
			expect(scene.transitions.active and scene.input_locked,kind+" input locked through presentation")
			expect(scene.content.get_child(0).get_instance_id()==old_content,kind+" old scene retained immediately after commit")
			expect(JSON.stringify(scene.game.run())==expected,kind+" result committed before visual finish")
			var frozen: String=JSON.stringify(scene.game.data)
			var committed_seq: int=scene.game.run().action_seq
			scene._act(func():return perform(scene.game,kind))
			expect(scene.game.run().action_seq==committed_seq,kind+" duplicate tap blocked")
			var length: float=scene.transitions.duration
			for part in [0.12,0.20,0.30,0.38]:
				scene.transitions.advance(length*part)
				expect(JSON.stringify(scene.game.data)==frozen,kind+" presentation never mutates save")
				if scene.transitions.active and not scene.on_home:
					var visible_cash: int=scene.transitions.stage.cash_at(clampf(scene.transitions.elapsed/length,0,1))
					var goal_label=scene.content.find_child("GoalLabel",true,false)
					if goal_label is Label: expect(goal_label.text=="목표 25,000G · "+("달성 중" if visible_cash>=25000 else "%sG 남음" % scene._money(25000-visible_cash)),kind+" goal agrees with animated cash")
			expect(not scene.transitions.active and not scene.input_locked,kind+" input ready on completion")
			expect(not scene.transitions.stage.canvas.visible,kind+" overlay removed")
			expect(scene.transitions.stage.players.all(func(player: AudioStreamPlayer):return not player.playing),kind+" audio cleaned")
			# Replaying this same presentation cannot repeat or block a committed action.
			expect(not scene.transitions.begin(scene.transitions.event,{},mode),kind+" same action presentation deduplicated")
			# Reset presentation identity for an independent copy of a fixture, not production state.
			scene.transitions.last_key=""
	# Rapid skip is release-gated and has no effect on the next action.
	var base: Dictionary=fixture("sale").data.duplicate(true)
	restore(base);await process_frame;await process_frame
	scene._act(func():return perform(scene.game,"sale"));scene.transitions.advance(0.19)
	var settled: String=JSON.stringify(scene.game.data)
	var touch=InputEventScreenTouch.new();touch.index=0;touch.pressed=true;scene.transitions._input(touch)
	expect(scene.transitions.active,"skip waits for touch release")
	touch.pressed=false;scene.transitions._input(touch)
	expect(not scene.input_locked and JSON.stringify(scene.game.data)==settled,"skip consumes release without second trade")
	for interruption in ["resize","focus","external","watchdog"]:
		scene.transitions.last_key="";restore(base);await process_frame;await process_frame
		scene._act(func():return perform(scene.game,"sale"));scene.transitions.advance(.12)
		var result: String=JSON.stringify(scene.game.data)
		match interruption:
			"resize":scene.last_view_size=Vector2.ZERO;scene._resize()
			"focus":scene.transitions._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
			"external":expect(scene.game.import_backup(result).is_empty(),"restore committed snapshot mid-animation")
			"watchdog":scene.transitions.advance(2.6)
		expect(not scene.input_locked and not scene.transitions.active,interruption+" releases input")
		expect(JSON.stringify(scene.game.data)==result,interruption+" does not replay transaction")
	# Existing schema-4 settings with no optional preference remain valid and unchanged.
	var old: Dictionary=base.duplicate(true);old.settings.erase("reduce_motion")
	expect(ShopSaveService.validate(old).is_empty(),"old settings accepted without migration")
	old.settings.reduce_motion="yes";expect(not ShopSaveService.validate(old).is_empty(),"malformed preference rejected")
	# Threshold and grouped positive-condition semantics use actual prior state, not text.
	var big: ShopRunController=fixture("big");big.run().day_ledger.best={"id":"cosmic_staff","amount":2000,"taste":"보통"}
	perform(big,"big");expect(ShopActionPresentation.new(big.last_presentation).value.tier!="big","strong big-sale effect at most once per recorded day")
	var same: Dictionary=base.run.duplicate(true)
	expect(ShopActionPresentation.conditions(same,same).is_empty(),"active unchanged condition never re-celebrates")
	# Save fixtures for brief browser inspection; no automated complete run.
	for kind in ["sale","big","buy","closing","final"]:
		var data: Dictionary=fixture(kind).data
		var file=FileAccess.open("res://build/presentation-"+kind+".json",FileAccess.WRITE);file.store_string(JSON.stringify(data));file.close()
	# Verify the transient receipt at supported portrait/fold widths and useful frames.
	for viewport in [Vector2i(320,568),Vector2i(360,800),Vector2i(412,915),Vector2i(768,900)]:
		var logical=Vector2i(540,maxi(960,roundi(viewport.y*540.0/viewport.x)))
		if float(viewport.x)/viewport.y>540.0/960.0:logical=Vector2i(roundi(viewport.x*960.0/viewport.y),960)
		root.size=logical;scene.size=logical
		var key: String="%dx%d" % [viewport.x,viewport.y];geometry[key]={}
		for kind in ["sale","big","buy","closing","final","support"]:
			scene.transitions.last_key="";restore(fixture(kind).data);scene.selected="cosmic_staff" if kind=="big" else "apprentice_sword"
			await process_frame;await process_frame
			var buttons: Array=[]
			for button in scene.content.find_children("*","Button",true,false):
				var rect: Rect2=button.get_global_rect();buttons.append({"name":str(button.name),"text":button.text,"x":rect.get_center().x,"y":rect.get_center().y})
			geometry[key]["P5_"+kind]={"canvas":[logical.x,logical.y],"buttons":buttons}
			scene._act(func():return perform(scene.game,kind))
			for part in [0.24,0.16,0.20,0.20]:
				scene.transitions.advance(scene.transitions.duration*part);await process_frame;await process_frame
				var hint: PanelContainer=scene.transitions.stage.hint_panel
				expect(hint.size.y<=80 and hint.get_global_rect().end.y<=logical.y,"skip hint remains a compact single line "+key)
				var receipt: PanelContainer=scene.transitions.stage.receipt
				expect(receipt.get_global_rect().position.x>=0 and receipt.get_global_rect().end.x<=logical.x and receipt.get_global_rect().end.y<=logical.y,"receipt inside "+key+" "+kind+" "+str(receipt.get_global_rect())+" canvas="+str(scene.transitions.stage.canvas.size))
				for label in [scene.transitions.stage.title,scene.transitions.stage.amount,scene.transitions.stage.detail]:
					expect(label.get_theme_font_size("font_size")*float(viewport.y)/logical.y>=15,"transient text readable "+key)
			scene.transitions.finish()
	var output=FileAccess.open("res://build/presentation_geometry.json",FileAccess.WRITE);output.store_string(JSON.stringify(geometry));output.close()
	if failures==0:print("PRESENTATION_CHECKS_PASS: %d fixed checks; immutable outcomes, clock, skip, interruptions and four viewports" % checks)
	scene.queue_free();scene=null
	await process_frame
	# AudioStreamPlayer.stop queues playback cleanup for the audio mixer.
	# Allow native dummy-audio buffers to drain once before closing the process.
	await create_timer(maxf(0.25,AudioServer.get_time_to_next_mix()*2+0.05)).timeout
	# Return this coroutine first, releasing its fixture controllers and snapshots.
	call_deferred("finish_checks")

func finish_checks() -> void:
	quit(1 if failures else 0)
