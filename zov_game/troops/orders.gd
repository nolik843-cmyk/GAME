extends RefCounted

# Construct a group intent without deciding troop size, path or combat.
static func prepare(actor: int, sources: Array, target: String, sites: Dictionary) -> Dictionary:
	if actor < 0 or actor >= 4 or sources.is_empty() or not sites.has(target):
		return {}
	var unique := []
	for id in sources:
		if not sites.has(id) or sites[id].owner != actor or id in unique:
			return {}
		unique.append(id)
	return {"kind": "dispatch", "sources": unique, "target": target}
