class_name ShopCatalog
extends RefCounted

static var items: Dictionary = {}
static var customers: Dictionary = {}
static var balance: Dictionary = {}
static var supports: Dictionary = {}
static var conditions: Array = []
const FAMILIES = {"melee":"근접", "magic":"마법", "ranged":"원거리", "life":"생활", "gem":"보석"}
const SUBTYPES = {"sword":"검", "shield":"방패", "axe":"도끼", "wand":"완드", "document":"문서", "bow":"활", "crossbow":"쇠뇌", "arrow":"화살", "potion":"포션", "supply":"잡화", "gem":"보석"}
const RARITIES = ["일반", "특별", "희귀"]

static func initialize() -> void:
	if not items.is_empty(): return
	for entry in read_json("items.json"): items[entry.id] = entry
	for entry in read_json("customers.json"): customers[entry.id] = entry
	balance = read_json("balance.json")
	supports = read_json("supports.json")
	conditions = read_json("conditions.json")

static func read_json(filename: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/" + filename))

static func item(id: String) -> Dictionary:
	initialize()
	return items.get(id, {})

static func support(id: String) -> Dictionary:
	initialize()
	for group in supports.values():
		for entry in group:
			if entry.id == id: return entry
	return {}

static func condition_text(condition: Dictionary) -> String:
	if condition.get("id", "neutral") == "neutral": return "첫 영업일 · 특별한 변수 없음"
	for entry in conditions:
		if entry.id == condition.id:
			return str(entry.description).replace("{family}", FAMILIES.get(condition.get("family", "melee"), "근접"))
	return ""
