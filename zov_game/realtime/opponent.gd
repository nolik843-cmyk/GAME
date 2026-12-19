extends RefCounted

# Orders always use the same dispatch rules as human players.
static func send(s, actor: int, ids: Array, target: String) -> bool:
	return s.command(actor,{"kind":"dispatch","sources":ids,"target":target})

static func eta(s, q: Dictionary) -> float:
	return q.pos.distance_to(s.sites[q.target].pos)/s.stats(q.owner).speed

# Closest approach on the two finite trajectories, before either reaches its site.
static func intercept(s, actor: int, source, enemy) -> bool:
	var speed: float = s.stats(actor).speed
	var velocity: Vector2 = enemy.pos.direction_to(s.sites[enemy.target].pos)*s.stats(enemy.owner).speed
	var gap: Vector2 = source.pos-enemy.pos
	for goal in s.sites.values():
		if goal.owner==actor:
			continue
		var relative: Vector2 = source.pos.direction_to(goal.pos)*speed-velocity
		if relative.length_squared()<0.001:
			continue
		var t := -gap.dot(relative)/relative.length_squared()
		if t<=0 or t>=minf(eta(s,enemy),source.pos.distance_to(goal.pos)/speed):
			continue
		if (gap+relative*t).length() < s.rules.contact_distance-3:
			return send(s,actor,[source.id],goal.id)
	return false

static func projected(s, site: Dictionary, seconds: float) -> float:
	var active := maxf(0,seconds-maxf(site.remaining,site.reload))
	var room := maxi(0,s.capacity(site)-site.power)
	return site.power+mini(room,floori(site.progress+s.rate(site)*active))

static func play(s,actor: int):
	var level: int = s.difficulty
	var stats: Dictionary = s.stats(actor)
	var free := []
	var incoming := []
	var targeted := {}
	var strength := {}
	for b in s.sites.values():
		strength[b.owner] = strength.get(b.owner,0)+b.power
	for q in s.squads:
		strength[q.owner] = strength.get(q.owner,0)+q.power
		if q.owner==actor:
			targeted[q.target] = true
		elif s.sites[q.target].owner==actor:
			incoming.append(q)
	incoming.sort_custom(func(a,b): return eta(s,a)<eta(s,b))
	for b in s.sites.values():
		if b.owner==actor and b.power>=2 and not incoming.any(func(q):return q.target==b.id):
			free.append(b)

	# Preview only. Trigger at most once per 20-second visual window.
	var a: Dictionary = s.actors[actor]
	if s.elapsed>=a.get("next_preview",20.0) and (incoming or free):
		if preview_ritual(s,actor,incoming):
			a.next_preview=s.elapsed+20.0

	# Never empty a threatened garrison just to race for another site.
	for q in incoming:
		var b = s.sites[q.target]
		var time := eta(s,q)
		var danger := 0.0
		var defenders: float = projected(s,b,time)
		for other in s.squads:
			if other.target!=b.id or eta(s,other)>time+0.01:
				continue
			if other.owner==actor:
				defenders+=other.power
			else:
				danger+=other.power*s.strength(other,"attack")
		if danger >= defenders*s.strength(b,"defense"):
			free.sort_custom(func(a,c):return a.pos.distance_to(b.pos)<c.pos.distance_to(b.pos))
			var help := []
			for donor in free:
				if donor.pos.distance_to(b.pos)/stats.speed>=time:
					break
				help.append(donor.id)
				defenders+=donor.power
				if defenders*s.strength(b,"defense")>danger or level<2:
					break
			if help and send(s,actor,help,b.id):
				return
		elif incoming.size()==1 and b.power*s.strength(b,"attack")>danger+4-level:
			if intercept(s,actor,b,q):
				return
		if level>=3:
			for donor in free:
				if donor.power*s.strength(donor,"attack")>danger and intercept(s,actor,donor,q):
					return

	var best := INF
	var plan := []
	var goal := ""
	var limit: int = [1,2,3,5,20][level]
	var assault: bool = int(s.elapsed/s.rules.bot_interval[level]) % 4 == 3
	if assault:
		limit = maxi(2,limit)
	for target in s.sites.values():
		if target.owner==actor or targeted.has(target.id):
			continue
		free.sort_custom(func(a,b):return a.pos.distance_to(target.pos)<b.pos.distance_to(target.pos))
		if assault:
			free.sort_custom(func(a,b):return a.power>b.power)
		var group := []
		var force := 0.0
		for source in free:
			var distance: float = source.pos.distance_to(target.pos)
			var travel: float = distance/stats.speed
			var defense: float = target.power
			if target.owner!=s.NEUTRAL:
				defense = projected(s,target,travel)*s.strength(target,"defense")
			if level>=3:
				for moving in s.squads:
					if moving.target==target.id and eta(s,moving)<travel:
						defense+=moving.power if moving.owner==target.owner else 0
			var power: float = source.power*s.strength(source,"attack")
			if power>defense and force<=defense:
				group.clear()
				force=0
			if group.size()>=limit:
				continue
			group.append(source.id)
			force+=power
			if force<=defense:
				continue
			var score: float = distance+defense*(8+level*2)+group.size()*45
			if target.owner!=s.NEUTRAL:
				score+= [240,150,30,-65,-100][level]
				if level==4:
					score-=minf(100,strength.get(target.owner,0)*0.7)
			if assault:
				score = -defense+distance*0.02
			if score<best:
				best=score
				plan=group.duplicate()
				goal=target.id
			break
	if plan:
		send(s,actor,plan,goal)

static func preview_ritual(s, actor: int, incoming: Array) -> bool:
	if incoming:
		var threat = incoming[0]
		var home = s.sites[threat.target]
		if home.power<threat.power:
			return s.preview(actor,"call",home.pos)
		return s.preview(actor,"locusts",threat.pos)
	var own := []
	var enemy := []
	for q in s.squads:
		if q.owner==actor:
			own.append(q)
		else:
			enemy.append(q)
	if enemy:
		enemy.sort_custom(func(a,b):return a.power>b.power)
		for q in enemy:
			for other in enemy:
				if q!=other and q.pos.distance_to(other.pos)<85:
					return s.preview(actor,"acid_rain",q.pos.lerp(other.pos,0.5))
		return s.preview(actor,"vesuvius",enemy[0].pos)
	if own:
		return s.preview(actor,"bloodlust",own[0].pos)
	return false
