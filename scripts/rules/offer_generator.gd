class_name ShopOffers
extends RefCounted

static func sample_unique(pool: Array, count: int, rng: RandomNumberGenerator) -> Array:
	var available: Array = pool.duplicate()
	var result: Array = []
	while not available.is_empty() and result.size() < count:
		var index: int = rng.randi_range(0, available.size()-1)
		result.append(available[index]); available.remove_at(index)
	return result

static func ordered_pool(run: Dictionary, family: String) -> Array:
	var pool: Array=[]
	if not ShopCatalog.FAMILIES.has(family): return pool
	if run.condition.id=="shortage" and run.condition.get("family","")==family: return pool
	var weights: Array=ShopCatalog.balance.rarity_weights[int(run.day)-1]
	for id in ShopItemRules.pool(run):
		var item: Dictionary=ShopCatalog.item(id)
		if item.family==family and int(run.inventory.get(id,0))<3 and int(weights[int(item.rarity)])>0: pool.append(id)
	return pool

static func ordered(run: Dictionary, family: String, rng: RandomNumberGenerator) -> Array:
	var groups: Array=[[],[],[]]
	for id in ordered_pool(run,family): groups[int(ShopCatalog.item(id).rarity)].append(id)
	var weights: Array=ShopCatalog.balance.rarity_weights[int(run.day)-1]
	var result: Array=[]
	for _slot in range(3):
		var total: int=0
		for rarity in range(3):
			if not groups[rarity].is_empty(): total+=int(weights[rarity])
		if total<=0: break
		var roll: int=rng.randi_range(1,total)
		for rarity in range(3):
			if groups[rarity].is_empty(): continue
			roll-=int(weights[rarity])
			if roll<=0:
				var index: int=rng.randi_range(0,groups[rarity].size()-1)
				result.append(groups[rarity][index]);groups[rarity].remove_at(index)
				break
	return result

static func sale(run: Dictionary, rng: RandomNumberGenerator) -> Array:
	var ids: Array = run.inventory.keys()
	ids.sort()
	return sample_unique(ids, 3, rng)

static func buy(run: Dictionary, rng: RandomNumberGenerator) -> Array:
	var groups: Array = [[],[],[]]
	for id in ShopItemRules.pool(run):
		var item: Dictionary = ShopCatalog.item(id)
		if int(run.inventory.get(id, 0)) >= int(ShopCatalog.balance.max_copies): continue
		if run.condition.id == "shortage" and item.family == run.condition.get("family", ""): continue
		groups[int(item.rarity)].append(id)
	var weights: Array = ShopCatalog.balance.rarity_weights[int(run.day)-1]
	var result: Array = []
	for _slot in range(3):
		var total: int = 0
		for rarity in range(3):
			if not groups[rarity].is_empty(): total += int(weights[rarity])
		if total <= 0: break
		var roll: int = rng.randi_range(1, total)
		for rarity in range(3):
			if groups[rarity].is_empty(): continue
			roll -= int(weights[rarity])
			if roll <= 0:
				var index: int = rng.randi_range(0, groups[rarity].size()-1)
				result.append(groups[rarity][index]); groups[rarity].remove_at(index)
				break
	return result
