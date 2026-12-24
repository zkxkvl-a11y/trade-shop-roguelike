class_name ShopNavigationView
extends RefCounted

static func active(v: Control) -> bool:
	return not v.game.run().is_empty() and v.game.run().phase!="RESULT"

static func progress(run: Dictionary) -> String:
	if run.is_empty(): return "새로운 영업을 준비해요"
	var phase: String=str(run.phase)
	if phase=="INITIAL_SUPPORT": return "시작 준비 중"
	if phase=="DAY_START": return "%d일차 · 영업 준비" % run.day
	if phase=="DAY_END": return "%d일차 · 영업 마감" % run.day
	if phase=="RESULT": return "영업 완료"
	return "%d일차 · %d번째 손님 · %s" % [run.day,int(run.customer_index)+1,"상품 판매" if phase=="SELL" else "상품 매입"]

static func home(v: Control) -> void:
	var title: Label=v._label("한몫상점",70);title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;v.content.add_child(title)
	var subtitle: Label=v._label("팔아서 벌고, 사서 조합하고.",28,v.GOLD);subtitle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;v.content.add_child(subtitle)
	var portraits: HBoxContainer=HBoxContainer.new();portraits.alignment=BoxContainer.ALIGNMENT_CENTER;v.content.add_child(portraits)
	for i in [0,2,7]: portraits.add_child(v._texture(ShopArt.portrait(i),112))
	var card: VBoxContainer=v._panel(v.content)
	card.add_child(v._wrap(progress(v.game.run()) if active(v) else "5일 뒤 현금 25,000G에 도전",28,v.GOLD))
	if active(v):
		card.add_child(v._wrap("보유 현금 %sG · 상품 %d개" % [v._money(v.game.run().cash),ShopRunState.total(v.game.run())],28))
	else: card.add_child(v._wrap("손님의 말을 읽고, 나만의 조합을 키워요.",26,v.MUTED))
	if active(v):
		var resume: Button=v._button("이어 하기",func(): v.on_home=false;v._render(),true)
		resume.name="ContinueGame";resume.set_meta("dock","bottom");v.content.add_child(resume)
	var start: Button=v._button("새 게임 시작",func(): request(v),not active(v));start.name="NewGame";start.set_meta("dock","bottom");v.content.add_child(start)
	var row: HBoxContainer=HBoxContainer.new();row.set_meta("dock","bottom");v.content.add_child(row)
	for pair in [["상품 도감",v._collection],["최근 기록",v._records],["설정",v._settings]]:
		var b: Button=v._button(pair[0],pair[1]);b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(b)
	var footer: Label=v._label("최고 %sG · PATCH 10 / v0.10.0" % v._money(v.game.data.profile.best),24,v.MUTED)
	footer.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;footer.set_meta("dock","bottom");v.content.add_child(footer)
	v._layout_main()

