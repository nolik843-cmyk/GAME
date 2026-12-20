extends RefCounted

const Orders = preload("res://troops/orders.gd")
const Maps = preload("res://maps/catalog.gd")
const AI = preload("res://realtime/opponent.gd")
const NEUTRAL = 4
const Magic = preload("res://realtime/rituals.gd")
const Formation = preload("res://maps/formation.gd")
var effects := []
var opened := []
var ai_random := RandomNumberGenerator.new()
var spells := true
var pace := 1.0
var unlock := 1
const Patterns = preload("res://maps/patterns.gd")
var pattern := -1
var legacy := false
var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://realtime/balance.json"))
var sites := {}
var buildings := []
var squads := []
var actors := []
var flashes := []
signal cue_requested(key: String)
var elapsed := 0.0
var result := ""
var difficulty := 2
var background: String
var team_mode := false
var cpu := []
var serial := 0
var winners := []
var custom := {}
var scenery := []
var bots := true

func allied(a:int,b:int) -> bool:
	return a==b or (team_mode and a<4 and b<4 and a/2==b/2)

func forfeit(i:int):
	squads=squads.filter(func(q):return q.owner!=i)
	effects=effects.filter(func(e):return e.actor!=i)
	for b in buildings:
		if b.owner==i:
			b.owner=NEUTRAL
			b.rank=0
			b.remaining=0.0
			b.progress=0.0
			b.initial=b.power
			b.base=false
			b.reload=0.0

var match_id := ""
var modifiers := {}
var player_stats := {}

func set_modifiers(values: Dictionary):
	modifiers = values.duplicate()
	player_stats = rules.factions[actors[0].type].duplicate()
	for key in ["attack","defense","speed","growth"]:
		player_stats[key]*=modifiers.get(key,1.0)


func start(id: String, faction: int, level: int, rivals := [], upgrades := {}, colors := [0,1,4,2], options := {}):
	match_id = "battle_%d_%d_%d"%[Time.get_ticks_usec(),randi(),randi()]
	if rivals.is_empty():
		rivals = [(faction+1)%3,(faction+2)%3]
	assert(rivals.size() in [1,2,3] and level in range(5))
	var city := Maps.read(id)
	team_mode=options.get("team",false)
	cpu=options.get("cpu",[])
	scenery=[]
	winners=[]
	serial=0
	legacy=options.get("legacy",false)
	pace=options.get("pace",1.0)
	unlock=options.get("unlock",1)
	opened=Magic.unlocked(rules.rituals,unlock,options.get("opened",[]))
	ai_random.randomize()
	spells=options.get("spells",true)
	effects.clear()
	background = city.background
	difficulty = level
	sites.clear()
	buildings.clear()
	squads.clear()
	actors.clear()
	flashes.clear()
	result = ""
	elapsed = 0
	for i in rivals.size()+1:
		actors.append({"color":colors[i], "type": faction if i==0 else rivals[i-1], "energy":rules.energy.initial,
			"next":rules.bot_interval[level]+i*0.35, "grown":0, "captures":0, "sent":0,"used":[],"spent":0,"killed":0,"lost":0,"improved":0,"place":0})
	set_modifiers(upgrades)
	pattern=-1 if legacy else options.get("pattern",-1)
	var builder := Formation.new()
	var layout: Array
	custom=options.get("custom",{})
	if custom:
		scenery=custom.props
		for row in custom.sites:
			builder.place(Vector2(row[0],row[1])-builder.CENTER,row[2],row[3])
			builder.items.back().power=row[4]
		layout=builder.items
	elif pattern>=0:
		if options.get("original",false): Patterns.original(builder,city,actors.size(),pattern)
		else: Patterns.fill(builder,city,actors.size(),pattern)
		layout=builder.items
	else:
		layout=city.buildings if legacy else builder.build(city,actors.size())
	for site in layout:
		if legacy:
			site.pos = (site.pos - Vector2(247,82))*Vector2(1280.0/1015,644.0/618)
			if site.owner==3:
				site.owner=NEUTRAL
		site.initial = site.power
		site.bonus = 0
		site.progress = 0.0
		if site.owner >= actors.size():
			site.owner = NEUTRAL
		site.base = site.id.begins_with("start_")
		site.rank = custom.sites[buildings.size()][5] if custom else 0
		site.remaining = 0.0
		site.reload = 0.0
		sites[site.id] = site
		buildings.append(site)
	# Пустой вариант оставляет карту без бонуса. Число фиксируется до сохранения.
	var eligible := buildings.filter(func(b): return b.owner==NEUTRAL)
	var pick := randi_range(0,eligible.size())
	if custom:
		for j in buildings.size():
			if custom.sites[j][6]: buildings[j].bonus=randi_range(10,30)
	elif pick<eligible.size():
		eligible[pick].bonus=randi_range(int(rules.neutral.bonus_min),int(rules.neutral.bonus_max))

