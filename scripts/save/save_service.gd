class_name ShopSaveService
extends RefCounted

const PRIMARY = "hanmok_shop_v1"
const BACKUP = "hanmok_shop_v1_backup"
const FILE = "user://shop-save.json"
const BACKUP_FILE = "user://shop-save.backup.json"
var last_error: String = ""
var recovery_notice: String = ""

static func blank() -> Dictionary:
	return {"schema_version":9,"game_version":"0.12.0","run":{},"profile":{"discovered":[],"records":[],"best":0},"settings":{"sound":true,"fast":false,"reduce_motion":false,"sell_hint_seen":false,"buy_hint_seen":false}}

func _read(key: String) -> String:
	if OS.has_feature("web"):
		var value = JavaScriptBridge.eval("(()=>{try{return localStorage.getItem(%s)||''}catch(e){return '__STORAGE_ERROR__'}})()" % JSON.stringify(key))
		return str(value) if value != null else "__STORAGE_ERROR__"
	var path: String = FILE if key == PRIMARY else BACKUP_FILE
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""

func load_data() -> Dictionary:
	ShopCatalog.initialize()
	var raw: String = _read(PRIMARY)
	if raw == "__STORAGE_ERROR__":
		last_error = "기기 저장소를 사용할 수 없어요. 백업을 내보내 주세요."
		return blank()
	if raw.is_empty(): return blank()
	var parsed = decode(raw)
	if validate(parsed).is_empty():
		var original = normalize(JSON.parse_string(raw))
		if original is Dictionary and original.get("schema_version",0) in [1,2,3,4,5,6,7,8]: save_data(parsed)
		return parsed
	var backup = decode(_read(BACKUP))
	if validate(backup).is_empty():
		recovery_notice = "저장 오류가 있어 최근 정상 백업을 불러왔어요."
		return backup
	last_error = "저장을 읽지 못했어요. 기존 파일은 보존했어요. 설정에서 백업을 가져와 주세요."
	return blank()

func save_data(data: Dictionary) -> bool:
	var error: String = validate(data)
	if not error.is_empty(): last_error = "저장 검증 실패: " + error; return false
	var raw: String = JSON.stringify(data)
	var previous: String = _read(PRIMARY)
	var previous_valid: bool = not previous.is_empty() and validate(decode(previous)).is_empty()
	if OS.has_feature("web"):
		var js: String = "(()=>{try{"
		if previous_valid: js += "localStorage.setItem(%s,%s);" % [JSON.stringify(BACKUP),JSON.stringify(previous)]
		js += "localStorage.setItem(%s,%s);return 'saved'}catch(e){return 'failed'}})()" % [JSON.stringify(PRIMARY), JSON.stringify(raw)]
		# Use the same string boundary as _read; return the save result explicitly
		# before entering the native-file branch in release Web exports.
		var result: String=str(JavaScriptBridge.eval(js))
		if result != "saved":
			last_error = "자동 저장에 실패했어요. 설정에서 백업을 내보내 주세요."
			return false
		last_error = ""
		return true
	else:
		if previous_valid:
			var backup_file = FileAccess.open(BACKUP_FILE, FileAccess.WRITE)
			if backup_file == null: last_error = "백업 파일을 쓰지 못했어요."; return false
			backup_file.store_string(previous); backup_file.close()
		var file = FileAccess.open(FILE + ".tmp", FileAccess.WRITE)
		if file == null: last_error = "저장 파일을 쓰지 못했어요."; return false
		file.store_string(raw); file.flush()
		var write_error: int = file.get_error(); file.close()
		if write_error != OK: last_error = "저장 공간을 확인해 주세요."; return false
		if DirAccess.rename_absolute(FILE + ".tmp", FILE) != OK: last_error = "저장 파일 교체에 실패했어요."; return false
	last_error = ""
	return true

