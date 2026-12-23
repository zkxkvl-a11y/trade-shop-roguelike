class_name ShopCustomerDialogue
extends RefCounted

# Authored presentation only. Never advances the trading RNG or recalculates a receipt.
static var entries: Dictionary = {}
const BUY_FALLBACK = "제 물건도 한번 살펴보시겠어요?"

static func initialize() -> void:
	if entries.is_empty(): entries=ShopCatalog.read_json("customer_dialogues.json")

static func request_entry(run: Dictionary, customer: Dictionary) -> Dictionary:
	initialize()
	var visit: Dictionary=ShopNeeds.context(run,customer)
	if not visit.is_empty(): return ShopNeeds.request(visit.need_id,visit.request_id).duplicate()
	var choices: Array=entries.get(customer.get("id",""),{}).get("requests",[])
	if choices.is_empty(): return {"id":"fallback","text":str(customer.get("line","어떤 물건이 있는지 보여주세요."))}
	# Stable across redraw, reroll, resize and restore; independent of process hash/RNG.
	var key: String=str(run.get("id",""))+":"+str(customer.get("id",""))
	var index: int=0
	for byte in key.to_utf8_buffer(): index=(index*31+int(byte))%choices.size()
	index=(index+int(run.get("day",1))+int(run.get("customer_index",0)))%choices.size()
	return choices[index].duplicate()

static func request_text(run: Dictionary, customer: Dictionary) -> String:
	return str(request_entry(run,customer).text)

static func outcome(quote: Dictionary) -> String:
	if quote.get("perfect",false): return "perfect"
	return {"좋아함":"like","보통":"neutral","꺼려함":"dislike"}.get(quote.get("taste",""),"neutral")

static func reaction(customer: Dictionary, quote: Dictionary) -> String:
	initialize()
	var author: Dictionary=entries.get(customer.get("id",""),{})
	var special: Dictionary=author.get("needs",{}).get(quote.get("need_id",""),{}).get("reactions",{})
	var key: String=outcome(quote)
	if special.has(key): return str(special[key])
	var lines: Dictionary=author.get("reactions",{})
	return str(lines.get(outcome(quote),lines.get("neutral","거래 고마워요. 잘 챙겨둘게요.")))

static func panel_text(run: Dictionary, customer: Dictionary) -> String:
	if run.get("phase","")=="SELL": return request_text(run,customer)
	var receipt: Dictionary=run.get("last_sale",{})
	if receipt.is_empty() or not ShopCatalog.items.has(receipt.get("id","")): return BUY_FALLBACK
	return reaction(ShopCatalog.customers.get(receipt.get("customer_id",""),customer),receipt)