func stats(actor: int) -> Dictionary:
	return player_stats if actor==0 else rules.factions[actors[actor].type]

func kind(site: Dictionary) -> int:
	return 6 if site.base else site.sprite

func capacity(site: Dictionary, offset := 0) -> int:
	var b: Dictionary = rules.buildings
	var percent: float = 100 if site.owner==NEUTRAL else b.capacity_percent[actors[site.owner].type]
	return roundi(b.capacity[site.rank+offset]*(2 if kind(site)==2 else 1)*percent/100.0)

func rate(site: Dictionary, offset := 0) -> float:
	if site.owner==NEUTRAL:
		return 0
	return rules.buildings.rate[kind(site)][site.rank+offset]*stats(site.owner).growth*Magic.multiplier(self,site.owner,"rage")

func price(site: Dictionary) -> int:
	return int(rules.buildings.cost[kind(site)][site.rank])

func weapon(site: Dictionary) -> Dictionary:
	return rules.buildings.stone if kind(site)==4 else rules.buildings.electric

func radius(site: Dictionary) -> float:
	var e := weapon(site)
	return lerpf(e.min_radius,e.max_radius,minf(1,site.power/e.max_power))

func defend(site: Dictionary, dt: float):
	site.reload=maxf(0,site.reload-dt)
	if site.reload>0.000001:
		return
	site.reload=0.0
	var nearest := {}
	if squads.is_empty():
		return
	var best := radius(site)**2
	for q in squads:
		if allied(q.owner,site.owner) or q.power<=0:
			continue
		var distance: float = ((q.pos-site.pos)*Vector2(1,2)).length_squared()
		if distance<=best:
			best=distance
			nearest=q
	if nearest:
		var e := weapon(site)
		site.reload=e.period[site.rank]
		var damage := int(e.damage[site.rank])
		if kind(site)==4:
			# Снаряд привязан к конкретному отряду, не переносится на его соседей.
			var shots: Array = nearest.get_or_add("shots",[])
			shots.append({"source":site.id,"actor":site.owner,"left":e.flight,"damage":damage})
			flashes.append({"kind":"throw","age":0.0})
		else:
			damage=mini(nearest.power,damage)
			casualties(site.owner,nearest.owner,damage)
			nearest.power-=damage
			flashes.append({"kind":"zap","actor":site.owner,"source":site.id,"pos":nearest.pos,"age":0.0,"damage":damage,
				"air":flying(nearest),"fallen":fallen(nearest)})

func fallen(q: Dictionary) -> Dictionary:
	if q.power>0:
		return {}
	return {"owner":q.owner,"form":form(q),"left":sites[q.target].pos.x<q.pos.x}

func resolve_stones(dt: float):
	for q in squads:
		if not q.has("shots"):
			continue
		for i in range(q.shots.size()-1,-1,-1):
			var shot: Dictionary = q.shots[i]
			shot.left-=dt
			if shot.left>0.000001:
				continue
			q.shots.remove_at(i)
			if q.power<=0:
				break
			var damage := mini(shot.damage,q.power)
			casualties(shot.actor,q.owner,damage)
			q.power-=damage
			flashes.append({"kind":"stone","actor":shot.actor,"pos":q.pos,"age":0.0,"damage":damage,"air":flying(q),"fallen":fallen(q)})

func recover(site: Dictionary, dt: float):
	if site.power>=site.initial:
		site.progress=0.0
		return
	var proximity := float(rules.neutral.approach) ** 2
	for q in squads:
		if q.power>0 and q.target==site.id and q.pos.distance_squared_to(site.pos)<=proximity:
			return
	site.progress+=dt
	var count := floori(site.progress+0.000001)
	site.power=mini(site.initial,site.power+count)
	site.progress=0.0 if site.power==site.initial else maxf(0,site.progress-count)

func available(site: Dictionary) -> int:
	if kind(site) in [3,4]:
		return floori(site.power*0.75)
	return ceili(site.power*rules.dispatch_fraction)

func flying(group: Dictionary) -> bool:
	return kind(group)==5 if group.has("sprite") else group.get("air",false)