static func decode(raw: String) -> Variant:
	var parsed = normalize(JSON.parse_string(raw))
	if parsed is Dictionary and parsed.get("schema_version",0)==1 and _validate_base(parsed,1).is_empty():
		parsed = migrate_v1(parsed)
	if parsed is Dictionary and parsed.get("schema_version",0)==2 and _validate_v2(parsed).is_empty():
		parsed = migrate_v2(parsed)
	if parsed is Dictionary and parsed.get("schema_version",0)==3 and _validate_v3(parsed).is_empty():
		parsed = migrate_v3(parsed)
	if parsed is Dictionary and parsed.get("schema_version",0)==4 and _validate_v4(parsed).is_empty():
		parsed=migrate_v4(parsed)
	if parsed is Dictionary and parsed.get("schema_version",0) in [5,6,7,8,9] and parsed.get("run") is Dictionary and not parsed.run.is_empty():
		var goal=parsed.run.get("goal_item","")
		if goal is String and not goal.is_empty() and not ShopCatalog.items.has(goal): parsed.run.goal_item=""
	if parsed is Dictionary and parsed.get("schema_version",0)==5 and _validate_v5(parsed).is_empty():
		parsed=migrate_v5(parsed)
	if parsed is Dictionary and parsed.get("schema_version",0)==6 and _validate_v6(parsed).is_empty():
		parsed=migrate_v6(parsed)
	if parsed is Dictionary and parsed.get("schema_version",0)==7 and _validate_v7(parsed).is_empty():
		parsed=migrate_v7(parsed)
	if parsed is Dictionary and parsed.get("schema_version",0)==8 and _validate_v8(parsed).is_empty():
		parsed=migrate_v8(parsed)
	return parsed

static func normalize(value: Variant) -> Variant:
	if value is float and is_finite(value) and value == floor(value): return int(value)
	if value is Array:
		var result: Array = []
		for entry in value: result.append(normalize(entry))
		return result
	if value is Dictionary:
		var result: Dictionary = {}
		for key in value: result[str(key)] = normalize(value[key])
		return result
	return value

