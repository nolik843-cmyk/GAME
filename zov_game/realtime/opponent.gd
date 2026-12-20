extends RefCounted

# Orders always use the same dispatch rules as human players.
static func send(s, actor: int, ids: Array, target: String) -> bool:
	return s.command(actor,{"kind":"dispatch","sources":ids,"target":target})

static func eta(s, q: Dictionary) -> float:
	return q.pos.distance_to(s.sites[q.target].pos)/s.speed(q)

# Closest approach on the two finite trajectories, before either reaches its site.
static func intercept(s, actor: int, source, enemy) -> bool:
	var speed: float = s.speed(source)
	var velocity: Vector2 = enemy.pos.direction_to(s.sites[enemy.target].pos)*s.speed(enemy)
	var gap: Vector2 = source.pos-enemy.pos
	for goal in s.sites.values():
		if s.allied(goal.owner,actor):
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
	if site.owner==s.NEUTRAL:
		return minf(site.initial,site.power+floorf(site.progress+seconds))
	var active := maxf(0,seconds-maxf(site.remaining,site.reload))
	var room := maxi(0,s.capacity(site)-site.power)
	return site.power+mini(room,floori(site.progress+s.rate(site)*active))

static func play(s,actor: int):
	var level: int = s.difficulty
	var free := []
	var incoming := []
	var targeted := {}
	var strength := {}
	for b in s.sites.values():
		strength[b.owner] = strength.get(b.owner,0)+b.power
	for q in s.squads:
		strength[q.owner] = strength.get(q.owner,0)+q.power
		if s.allied(q.owner,actor):
			targeted[q.target] = true
		elif s.sites[q.target].owner==actor:
			incoming.append(q)
	incoming.sort_custom(func(a,b): return eta(s,a)<eta(s,b))
	for b in s.sites.values():
		if b.owner==actor and b.power>=2 and not incoming.any(func(q):return q.target==b.id):
			free.append(b)

	if incoming or free:
		use_magic(s,actor,incoming,false)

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
		if danger >= defenders*s.strength(b,"defense") and defenders<s.capacity(b):
			free.sort_custom(func(a,c):return a.pos.distance_to(b.pos)<c.pos.distance_to(b.pos))
			var help := []
			for donor in free:
				if donor.pos.distance_to(b.pos)/s.speed(donor)>=time:
					continue
				help.append(donor.id)
				defenders+=s.available(donor)
				if defenders>=s.capacity(b) or defenders*s.strength(b,"defense")>danger or level<2:
					break
			if help and send(s,actor,help,b.id):
				return
		elif incoming.size()==1 and s.available(b)*s.strength(b,"attack")>danger+4-level:
			if intercept(s,actor,b,q):
				return
		if level>=3:
			for donor in free:
				if s.available(donor)*s.strength(donor,"attack")>danger and intercept(s,actor,donor,q):
					return

	if free.size()>1 and (int(s.elapsed/s.rules.bot_interval[level])%maxi(2,6-level)==0):
		var choice := {}
		var value := -INF
		for site in free:
			if site.remaining>0 or site.rank>=3 or site.power<s.price(site)+6:
				continue
			var score: float = (s.rate(site,1)-s.rate(site))/s.price(site)+float(site.power)/s.capacity(site)
			if score>value:
				choice=site
				value=score
		if choice and s.command(actor,{"kind":"upgrade","target":choice.id}):
			free.erase(choice)
	var best := INF
	var plan := []
	var goal := ""
	var limit: int = [1,2,3,5,20][level]
	var assault: bool = int(s.elapsed/s.rules.bot_interval[level]) % 4 == 3
	if assault:
		limit = maxi(2,limit) if s.elapsed<120 else 20
	for target in s.sites.values():
		if s.allied(target.owner,actor) or targeted.has(target.id):
			continue
		free.sort_custom(func(a,b):return a.pos.distance_to(target.pos)<b.pos.distance_to(target.pos))
		if assault:
			free.sort_custom(func(a,b):return a.power>b.power)
		var group := []
		var force := 0.0
		for source in free:
			var distance: float = source.pos.distance_to(target.pos)
			var travel: float = distance/s.speed(source)
			var defense: float = projected(s,target,maxf(0,travel-s.rules.neutral.approach/s.speed(source)))
			if target.owner!=s.NEUTRAL:
				defense = projected(s,target,travel)
			if level>=3:
				for moving in s.squads:
					if moving.target==target.id and eta(s,moving)<travel:
						defense+=moving.power if moving.owner==target.owner else 0
			defense*=s.strength(target,"defense")
			var power: float = maxf(0,s.available(source)-exposure(s,source,target))*s.strength(source,"attack")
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
		if level==4:
			use_magic(s,actor,incoming,true)
		send(s,actor,plan,goal)

static func exposure(s,source,target) -> int:
	var total := 0
	var a: Vector2 = source.pos*Vector2(1,2)
	var b: Vector2 = target.pos*Vector2(1,2)
	var length := a.distance_to(b)
	for tower in s.buildings:
		if s.allied(tower.owner,source.owner) or s.kind(tower) not in [3,4]:
			continue
		var c: Vector2 = tower.pos*Vector2(1,2)
		var d := a.direction_to(b).dot(c-a)
		var square: float = s.radius(tower)**2-(c-a).length_squared()+d*d
		if square<=0:
			continue
		var enter := maxf(0,d-sqrt(square))
		var leave := minf(length,d+sqrt(square))
		var t: float = source.pos.distance_to(target.pos)/s.speed(source)/length
		var window := leave*t-maxf(enter*t,tower.reload)
		if window>0:
			var weapon: Dictionary = s.weapon(tower)
			total+=ceili(window/weapon.period[tower.rank])*int(weapon.damage[tower.rank])
	return total

static func use_magic(s,actor: int,incoming: Array,attack: bool):
	if not s.spells or s.difficulty==0 or (s.difficulty==1 and s.ai_random.randi()%6!=0):
		return
	var candidate := {}
	var best := 0.0
	for key in s.rules.rituals:
		if not s.Magic.allowed(s,actor,key):
			continue
		var r: Dictionary = s.rules.rituals[key]
		var goals := []
		match key:
			"rage","bloodlust":
				if (key=="bloodlust" and (attack or s.squads.any(func(q):return q.owner==actor))) or (key=="rage" and not attack and s.buildings.any(func(b):return b.owner==actor and b.power<s.capacity(b))):
					goals.append({"pos":Vector2(640,350),"score":25 if attack else 10})
			"call":
				for q in incoming:
					var b=s.sites[q.target]
					if b.power<s.capacity(b):
						goals.append({"target":b.id,"pos":b.pos,"score":q.power+18})
			_:
				var points: Array = s.squads.filter(func(q):return not s.allied(q.owner,actor) and q.power>0)
				if key!="locusts":
					points+=s.buildings.filter(func(b):return not s.allied(b.owner,actor) and b.owner!=s.NEUTRAL)
				for point in points:
					var value := 0.0
					for foe in points:
						if foe.pos.distance_to(point.pos)<=r.radius:
							value+=foe.power*0.5 if foe.has("sprite") else minf(foe.power,40)
					if value>=5:
						goals.append({"pos":point.pos,"score":value})
		for g in goals:
			if g.score>best:
				candidate={"kind":"ability","id":key,"target":g.get("target",""),"pos":g.pos}
				best=g.score
			if s.difficulty<3:
				break
	if candidate:
		s.command(actor,candidate)

