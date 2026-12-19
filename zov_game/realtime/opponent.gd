extends RefCounted

static func play(match_state, actor: int):
	var best := INF
	var order := {}
	for source in match_state.sites.values():
		if source.owner != actor or source.power < 2:
			continue
		for target in match_state.sites.values():
			if target.owner == actor:
				continue
			var distance: float = source.pos.distance_to(target.pos)
			var expected: float = target.power
			if target.owner != 3:
				expected += distance/match_state.stats(actor).speed*match_state.stats(target.owner).growth
			if expected >= source.power:
				continue
			var score: float = distance+expected*12
			if score < best:
				best = score
				order = {"kind":"dispatch","sources":[source.id],"target":target.id}
	if not order.is_empty():
		match_state.command(actor,order)
	elif match_state.difficulty > 0:
		# Coordinate sources when a single garrison cannot break the defense.
		var sources := []
		var total := 0
		var goal := ""
		for site in match_state.sites.values():
			if site.owner==actor:
				if site.power>=3:
					sources.append(site.id)
					total += site.power
			elif site.power < best:
				best = site.power
				goal = site.id
		if goal and sources.size()>1 and total>best+5:
			match_state.command(actor,{"kind":"dispatch","sources":sources,"target":goal})