static func integral(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floor(float(value)) and value >= low and value <= high

static func _validate_base(data: Variant, expected_schema: int = 2) -> String:
	ShopCatalog.initialize()
	if not data is Dictionary: return "파일 형식"
	if data.get("schema_version", 0) != expected_schema: return "지원하지 않는 저장 버전"
	if not data.get("game_version", null) is String: return "게임 버전"
	if not data.get("run", null) is Dictionary or not data.get("profile", null) is Dictionary or not data.get("settings", null) is Dictionary: return "필수 영역 누락"
	var profile: Dictionary = data.profile
	if not profile.get("discovered", null) is Array or not profile.get("records", null) is Array or not integral(profile.get("best",-1),0,1000000000): return "기록 정보"
	if profile.records.size() > 10: return "기록 개수"
	for id in profile.discovered:
		if not ShopCatalog.items.has(id): return "발견 상품"
	for record in profile.records:
		if not valid_result(record): return "결과 기록"
	for key in ["sound", "fast"]:
		if not data.settings.get(key, null) is bool: return "설정 값"
	if data.settings.has("reduce_motion") and not data.settings.reduce_motion is bool: return "설정 값"
	var run: Dictionary = data.run
	if run.is_empty(): return ""
	if expected_schema<8 and ShopItemRules.version(run)>2: return "저장 버전의 상품 규칙"
	for key in ["id","phase","rng_state","initial_support"]:
		if not run.get(key,null) is String: return "진행 정보 " + key
	if run.phase not in ["INITIAL_SUPPORT","DAY_START","SELL","BUY","DAY_END","RESULT"]: return "진행 단계"
	for key in ["inventory","stacks","condition","stats","day_baseline","day_summary","last_sale","result"]:
		if not run.get(key,null) is Dictionary: return "누락된 데이터 " + key
	for key in ["supports","support_offers","schedule","sale_offers","buy_offers"]:
		if not run.get(key,null) is Array: return "후보 정보 " + key
	for key in ["cash","next_bonus","action_seq"]:
		if not integral(run.get(key,-1),0,1000000000): return "진행 수치 " + key
	if not integral(run.get("day",0),1,5) or not integral(run.get("customer_index",-1),0,9): return "일차 또는 손님 순서"
	if not run.get("abandoned",null) is bool: return "종료 상태"
	if not run.rng_state.is_valid_int(): return "난수 상태"
	for key in ["sale_rerolls","buy_rerolls"]:
		if not integral(run.get(key,-1),0,1): return "재입고 횟수"
	for key in ["sales","buys","rerolls","bonuses","perfect"]:
		if not integral(run.stats.get(key,-1),0,1000000000): return "정산 수치"
	for id in run.inventory:
		if not ShopItemRules.eligible(run,id) or not integral(run.inventory[id],1,3): return "보유 상품"
	for id in run.stacks:
		if not run.inventory.has(id) or not integral(run.stacks[id],0,1000000): return "상품 중첩"
	if ShopRunState.permanent_count(run) < 1 or ShopRunState.total(run) > ShopRunState.capacity(run): return "보유 한도"
	var unique: Dictionary = {}
	for id in run.supports:
		if ShopCatalog.support(id).is_empty() or str(id).begins_with("start_") or unique.has(id): return "운영 지원"
		unique[id] = true
	if run.supports.size() > 4: return "운영 지원 개수"
	for id in run.support_offers:
		if ShopCatalog.support(id).is_empty() or id in run.supports: return "지원 후보"
	if run.phase in ["INITIAL_SUPPORT","DAY_START"] and run.support_offers.size() != 3: return "지원 후보 개수"
	var condition_id: String = str(run.condition.get("id", ""))
	if condition_id not in ["neutral","inflation","reroll_fee","hype","precise","life_sale","shortage"]: return "당일 변수"
	if condition_id in ["hype","shortage"] and not ShopCatalog.FAMILIES.has(run.condition.get("family", "")): return "변수 계열"
	if run.phase in ["SELL","BUY","DAY_END","RESULT"] and run.schedule.size() != 10: return "손님 일정"
	for id in run.schedule:
		if not ShopCatalog.customers.has(id): return "손님 종류"
	for key in ["sale_offers","buy_offers"]:
		unique = {}
		if run[key].size() > 3: return "후보 개수"
		for id in run[key]:
			if not ShopItemRules.eligible(run,id) or unique.has(id): return "후보 중복 또는 종류"
			unique[id] = true
			if key == "sale_offers" and run.phase == "SELL" and not run.inventory.has(id): return "판매 후보 소유권"
	if run.phase == "SELL" and run.sale_offers.is_empty(): return "판매 후보 없음"
	if run.phase == "RESULT" and not valid_result(run.result): return "종료 결과"
	if run.phase in ["SELL","BUY","DAY_END","RESULT"]:
		for key in ["cash","sales","buys","rerolls","bonuses","perfect"]:
			if not integral(run.day_baseline.get(key,-1),0,1000000000): return "일차 시작 정산"
	if run.phase == "DAY_END":
		for key in ["cash","day_bonus","sales","buys","rerolls","bonuses","perfect"]:
			if not integral(run.day_summary.get(key,-1),0,1000000000): return "일차 정산"
		if not integral(run.day_summary.get("change",null),-1000000000,1000000000): return "일차 현금 변화"
	return ""

static func valid_result(record: Variant) -> bool:
	if not record is Dictionary: return false
	if not record.get("id",null) is String or not integral(record.get("cash",-1),0,1000000000): return false
	if not record.get("stats",null) is Dictionary or not record.get("inventory",null) is Dictionary: return false
	if not record.get("success",null) is bool or not record.get("abandoned",null) is bool or not integral(record.get("day",0),1,5): return false
	for key in ["sales","buys","rerolls","bonuses","perfect"]:
		if not integral(record.stats.get(key,-1),0,1000000000): return false
	if record.has("build_snapshot") and not valid_build_snapshot(record.build_snapshot,record.inventory): return false
	for id in record.inventory:
		if id in ShopItemRules.NEW_ITEMS and not record.get("build_snapshot") is Dictionary: return false
		if not ShopCatalog.items.has(id) or not integral(record.inventory[id],1,3): return false
	return true


static func migrate_v1(old: Dictionary) -> Dictionary:
	var data: Dictionary=old.duplicate(true)
	data.schema_version=2; data.game_version="0.2.0"
	data.settings.sell_hint_seen=true; data.settings.buy_hint_seen=true
	if not data.run.is_empty():
		data.run.ledger=ShopLedger.blank(true,int(data.run.action_seq))
		data.run.day_ledger=ShopLedger.blank(true,int(data.run.action_seq))
		if not data.run.day_summary.is_empty(): data.run.day_summary.ledger=ShopLedger.blank(true)
		if not data.run.result.is_empty(): data.run.result.ledger=ShopLedger.blank(true)
	for record in data.profile.records: record.ledger=ShopLedger.blank(true)
	return data

static func _validate_v2(data: Variant, schema: int = 2) -> String:
	var base: String=_validate_base(data,schema)
	if not base.is_empty(): return base
	for key in ["sell_hint_seen","buy_hint_seen"]:
		if not data.settings.get(key,null) is bool: return "안내 설정"
	if not data.run.is_empty():
		for key in ["ledger","day_ledger"]:
			if not valid_ledger(data.run.get(key,null)): return "거래 집계 " + key
		if data.run.phase=="DAY_END" and not valid_ledger(data.run.day_summary.get("ledger",null)): return "일일 상세 집계"
		if data.run.phase=="RESULT" and not valid_ledger(data.run.result.get("ledger",null)): return "최종 상세 집계"
	for record in data.profile.records:
		if not valid_ledger(record.get("ledger",null)): return "과거 상세 집계"
	return ""

static func valid_ledger(ledger: Variant) -> bool:
	if not ledger is Dictionary or not ledger.get("partial",null) is bool: return false
	if not integral(ledger.get("from_seq",-1),0,1000000000): return false
	if not ledger.get("receipts",null) is Dictionary or not ledger.get("counts",null) is Dictionary or not ledger.get("best",null) is Dictionary: return false
	if ledger.receipts.size()!=ledger.counts.size(): return false
	for id in ledger.receipts:
		if not ShopCatalog.items.has(id) or not integral(ledger.receipts[id],1,1000000000) or not integral(ledger.counts.get(id,0),1,50): return false
	if ledger.receipts.is_empty(): return ledger.best.is_empty()
	if not ShopCatalog.items.has(ledger.best.get("id","")) or not ledger.receipts.has(ledger.best.id): return false
	if not integral(ledger.best.get("amount",0),1,int(ledger.receipts[ledger.best.id])) or not ledger.best.get("taste",null) is String: return false
	return true

static func migrate_v2(old: Dictionary) -> Dictionary:
	var data: Dictionary=old.duplicate(true)
	data.schema_version=3;data.game_version="0.3.0"
	if not data.run.is_empty():
		var run: Dictionary=data.run
		run.management=ShopManagement.state(int(run.day))
		run.service_stats=ShopManagement.stats();run.day_service_baseline=ShopManagement.stats()
		run.stats.services=0
		if not run.day_baseline.is_empty(): run.day_baseline.services=0
		if not run.day_summary.is_empty():
			run.day_summary.services=0;run.day_summary.service_stats=ShopManagement.stats()
		if not run.result.is_empty(): _add_legacy_services(run.result)
	for record in data.profile.records: _add_legacy_services(record)
	return data

static func _add_legacy_services(record: Dictionary) -> void:
	record.stats.services=0;record.service_stats=ShopManagement.stats()

static func migrate_v3(old: Dictionary) -> Dictionary:
	var data: Dictionary=old.duplicate(true)
	data.schema_version=4;data.game_version="0.4.0"
	if not data.run.is_empty():
		data.run.support_rules_version=1
		data.run.support_runtime=ShopSupportRules.runtime()
		if not data.run.result.is_empty(): data.run.result.support_snapshot=null
	for record in data.profile.records: record.support_snapshot=null
	return data

static func valid_support_snapshot(value: Variant) -> bool:
	if value==null: return true
	if not value is Dictionary or not value.get("initial_support",null) is String or not value.get("supports",null) is Array: return false
	if value.initial_support!="" and (not value.initial_support.begins_with("start_") or ShopCatalog.support(value.initial_support).is_empty()): return false
	if value.supports.size()>4: return false
	var seen: Array=[]
	for id in value.supports:
		if id not in ShopSupportRules.LEGACY+ShopSupportRules.NEW or id in seen: return false
		seen.append(id)
	return true

static func _validate_v4(data: Variant, schema: int = 4) -> String:
	var error: String=_validate_v3(data,schema)
	if not error.is_empty(): return error
	for record in data.profile.records:
		if not record.has("support_snapshot") or not valid_support_snapshot(record.support_snapshot): return "과거 지원 기록"
	var run: Dictionary=data.run
	if run.is_empty(): return ""
	if not integral(run.get("support_rules_version",0),1,2): return "지원 규칙 버전"
	var runtime=run.get("support_runtime",null)
	if not runtime is Dictionary: return "지원 진행 상태"
	if not runtime.get("previous_family",null) is String or (runtime.previous_family!="" and not ShopCatalog.FAMILIES.has(runtime.previous_family)): return "직전 판매 계열"
	if not integral(runtime.get("reserved_cash",-1),0,120) or int(runtime.reserved_cash) not in [0,120]: return "포장 예약 금액"
	if int(run.support_rules_version)==1 and (runtime.previous_family!="" or runtime.reserved_cash!=0): return "기존 판 지원 상태"
	if runtime.reserved_cash==120 and not ShopSupportRules.enabled(run,"life_chain"): return "포장 예약 지원"
	var allowed: Array=ShopSupportRules.LEGACY.duplicate()
	if int(run.support_rules_version)==2: allowed+=ShopSupportRules.NEW
	for id in run.supports:
		if id not in allowed: return "규칙 버전의 운영 지원"
	if run.initial_support!="" and (not run.initial_support.begins_with("start_") or ShopCatalog.support(run.initial_support).is_empty()): return "초기 지원"
	var seen: Array=[]
	for id in run.support_offers:
		if id in seen: return "지원 후보 중복"
		seen.append(id)
		if run.phase=="INITIAL_SUPPORT":
			if not str(id).begins_with("start_"): return "초기 지원 후보"
		elif run.phase=="DAY_START":
			if id not in allowed: return "운영 지원 후보"
		elif run.phase!="RESULT" or int(run.support_rules_version)!=1: return "지원 후보 단계"
		elif id not in allowed and not str(id).begins_with("start_"): return "과거 종료 지원 후보"
	if run.phase=="RESULT" and (not run.result.has("support_snapshot") or not valid_support_snapshot(run.result.support_snapshot)): return "최종 지원 기록"
	return ""

static func valid_services(stats: Variant, details: Variant, limit: int = 4) -> bool:
	if not stats is Dictionary or not details is Dictionary: return false
	if not integral(stats.get("services",-1),0,1000000000): return false
	for key in ["order_spent","clear_spent"]:
		if not integral(details.get(key,-1),0,1000000000): return false
	for key in ["order_count","clear_count"]:
		if not integral(details.get(key,-1),0,limit): return false
	if int(details.clear_spent)!=int(details.clear_count)*ShopManagement.CLEAR_FEE: return false
	if int(details.order_spent)<int(details.order_count)*200 or int(details.order_spent)>int(details.order_count)*650: return false
	return int(stats.services)==int(details.order_spent)+int(details.clear_spent)

static func _validate_v3(data: Variant, schema: int = 3) -> String:
	var error: String=_validate_v2(data,schema)
	if not error.is_empty(): return error
	for record in data.profile.records:
		if not valid_services(record.stats,record.get("service_stats",null)): return "과거 관리 집계"
	var run: Dictionary=data.run
	if run.is_empty(): return ""
	if not valid_services(run.stats,run.get("service_stats",null)): return "관리 집계"
	if not run.get("day_service_baseline",null) is Dictionary: return "관리 일차 기준"
	var baseline: Dictionary=run.day_service_baseline
	for key in ShopManagement.stats():
		if not integral(baseline.get(key,-1),0,int(run.service_stats[key])): return "관리 일차 기준 값"
	if not valid_services({"services":run.day_baseline.get("services",0)},baseline): return "관리 일차 기준 합계"
	if not run.day_summary.is_empty() and not valid_services(run.day_summary,run.day_summary.get("service_stats",null),1): return "일일 관리 집계"
	if run.phase=="RESULT" and not valid_services(run.result.stats,run.result.get("service_stats",null)): return "최종 관리 집계"
	var m=run.get("management",null)
	if not m is Dictionary: return "관리 상태"
	if not integral(m.get("day",0),1,5) or m.day!=run.day: return "관리 일차"
	for key in ["orders_left","clears_left"]:
		if not integral(m.get(key,-1),0,0 if run.day==1 else 1): return "관리 횟수"
	if m.get("offer_mode","") not in ["normal","ordered"] or not m.get("offer_family",null) is String: return "매입 출처"
	if m.offer_mode=="normal":
		if not m.offer_family.is_empty(): return "일반 매입 계열"
	else:
		if run.phase!="BUY" or run.day==1 or (run.day==5 and run.customer_index==9) or m.orders_left!=0: return "발주 단계"
		if not ShopCatalog.FAMILIES.has(m.offer_family) or run.buy_offers.is_empty(): return "발주 계열"
		var pool: Array=ShopOffers.ordered_pool(run,m.offer_family)
		for id in run.buy_offers:
			if not id in pool: return "발주 후보"
	return ""

static func migrate_v4(old: Dictionary) -> Dictionary:
	var data: Dictionary=old.duplicate(true)
	data.schema_version=5;data.game_version="0.6.0"
	if not data.run.is_empty():
		data.run.item_rules_version=1;data.run.goal_item=""
	return data

static func _validate_v5(data: Variant, schema: int = 5) -> String:
	var error: String=_validate_v4(data,schema)
	if not error.is_empty(): return error
	var run: Dictionary=data.run
	if run.is_empty(): return ""
	if not integral(run.get("item_rules_version",0),1,3 if schema>=8 else 2): return "상품 규칙 버전"
	if not run.get("goal_item",null) is String or (run.goal_item!="" and not ShopItemRules.eligible(run,run.goal_item)): return "목표 상품"
	if ShopItemRules.version(run)<3:
		if run.initial_support in ShopItemRules.NEW_INITIAL: return "기존 판 초기 지원"
		for id in run.support_offers:
			if id in ShopItemRules.NEW_INITIAL: return "기존 판 초기 후보"
		for ledger in [run.ledger,run.day_ledger]:
			for id in ledger.receipts:
				if not ShopItemRules.eligible(run,id): return "기존 판 거래 상품"
		if not run.last_sale.is_empty() and not ShopItemRules.eligible(run,str(run.last_sale.get("id",""))): return "기존 판 판매 기록"
	if int(run.item_rules_version)==1 and int(run.stacks.get("pearl_staff",0))>0: return "기존 판 물결 중첩"
	return ""

static func valid_build_snapshot(value: Variant, inventory: Dictionary) -> bool:
	if value==null: return true
	if not value is Dictionary or not integral(value.get("item_rules_version",0),1,3): return false
	if not value.get("active") is Array or not value.get("stacks") is Dictionary or not value.get("amplifier") is bool: return false
	if value.active.size()>ShopItemRules.pool(value).size(): return false
	var seen: Array=[]
	for id in inventory:
		if not ShopItemRules.eligible(value,id) or not integral(inventory[id],1,3): return false
	for id in value.active:
		if not inventory.has(id) or id in seen: return false
		seen.append(id)
	for id in value.stacks:
		if not inventory.has(id) or not integral(value.stacks[id],0,ShopItemGrowth.cap(id)): return false
	if ShopItemRules.version(value)>=3:
		return valid_item_runtime(value.get("item_runtime"),inventory,value.stacks,3)
	return true

static func migrate_v5(old: Dictionary) -> Dictionary:
	var data: Dictionary=old.duplicate(true)
	data.schema_version=6;data.game_version="0.8.0"
	if not data.run.is_empty():
		data.run.demand_rules_version=1;data.run.demand_rng_state="0"
		data.run.visit_plan=[];data.run.visit_plan_day=0;data.run.last_variant_by_customer={}
	return data

static func _validate_v6(data: Variant, schema: int = 6) -> String:
	var error: String=_validate_v5(data,schema)
	if not error.is_empty() or data.run.is_empty(): return error
	return ShopNeeds.validate(data.run)

static func migrate_v6(old: Dictionary) -> Dictionary:
	var data: Dictionary=old.duplicate(true)
	data.schema_version=7;data.game_version="0.9.0"
	if not data.run.is_empty() and not data.run.last_sale.is_empty(): data.run.last_sale.effect_trace=null
	return data

static func _validate_v7(data: Variant, schema: int = 7) -> String:
	var error: String=_validate_v6(data,schema)
	if not error.is_empty() or data.run.is_empty(): return error
	if not data.run.last_sale.is_empty():
		if not data.run.last_sale.has("effect_trace"): return "거래 효과 기록 누락" # Required even for legacy null.
		if not ShopEffectEvidence.valid(data.run.last_sale.effect_trace,data.run): return "거래 효과 기록"
	return ""


static func migrate_v7(old: Dictionary) -> Dictionary:
	var data: Dictionary=old.duplicate(true)
	data.schema_version=8;data.game_version="0.11.0"
	if not data.run.is_empty(): data.run.item_runtime={}
	return data

static func valid_item_runtime(value: Variant, inventory: Dictionary, stacks: Dictionary, item_version: int) -> bool:
	if not value is Dictionary: return false
	if item_version<3: return value.is_empty()
	for key in value:
		if key!=ShopItemGrowth.LEDGER or not inventory.has(key): return false
		if not value[key] is Dictionary or value[key].size()!=1 or not integral(value[key].get("remainder",-1),0,299): return false
		if int(stacks.get(key,0))>=ShopItemGrowth.cap(key) and int(value[key].remainder)!=0: return false
	return not inventory.has(ShopItemGrowth.LEDGER) or value.has(ShopItemGrowth.LEDGER)

static func _validate_v8(data: Variant,schema: int = 8) -> String:
	var error: String=_validate_v7(data,schema)
	if not error.is_empty() or data.run.is_empty(): return error
	var run: Dictionary=data.run
	for id in run.stacks:
		if not integral(run.stacks[id],0,ShopItemGrowth.cap(id)): return "상품 성장 상한"
	if not valid_item_runtime(run.get("item_runtime"),run.inventory,run.stacks,ShopItemRules.version(run)): return "상품 누적 매입액"
	if run.day_summary.has("build_snapshot"):
		var inventory=run.day_summary.get("build_inventory",run.inventory)
		if not inventory is Dictionary or not valid_build_snapshot(run.day_summary.build_snapshot,inventory): return "일일 조합 기록"
	return ""


static func migrate_v8(old: Dictionary) -> Dictionary:
	var data: Dictionary=old.duplicate(true)
	data.schema_version=9;data.game_version="0.12.0"
	if not data.run.is_empty(): ShopBusiness.install(data.run)
	return data

static func validate(data: Variant) -> String:
	data=normalize(data)
	var error: String=_validate_v8(data,9)
	if not error.is_empty(): return error
	for record in data.profile.records:
		if record.has("business_snapshot"):
			var issue: String=ShopBusiness.validate_snapshot(record.business_snapshot)
			if not issue.is_empty(): return issue
	if data.run.is_empty(): return ""
	error=ShopBusiness.validate(data.run)
	if not error.is_empty(): return error
	error=ShopBusiness.validate_receipt(data.run)
	if not error.is_empty(): return error
	if data.run.day_summary.has("business_stats") and not ShopBusiness.numeric_stats(data.run.day_summary.business_stats): return "일일 영업 정산"
	if data.run.phase=="RESULT" and ShopBusiness.enabled(data.run) and data.run.result.get("business_snapshot")!=ShopBusiness.snapshot(data.run): return "최종 영업 기록"
	return ""
