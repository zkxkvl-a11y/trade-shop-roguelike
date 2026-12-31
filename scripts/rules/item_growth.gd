class_name ShopItemGrowth
extends RefCounted

# Only the controller's committed transaction or a private preview clone is
# mutated. No prices, RNG, recursive events, saves or action sequences here.
const LEDGER="merchant_ledger"
const STEP=300

static func enabled(run: Dictionary, id: String) -> bool:
	return ShopItemRules.version(run)>=3 and id in ShopItemRules.NEW_ITEMS and run.inventory.has(id)

static func cap(id: String) -> int:
	return int(ShopCatalog.item(id).effects.get("stack_cap",1000000))

static func add(run: Dictionary, id: String, amount: int) -> void:
	if not enabled(run,id): return
	run.stacks[id]=mini(cap(id),int(run.stacks.get(id,0))+amount)

static func remainder(run: Dictionary) -> int:
	return int(run.get("item_runtime",{}).get(LEDGER,{}).get("remainder",0))

static func sale(run: Dictionary, sold_id: String) -> void:
	if sold_id=="regulars_sword": add(run,sold_id,1)
	if ShopCatalog.item(sold_id).consumable: add(run,"salvage_crossbow",1)

static func purchase(before: Dictionary, after: Dictionary, paid: int, replacement: String = "") -> void:
	if not enabled(before,LEDGER) or not enabled(after,LEDGER): return
	# A last-copy replacement ends continuous ownership, even when buying another.
	if replacement==LEDGER and int(before.inventory[LEDGER])==1: return
	var old: int=int(after.stacks.get(LEDGER,0))
	var total: int=remainder(after)+paid
	if old>=cap(LEDGER):
		after.item_runtime[LEDGER]={"remainder":0}
		return
	add(after,LEDGER,total/STEP)
	after.item_runtime[LEDGER]={"remainder":0 if int(after.stacks[LEDGER])>=cap(LEDGER) else total%STEP}

static func lines(run: Dictionary, id: String) -> Array:
	if id not in ShopItemRules.NEW_ITEMS: return []
	var n: int=int(run.stacks.get(id,0))
	var value: int=int(ShopCatalog.item(id).effects.stack_value)
	var result: Array=["중첩 %d/%d · 기본가 +%dG" % [n,cap(id),n*value]]
	match id:
		"regulars_sword": result.append("이 검 판매 뒤 +1 · 다음 판매부터 적용")
		"salvage_crossbow": result.append("소모품 판매 뒤 +1 · 보유만으로 성장하지 않아요")
		LEDGER:
			result.append("최대 성장 · 추가 매입액 누적 없음" if n>=cap(id) else "매입 누적 %d/300G · 다음까지 %dG" % [remainder(run),STEP-remainder(run)])
			result.append("할인 후 실제 상품값만 누적 · 처음 확보한 비용 제외")
	if n>=cap(id) and id!=LEDGER: result[1]="최대 성장 · 추가 중첩 없음"
	result.append("여러 개도 거래당 한 번 · 마지막 1개 제거 시 초기화")
	return result

static func change_rows(before: Dictionary, after: Dictionary, id: String, final_purchase: bool = false) -> Array:
	if id not in ShopItemRules.NEW_ITEMS: return []
	var rows: Array=[]
	var old: int=int(before.stacks.get(id,0));var next: int=int(after.stacks.get(id,0))
	if old!=next:
		var text: String="%s · 중첩 %d→%d/%d (기본가 %s%dG)" % [ShopCatalog.item(id).name,old,next,cap(id),"+" if next>old else "",(next-old)*int(ShopCatalog.item(id).effects.stack_value)]
		if final_purchase: text+=" · 이후 판매 없음"
		var row: Dictionary=ShopPreview.entry("trade_growth",id,text,next-old,8)
		row.compact="%s %d→%d/%d · 기본가 %s%dG" % ["장부" if id==LEDGER else ShopCatalog.item(id).name,old,next,cap(id),"+" if next>old else "",(next-old)*int(ShopCatalog.item(id).effects.stack_value)]
		if final_purchase: row.compact+=" · 이후 판매 없음"
		rows.append(row)
	if id==LEDGER and remainder(before)!=remainder(after):
		var row: Dictionary=ShopPreview.entry("spend_progress",id,"행상 장부 · 매입 누적 %d→%d/300G%s" % [remainder(before),remainder(after)," · 최대 성장" if next>=cap(id) else " · 다음까지 %dG" % (STEP-remainder(after))],0,9)
		row.compact="장부 누적 %d→%d/300G" % [remainder(before),remainder(after)]
		if next<=old and remainder(after)<remainder(before):
			row.kind="runtime_loss";row.delta=remainder(after)-remainder(before);row.priority=2
			row.text="행상 장부 · 누적 매입액 %dG 초기화" % (remainder(before)-remainder(after));row.compact=row.text
		rows.append(row)
	return rows
