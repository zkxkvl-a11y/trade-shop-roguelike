class_name ShopCustomerSchedule
extends RefCounted

static func create(rng: RandomNumberGenerator) -> Array:
	var ids: Array = ShopCatalog.customers.keys()
	var extras: Array = ShopOffers.sample_unique(ids, 2, rng)
	var remaining: Array = ids + extras
	var result: Array = []
	# Choose a highest-remaining-count type first, with seeded ties. This cannot strand a duplicate.
	while not remaining.is_empty():
		var options: Array = []
		var highest: int = -1
		for id in ids:
			if not result.is_empty() and result.back() == id: continue
			var count: int = remaining.count(id)
			if count <= 0: continue
			if count > highest: options = [id]; highest = count
			elif count == highest: options.append(id)
		var chosen: String = options[rng.randi_range(0, options.size()-1)]
		result.append(chosen); remaining.erase(chosen)
	return result