func speed(group: Dictionary) -> float:
	return stats(group.owner).speed*Magic.multiplier(self,group.owner,"locusts",group.pos)*(rules.flight.speed if flying(group) else 1.0)

func advance(site: Dictionary, dt: float):
	var blocked: float = maxf(site.remaining,site.reload)
	if kind(site) in [3,4]:
		defend(site,dt)
	if site.owner==NEUTRAL:
		if site.reload==0 and blocked<dt:
			recover(site,dt-blocked)
		return
	if site.remaining>0:
		site.remaining=maxf(0,site.remaining-dt)
		if site.remaining<0.000001:
			site.remaining=0.0
			site.rank+=1
			actors[site.owner].improved+=1
			flashes.append({"kind":"upgrade","age":0.0,"pos":site.pos,"actor":site.owner})
	var space: int = capacity(site)-site.power
	if space<=0 or site.reload>0 or blocked>=dt:
		return
	site.progress+=rate(site)*(dt-blocked)
	var growth:=mini(space,floori(site.progress+0.000001))
	site.power+=growth
	site.progress=0.0 if growth==space else maxf(0,site.progress-growth)
	actors[site.owner].grown+=growth

func command(actor: int, data: Dictionary) -> bool:
	if actor<0 or actor>=actors.size() or result:
		return false
	if data.get("kind")=="ability":
		if not data.get("id") is String or not data.get("pos") is Vector2 or not data.get("target","") is String:
			return false
		return Magic.cast(self,actor,data.id,data.pos,data.get("target",""))
	if data.get("kind")=="upgrade":
		var site: Dictionary = sites.get(data.get("target"),{})
		if not site or site.owner!=actor or site.remaining>0 or site.rank>=3 or site.power<price(site):
			return false
		site.power-=price(site)
		site.remaining=rules.buildings.seconds[site.rank]
		cue_requested.emit("build")
		return true
	if data.get("kind") != "dispatch" or not data.get("sources") is Array or not data.get("target") is String:
		return false
	var order := Orders.prepare(actor,data.sources,data.target,sites)
	if order.is_empty() or order.target in order.sources:
		return false
	var sent := false
	for id in order.sources:
		var s: Dictionary = sites[id]
		var count := available(s)
		if count<=0:
			continue
		sent=true
		s.power -= count
		actors[actor].sent += count
		serial+=1
		squads.append({"uid":serial,"owner":actor,"air":flying(s),"origin":s.pos,"rank":s.rank,"power":count,"pos":s.pos,"target":order.target})
	return sent

func gain(actor: int, amount: float):
	if spells and actor!=NEUTRAL:
		actors[actor].energy=minf(rules.energy.limit,actors[actor].energy+amount)

func casualties(attacker: int, defender: int, count: int):
	if defender==NEUTRAL or count<=0:
		return
	actors[defender].lost+=count
	if attacker!=NEUTRAL and attacker!=defender:
		actors[attacker].killed+=count
		gain(attacker,count*rules.energy.kill)

func strength(group: Dictionary, field: String) -> float:
	var factor := 1.0
	if field=="defense" and kind(group) in [3,4]:
		# При равенстве побеждает гарнизон. 25 × 1,38 = 34,5 единицы защиты.
		factor=rules.buildings.town_hall_defense
	if group.owner==NEUTRAL:
		return factor
	factor*=stats(group.owner)[field]*rules.buildings[field][group.get("rank",0)]
	if field=="attack":
		factor*=Magic.multiplier(self,group.owner,"bloodlust")
	return factor*rules.flight.attack if field=="attack" and flying(group) else factor

func duel(a: Dictionary, b: Dictionary, field: String):
	var x := strength(a,"attack")
	var y := strength(b,field)
	var before_a: int = a.power
	var before_b: int = b.power
	var difference: float = a.power*x - b.power*y
	a.power = maxi(0,ceili(difference/x - 0.000001))
	b.power = maxi(0,ceili(-difference/y - 0.000001))
	casualties(a.owner,b.owner,before_b-b.power)
	casualties(b.owner,a.owner,before_a-a.power)

