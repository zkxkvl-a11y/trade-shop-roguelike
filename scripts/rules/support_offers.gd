class_name ShopSupportOffers
extends RefCounted

static func daily(run: Dictionary, rng: RandomNumberGenerator) -> Array:
	# Keep the exact original pool order and sampler for existing saves.
	if int(run.get("support_rules_version",1))==1:
		var legacy: Array=[]
		for id in ShopSupportRules.LEGACY:
			if not id in run.supports: legacy.append(id)
		return ShopOffers.sample_unique(legacy,3,rng)
	var remaining: Array=[]
	for id in ShopSupportRules.LEGACY+ShopSupportRules.NEW:
		if not id in run.supports: remaining.append(id)
	var result: Array=[]
	for slot in range(3):
		var pool: Array=[]
		for id in remaining:
			if slot==0 and id in ShopSupportRules.NEW and ShopSupportRules.connected(run,id): pool.append(id)
			elif slot==1 and id in ShopSupportRules.LEGACY: pool.append(id)
			elif slot==2: pool.append(id)
		if pool.is_empty() and slot==0:
			for id in remaining:
				if id in ShopSupportRules.NEW: pool.append(id)
		if pool.is_empty(): pool=remaining.duplicate()
		if pool.is_empty(): break
		pool.sort()
		var chosen: String=pool[rng.randi_range(0,pool.size()-1)]
		result.append(chosen);remaining.erase(chosen)
	return result
