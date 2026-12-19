extends RefCounted

const Orders = preload("res://troops/orders.gd")
const Maps = preload("res://maps/catalog.gd")
const AI = preload("res://realtime/opponent.gd")
const NEUTRAL = 3
var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://realtime/balance.json"))
var sites := {}
var buildings := []
var squads := []
var actors := []
var flashes := []
var elapsed := 0.0
var result := ""
var difficulty := 2
var background: String
var bots := true
var match_id := ""
var modifiers := {}
var player_stats := {}

func set_modifiers(values: Dictionary):
	modifiers = values.duplicate()
	player_stats = rules.factions[actors[0].type].duplicate()
	for key in ["attack","defense","speed","growth"]:
		player_stats[key]*=modifiers.get(key,1.0)


func start(id: String, faction: int, level: int, rivals := [], upgrades := {}):
	match_id = "battle_%d_%d_%d"%[Time.get_ticks_usec(),randi(),randi()]
	if rivals.is_empty():
		rivals = [(faction+1)%3,(faction+2)%3]
	assert(rivals.size() in [1,2] and level in range(5))
	var city := Maps.read(id)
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
		actors.append({"type": faction if i==0 else rivals[i-1], "energy":rules.energy.initial,
			"next":rules.bot_interval[level]+i*0.35, "grown":0, "captures":0, "sent":0})
	set_modifiers(upgrades)
	for site in city.buildings:
		site.pos = (site.pos - Vector2(247,82))*Vector2(1280.0/1015,644.0/618)
		site.progress = 0.0
		if site.owner >= actors.size():
			site.owner = NEUTRAL
		site.base = site.owner != NEUTRAL
		sites[site.id] = site
		buildings.append(site)

func stats(actor: int) -> Dictionary:
	return player_stats if actor==0 else rules.factions[actors[actor].type]

func command(actor: int, data: Dictionary) -> bool:
	if actor<0 or actor>=actors.size() or result or data.get("kind") != "dispatch" or not data.get("sources") is Array or not data.get("target") is String:
		return false
	var order := Orders.prepare(actor,data.sources,data.target,sites)
	if order.is_empty() or order.target in order.sources:
		return false
	for id in order.sources:
		if sites[id].power <= 0:
			return false
	for id in order.sources:
		var s: Dictionary = sites[id]
		var count := clampi(ceili(s.power*rules.dispatch_fraction),1,s.power)
		s.power -= count
		actors[actor].sent += count
		squads.append({"owner":actor,"power":count,"pos":s.pos,"target":order.target})
	return true

func preview(actor: int, key: String, pos: Vector2) -> bool:
	if result or actor not in range(actors.size()) or not rules.rituals.has(key):
		return false
	flashes.append({"pos":pos,"age":0.0,"art":rules.rituals[key].art,"actor":actor,"ritual":key})
	return true

func strength(group: Dictionary, field: String) -> float:
	return 1.0 if group.owner == NEUTRAL else stats(group.owner)[field]

func duel(a: Dictionary, b: Dictionary, field: String):
	var x := strength(a,"attack")
	var y := strength(b,field)
	var difference: float = a.power*x - b.power*y
	a.power = maxi(0,ceili(difference/x - 0.000001))
	b.power = maxi(0,ceili(-difference/y - 0.000001))

func arrive(group: Dictionary):
	var site: Dictionary = sites[group.target]
	if site.owner != group.owner:
		duel(group,site,"defense")
		flashes.append({"pos":site.pos,"age":0.0,"art":"fire","unit":actors[group.owner].type,
			"kind":"capture" if group.power>0 else "impact","target":site.id})
		if group.power > 0:
			site.owner = group.owner
			site.progress = 0.0
			actors[group.owner].captures += 1
	site.power += group.power
	group.power = 0

func tick(dt: float):
	if result:
		return
	elapsed += dt
	for i in range(flashes.size()-1,-1,-1):
		flashes[i].age += dt
		if flashes[i].age>=0.8:
			flashes.remove_at(i)
	var alive := 0
	for s in buildings:
		if s.owner == NEUTRAL:
			continue
		alive |= 1 << s.owner
		s.progress += stats(s.owner).growth*dt
		var growth := floori(s.progress)
		s.power += growth
		s.progress -= growth
		actors[s.owner].grown += growth
	for i in actors.size():
		var a: Dictionary = actors[i]
		a.energy = minf(rules.energy.limit,a.energy+rules.energy.per_second*dt)
		if bots and i > 0 and elapsed >= a.next:
			AI.play(self,i)
			a.next = elapsed + rules.bot_interval[difficulty]
	if squads.is_empty():
		check_result(alive)
		return
	for q in squads:
		q.pos = q.pos.move_toward(sites[q.target].pos,dt*stats(q.owner).speed)
	for i in squads.size():
		var a: Dictionary = squads[i]
		for j in range(i+1,squads.size()):
			var b: Dictionary = squads[j]
			if a.power and b.power and a.owner != b.owner and a.pos.distance_squared_to(b.pos) <= rules.contact_distance*rules.contact_distance:
				duel(a,b,"attack")
				flashes.append({"pos":a.pos.lerp(b.pos,0.5),"age":0.0,"art":"fire","kind":"impact",
					"unit":actors[a.owner].type,"foe":actors[b.owner].type})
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
	if (alive & 1)==0:
		result="Поражение"
	elif alive==1:
		result="Победа"
