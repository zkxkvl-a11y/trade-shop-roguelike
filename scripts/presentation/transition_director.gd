class_name ShopTransitionDirector
extends Node

signal completed
var active: bool=false
var elapsed: float=0
var duration: float=0
var generation: int=0
var last_key: String=""
var event: ShopActionPresentation
var stage: ShopTransactionStage
var view: Control
var swapped: bool=false
var skip_pending: bool=false
var settings: Dictionary={}

func setup(owner_view: Control) -> void:
	view=owner_view
	stage=ShopTransactionStage.new(); add_child(stage)
	publish_ready(true)

func begin(payload: ShopActionPresentation, anchors: Dictionary, preferences: Dictionary) -> bool:
	var key: String=str(payload.value.run_id)+":"+str(payload.value.seq)
	if active or key==last_key: return false
	last_key=key;generation+=1;event=payload;settings=preferences.duplicate(true)
	elapsed=0;duration=event.duration(settings);swapped=false;skip_pending=false;active=true
	stage.begin(event,anchors,settings)
	publish_ready(false)
	return true

func _process(delta: float) -> void:
	if active: advance(delta)

# Clock-driven, no awaited Tween or timer can leave an orphaned input lock.
func advance(delta: float) -> void:
	if not active: return
	elapsed+=maxf(0,delta)
	if elapsed>=2.5: finish();return
	var progress: float=1.0 if elapsed+0.000001>=duration else clampf(elapsed/duration,0,1)
	if not swapped and progress>=event.swap_fraction():
		swapped=true
		view._apply_changed()
	stage.update_frame(progress,elapsed,swapped)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("document.getElementById('canvas')?.setAttribute('data-hanmok-progress','%0.2f')" % progress)
	view._display_cash(stage.cash_at(progress))
	if swapped: view._display_arrival(progress,elapsed,duration*event.swap_fraction())
	if progress>=1: finish()

func finish(render_latest: bool = true) -> void:
	if not active: return
	active=false;skip_pending=false;generation+=1
	stage.clear()
	if render_latest and is_instance_valid(view):
		view._apply_changed()
		view.input_locked=false
	publish_ready(true)
	completed.emit()

func cancel() -> void:
	finish()

func _input(input: InputEvent) -> void:
	if not active: return
	var pressed: bool=false
	var released: bool=false
	if input is InputEventScreenTouch:
		pressed=input.pressed;released=not input.pressed
	elif input is InputEventMouseButton and input.button_index==MOUSE_BUTTON_LEFT:
		pressed=input.pressed;released=not input.pressed
	elif input is InputEventKey and input.keycode in [KEY_SPACE,KEY_ENTER] and not input.echo:
		pressed=input.pressed;released=not input.pressed
	else: return
	# Consume both edges. The release that skips cannot press the next scene's button.
	get_viewport().set_input_as_handled()
	if pressed and elapsed>=0.18: skip_pending=true
	if released and skip_pending: finish()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT] and active: finish()

func _exit_tree() -> void:
	if is_instance_valid(stage): stage.clear()
	if is_instance_valid(view): view.input_locked=false

func publish_ready(ready: bool) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("document.getElementById('canvas')?.setAttribute('data-hanmok-input-ready','%d')" % (1 if ready else 0))