func arrive(group: Dictionary):
	var site: Dictionary = sites[group.target]
	if not allied(site.owner,group.owner):
		var previous: int = site.owner
		duel(group,site,"defense")
		if site.owner==NEUTRAL:
			site.progress=0.0
		flashes.append({"pos":site.pos,"age":0.0,"art":"fire","previous":previous,"team":group.owner,"form":form(group),"unit":actors[group.owner].type,
			"kind":"capture" if group.power>0 else "impact","target":site.id})
		if group.power > 0:
			site.owner = group.owner
			site.progress = 0.0
			site.rank=0
			site.remaining=0.0
			site.reload=0.0
			if site.bonus>0:
				var extra := mini(site.bonus,maxi(0,capacity(site)-group.power))
				group.power+=extra
				site.bonus=0
				if extra>0:
					flashes.append({"kind":"bonus","pos":site.pos,"age":0.0,"actor":site.owner,"extra":extra})
			group.power=mini(group.power,capacity(site))
			actors[group.owner].captures += 1
			gain(group.owner,rules.energy.capture)
	elif site.power>=capacity(site):
		if group.owner==0:
			flashes.append({"kind":"overflow","age":0.0,"pos":site.pos,"lost":group.power})
		group.power=0
		return
	site.power += group.power
	group.power = 0

func form(q: Dictionary) -> Vector2i:
	return Vector2i(int(flying(q)),q.get("rank",0))

# В больших боях индексируем соседние полосы в порядке отправки.
# Порядок пар важен при одновременном столкновении трёх армий.
func contacts():
	var width := float(rules.contact_distance)
	var limit := width * width
	var bands := {}
	if squads.size() >= 32:
		for j in squads.size():
			var column := floori(squads[j].pos.x / width)
			for k in range(column-1,column+2):
				bands.get_or_add(k,[]).append(j)
	for i in squads.size():
		var a: Dictionary = squads[i]
		if a.power <= 0:
			continue
		var candidates: Array = range(i+1,squads.size()) if bands.is_empty() else bands[floori(a.pos.x / width)]
		for j in candidates:
			if a.power <= 0:
				break
			if j <= i:
				continue
			var b: Dictionary = squads[j]
			if b.power and not allied(a.owner,b.owner) and a.pos.distance_squared_to(b.pos) <= limit:
				duel(a,b,"attack")
				flashes.append({"pos":a.pos.lerp(b.pos,0.5),"age":0.0,"art":"fire","kind":"impact",
					"form":form(a),"other":form(b),"team":a.owner,"enemy":b.owner,"unit":actors[a.owner].type,"foe":actors[b.owner].type})

func tick(dt: float):
	if result:
		return
	dt*=pace
	elapsed += dt
	for i in range(flashes.size()-1,-1,-1):
		flashes[i].age += dt
		if flashes[i].age>=0.8:
			flashes.remove_at(i)
	resolve_stones(dt)
	var alive := 0
	for s in buildings:
		advance(s,dt)
		if s.owner!=NEUTRAL:
			alive |= 1 << s.owner
	for i in range(squads.size()-1,-1,-1):
		if squads[i].power<=0:
			squads.remove_at(i)
	for i in actors.size():
		var a: Dictionary = actors[i]
		if a.place:
			continue
		gain(i,rules.energy.per_second*dt)
		if ((bots and i > 0) or i in cpu) and elapsed >= a.next:
			AI.play(self,i)
			a.next = elapsed + rules.bot_interval[difficulty]
	Magic.advance(self,dt)
	if squads.is_empty():
		check_result(alive)
		return
	for q in squads:
		q.pos = q.pos.move_toward(sites[q.target].pos,dt*speed(q))
	contacts()
	for q in squads:
		if q.power and q.pos == sites[q.target].pos:
			arrive(q)
	alive=0
	for site in buildings:
		if site.owner!=NEUTRAL:
			alive |= 1 << site.owner
	for i in range(squads.size()-1,-1,-1):
		if squads[i].power<=0:
			squads.remove_at(i)
		else:
			alive |= 1 << squads[i].owner
	check_result(alive)

func check_result(alive: int):
	var remaining := actors.size()
	for a in actors:
		if a.place:
			remaining-=1
	for i in actors.size():
		if not actors[i].place and not (alive & (1<<i)):
			actors[i].place=remaining
			remaining-=1
	if team_mode:
		if (alive&3) and (alive&12):
			return
		for i in 4:
			if alive & (3 if i<2 else 12):
				winners.append(i)
			actors[i].place=1 if i in winners else 2
		result="Победа" if 0 in winners else "Поражение"
	elif remaining<=1:
		for i in actors.size():
			if alive & (1<<i):
				winners.append(i)
		for a in actors:
			if not a.place:
				a.place=1
		result="Победа" if alive==1 else "Поражение"

