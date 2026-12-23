class_name ShopScroll
extends ScrollContainer

# One scroll owner, native Godot touch dragging, click suppression on drag release.
var drag_active: bool=false
var blocked_until: int=0
var last_bookmark: Dictionary={}
var restoring: bool=false

func _ready() -> void:
	horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll_deadzone=16
	mouse_filter=Control.MOUSE_FILTER_STOP
	scroll_started.connect(func(): drag_active=true;blocked_until=Time.get_ticks_msec()+150)
	scroll_ended.connect(func(): cancel_gesture())
	get_v_scroll_bar().value_changed.connect(func(_value: float):
		if not restoring: last_bookmark=bookmark()
	)
	prepare.call_deferred()

func prepare() -> void:
	for child in get_children():
		if not child is ScrollBar: pass_input(child)

static func pass_input(node: Node) -> void:
	if node is Control and not node is ScrollContainer and not node is TextEdit:
		if node.mouse_filter!=Control.MOUSE_FILTER_IGNORE: node.mouse_filter=Control.MOUSE_FILTER_PASS
	for child in node.get_children(): pass_input(child)

static func may_click(button: Control) -> bool:
	var parent: Node=button.get_parent()
	while parent:
		if parent is ShopScroll:
			return not parent.drag_active and not (parent.cancelled and not parent.contacts.is_empty()) and Time.get_ticks_msec()>=parent.blocked_until
		parent=parent.get_parent()
	return true

func bookmark() -> Dictionary:
	var result: Dictionary={"value":scroll_vertical}
	for node in find_children("*","Button",true,false):
		var rect: Rect2=node.get_global_rect()
		if rect.end.y>get_global_rect().position.y and rect.position.y<get_global_rect().end.y:
			result.name=str(node.name);result.offset=rect.position.y-get_global_rect().position.y
			break
	return result

func restore(mark: Dictionary) -> void:
	if mark.is_empty(): return
	restoring=true
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree(): return
	var target=find_child(str(mark.get("name","__none__")),true,false)
	if target is Control:
		scroll_vertical+=roundi(target.get_global_rect().position.y-get_global_rect().position.y-float(mark.get("offset",0)))
	else: scroll_vertical=int(mark.get("value",0))
	restoring=false;last_bookmark=bookmark()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		cancel_gesture()

var view: Control
var finger: int=-1
var origin: Vector2
var origin_scroll: int=0
var cancelled: bool=false
var contacts: Dictionary={}

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or (is_instance_valid(view) and (view.input_locked or (is_instance_valid(view.modal_scroll) and view.modal_scroll!=self))): return
	if event is InputEventScreenTouch:
		if event.pressed:
			if finger!=-1 or not contacts.is_empty():
				contacts[event.index]=true;cancelled=true;block_clicks();return
			if not get_global_rect().has_point(event.position): return
			finger=event.index;contacts[event.index]=true;origin=event.position;origin_scroll=scroll_vertical;cancelled=false
		elif contacts.has(event.index):
			if drag_active or cancelled: block_clicks()
			contacts.erase(event.index)
			if event.index==finger: finger=-1;drag_active=false
	elif event is InputEventScreenDrag and event.index==finger:
		if cancelled: get_viewport().set_input_as_handled();return
		var travel: Vector2=event.position-origin
		var scale_y: float=maxf(0.1,get_viewport().get_stretch_transform().get_scale().y)
		if not drag_active and absf(travel.y)*scale_y>=10:
			drag_active=true;block_clicks()
		if drag_active:
			scroll_vertical=origin_scroll-roundi(travel.y)
			block_clicks();get_viewport().set_input_as_handled()

func block_clicks() -> void:
	blocked_until=Time.get_ticks_msec()+180
	if is_instance_valid(view): view.gesture_block_until=blocked_until

func cancel_gesture() -> void:
	var was_active: bool=finger!=-1 or drag_active or not contacts.is_empty()
	finger=-1;drag_active=false;cancelled=true;contacts.clear()
	if was_active: block_clicks()
