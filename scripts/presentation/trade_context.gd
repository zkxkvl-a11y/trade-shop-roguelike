class_name ShopTradeContext
extends RefCounted

const CATALOG = 0
const SALE_SELECTED = 1
const BUY = 2

static func can_quote(run: Dictionary, id: String, selected: String, context: int) -> bool:
	return context==SALE_SELECTED and run.get("phase","")=="SELL" and id==selected and id in run.get("sale_offers",[]) and run.get("inventory",{}).has(id)

static func quote(run: Dictionary, id: String, customer: Dictionary, selected: String, context: int) -> Dictionary:
	return ShopPrices.sale(run,id,customer) if can_quote(run,id,selected,context) else {}
