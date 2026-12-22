class_name ShopLedger
extends RefCounted

static func blank(partial: bool = false, seq: int = 0) -> Dictionary:
	return {"partial":partial,"from_seq":seq,"receipts":{},"counts":{},"best":{}}

static func record(ledger: Dictionary, id: String, quote: Dictionary) -> bool:
	ledger.receipts[id]=int(ledger.receipts.get(id,0))+int(quote.total)
	ledger.counts[id]=int(ledger.counts.get(id,0))+1
	var best: bool=int(quote.total)>int(ledger.best.get("amount",0))
	if best: ledger.best={"id":id,"amount":int(quote.total),"taste":str(quote.taste)}
	return best

static func top(ledger: Dictionary) -> Array:
	var ids: Array=ledger.get("receipts",{}).keys()
	ids.sort_custom(func(a: String,b: String):
		if ledger.receipts[a]!=ledger.receipts[b]: return ledger.receipts[a]>ledger.receipts[b]
		return a<b)
	return ids.slice(0,3)