static func menu(v: Control) -> void:
	var body: VBoxContainer=v._popup("상점 메뉴")
	body.add_child(v._wrap(progress(v.game.run()),26,v.MUTED))
	if not v.on_home:
		var resume: Button=v._button("게임 계속",v._close_modal,true);resume.name="ResumeGame";body.add_child(resume)
		body.add_child(v._button("홈으로 · 진행 유지",func(): v.on_home=true;v._close_modal();v._render()))
	var start: Button=v._button("새 게임 시작",func(): request(v,true));start.name="MenuNewGame";body.add_child(start)
	body.add_child(v._label("상점 정보",28,v.GOLD))
	for pair in [["상품 도감",v._collection],["최근 기록",v._records],["거래 방법 다시 보기",v._help]]: body.add_child(v._button(pair[0],pair[1]))
	body.add_child(v._label("설정",28,v.GOLD))
	for pair in [["sound","소리"],["fast","빠른 연출"],["reduce_motion","동작 줄이기"]]:
		var key: String=pair[0]
		body.add_child(v._button(pair[1]+": "+("켜짐" if v.game.data.settings.get(key,false) else "꺼짐"),func():
			v.game.setting(key,not v.game.data.settings.get(key,false));v.feedback.settings=v.game.data.settings
			v.atmosphere.reduced=v.game.data.settings.get("reduce_motion",false);menu(v)))
	body.add_child(v._label("저장 관리",28,v.GOLD))
	body.add_child(v._button("저장 백업 내보내기",v._export_backup));body.add_child(v._button("저장 백업 가져오기",v._import_screen))
	body.add_child(v._wrap("결정마다 이 기기에 자동 저장해요. 다른 주소·브라우저와는 공유되지 않아요.",26,v.MUTED))
	if not v.game.saver.last_error.is_empty(): body.add_child(v._wrap(v.game.saver.last_error,26,v.RED))
	if active(v):
		body.add_child(v._label("영업 종료",28,v.RED))
		var finish: Button=v._button("이번 영업 마치기",v._abandon_confirm);finish.add_theme_color_override("font_color",v.RED);body.add_child(finish)
	body.add_child(v._label("PATCH 10 · v0.10.0",26,v.MUTED))
	if active(v):
		if ShopNeeds.version(v.game.run())==1: body.add_child(v._wrap("기존 손님 요청 유지 · 새 게임부터 다른 용무로 방문해요.",26,v.MUTED))
		if ShopItemRules.version(v.game.run())==1: body.add_child(v._wrap("기존 상품 효과 유지 · 새 게임부터 신규 연결 적용",26,v.MUTED))
		if int(v.game.run().support_rules_version)==1: body.add_child(v._wrap("기존 지원 유지 · 새 게임부터 신규 지원 적용",26,v.MUTED))

static func request(v: Control, from_menu: bool=false) -> void:
	if v.input_locked: return
	var id: String=str(v.game.run().get("id",""));var seq: int=int(v.game.run().get("action_seq",-1))
	if not active(v): execute(v,id,seq,from_menu);return
	confirmation(v,id,seq,from_menu)

static func confirmation(v: Control,id: String,seq: int,from_menu: bool,error: String="") -> void:
	var back: Callable=func():
		if from_menu: menu(v)
		else: v._close_modal()
	var body: VBoxContainer=v._popup("새 게임을 시작할까요?",back,610)
	body.add_child(v._wrap(progress(v.game.run())+"\n현금 %sG" % v._money(v.game.run().cash),28,v.GOLD))
	body.add_child(v._wrap("이번 영업을 중도 마감하고 새 게임을 시작해요. 이번 판의 현금과 상품은 이어지지 않아요.",26,v.RED))
	body.add_child(v._wrap("발견 도감·최고 기록·설정 유지\n최근 영업은 최대 10개까지 기록해요.",26,v.MUTED))
	if not error.is_empty(): body.add_child(v._wrap(error,26,v.RED))
	var cancel: Button=v.modal_footer.get_child(0);cancel.text="취소";cancel.name="CancelNewGame"
	var confirm: Button=v._button("종료하고 새 게임" if error.is_empty() else "다시 시도",func(): execute(v,id,seq,from_menu),true)
	confirm.name="ConfirmNewGame";confirm.size_flags_horizontal=Control.SIZE_EXPAND_FILL;v.modal_footer.add_child(confirm)

static func execute(v: Control,id: String,seq: int,from_menu: bool) -> void:
	if v.input_locked: return
	v.input_locked=true;v.capturing_action=true
	var ok: bool=v.game.new_game(id,seq)
	v.game._restart_trace("view result="+str(ok))
	v.capturing_action=false;v.input_locked=false
	if ok:
		v._reset_run_view();v.on_home=false;v._apply_changed();v.transitions.publish_ready(true)
		v.feedback.play("새로운 영업을 준비해요.","day")
	elif active(v): confirmation(v,id,seq,from_menu,v.game.new_game_error)
	else:
		var body: VBoxContainer=v._popup("새 게임을 시작하지 못했어요",Callable(),430)
		body.add_child(v._wrap(v.game.new_game_error,26,v.RED))
		var retry: Button=v._button("다시 시도",func(): execute(v,id,seq,from_menu),true);retry.size_flags_horizontal=Control.SIZE_EXPAND_FILL;v.modal_footer.add_child(retry)
