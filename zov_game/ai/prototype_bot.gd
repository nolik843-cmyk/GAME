extends RefCounted

# Only select a target. The bot never changes the match.
static func choose(actor: int, difficulty: int, snapshot: Dictionary) -> String:
	var ids := snapshot.keys().filter(func(id): return snapshot[id][0] != actor)
	if ids.is_empty():
		return ""
	if difficulty == 0:
		return ids.pick_random()
	ids.sort_custom(func(a, b): return snapshot[a][1] < snapshot[b][1])
	return ids.front() if difficulty == 1 else ids.back()
