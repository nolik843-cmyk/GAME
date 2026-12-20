extends RefCounted

static func unlocked(rules: Dictionary, level: int, previous := []) -> Array:
	var keys := []
	for key in rules:
		if level>=rules[key].level or key in previous:
			keys.append(key)
	return keys

static func allowed(s, actor: int, key: String) -> bool:
	if not s.spells or s.result or actor not in range(s.actors.size()) or not s.rules.rituals.has(key):
		return false
	var a: Dictionary = s.actors[actor]
	var r: Dictionary = s.rules.rituals[key]
	return not a.place and key not in a.used and int(r.race) in [-1,a.type] and key in s.opened and a.energy+0.000001>=r.cost

static func damage(s, actor: int, p: Vector2, r: Dictionary):
	for q in s.squads:
		if not s.allied(q.owner,actor) and q.power>0 and q.pos.distance_to(p)<=r.radius:
			var loss := mini(q.power,int(r.damage))
			s.casualties(actor,q.owner,loss)
			q.power-=loss
			if q.power==0:
				s.flashes.append({"kind":"vanish","age":0.0,"fallen":s.fallen(q),"pos":q.pos,"air":s.flying(q)})
	for i in range(s.squads.size()-1,-1,-1):
		if s.squads[i].power<=0:
			s.squads.remove_at(i)

static func cast(s, actor: int, key: String, p: Vector2, target: String) -> bool:
	if not allowed(s,actor,key) or not p.is_finite() or not Rect2(0,0,1280,720).has_point(p):
		return false
	var a: Dictionary = s.actors[actor]
	var r: Dictionary = s.rules.rituals[key]
	if key=="call":
		var b: Dictionary = s.sites.get(target,{})
		if not b or b.owner!=actor or b.power>=s.capacity(b):
			return false
		p=b.pos
		b.power+=int(r.amount)
	a.energy=maxf(0,a.energy-r.cost)
	a.spent+=int(r.cost)
	a.used.append(key)
	if key in ["acid_rain","vesuvius"]:
		for b in s.buildings:
			if not s.allied(b.owner,actor) and b.pos.distance_to(p)<=r.radius:
				var lost := floori(b.power*0.5)
				s.casualties(actor,b.owner,lost)
				b.power-=lost
		if key=="vesuvius":
			damage(s,actor,p,r)
	if r.duration>0:
		s.effects.append({"key":key,"actor":actor,"pos":p,"age":0.0,"ticks":0})
	s.cue_requested.emit(key)
	s.flashes.append({"pos":p,"age":0.0,"art":r.art,"actor":actor,"ritual":key})
	return true

static func advance(s,dt: float):
	for i in range(s.effects.size()-1,-1,-1):
		var effect: Dictionary = s.effects[i]
		var r: Dictionary = s.rules.rituals[effect.key]
		effect.age+=dt
		if effect.key=="acid_rain":
			while effect.ticks<r.duration and effect.age+0.000001>=effect.ticks+1:
				effect.ticks+=1
				damage(s,effect.actor,effect.pos,r)
		if effect.age+0.000001>=r.duration:
			s.effects.remove_at(i)

static func multiplier(s,actor: int,key: String,pos:=Vector2.ZERO) -> float:
	for fx in s.effects:
		if fx.key!=key:
			continue
		var r: Dictionary = s.rules.rituals[key]
		if key=="locusts":
			if not s.allied(fx.actor,actor) and pos.distance_to(fx.pos)<=r.radius:
				return r.factor
		elif fx.actor==actor:
			return r.factor
	return 1.0

