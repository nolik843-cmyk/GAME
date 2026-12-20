extends RefCounted
# Structural changes and periodic checkpoints use the reliable channel.
# Positions have their own sequence and never block orders.
var previous := {}
var checkpoint := -10.0
var motion := {}
var latest := -1.0

func encode(ui,full:bool):
	var s=ui.game
	var state={}
	for i in s.actors.size():
		state[i]=s.actors[i]
	for i in s.buildings.size():
		var b=s.buildings[i]
		state[10+i]=[b.owner,b.power,b.rank,b.remaining,b.bonus,b.reload,b.progress,b.initial,b.base]
	var ids=[]
	var positions:=PackedFloat32Array()
	for q in s.squads:
		var id:int=q.uid
		ids.append(id)
		state[100+id]=[q.owner,q.air,q.origin,q.rank,q.power,q.target,q.get("shots",[])]
		positions.append_array(PackedFloat32Array([id,q.pos.x,q.pos.y]))
	var changes={}
	for key in state:
		if full or previous.get(key)!=state[key]:
			changes[key]=state[key]
	for key in previous:
		if not state.has(key): changes[key]=null
	previous=state.duplicate(true)
	var update=[ui.countdown,s.elapsed,changes,s.effects,s.flashes,s.result,s.winners,s.serial,positions if full else null,full]
	return [update,[s.elapsed,positions]]

func apply(ui,data):
	var s=ui.game
	var before=s.elapsed
	if ceili(ui.countdown)!=ceili(data[0]) and data[0]>0: ui.sound.cue("count")
	ui.countdown=data[0]
	s.elapsed=data[1]
	var units={}
	if not data[9]:
		for q in s.squads: units[q.uid]=q
	else:
		motion.clear()
		latest=-1
	for key in data[2]:
		var a=data[2][key]
		if key<10:
			s.actors[key]=a
		elif key<100:
			var b=s.buildings[key-10]
			b.owner=a[0]; b.power=a[1]; b.rank=a[2]; b.remaining=a[3]; b.bonus=a[4]
			b.reload=a[5]; b.progress=a[6]; b.initial=a[7]; b.base=a[8]
		elif a==null:
			units.erase(key-100)
			motion.erase(key-100)
		else:
			var id=key-100
			units[id]={"uid":id,"owner":a[0],"air":a[1],"origin":a[2],"rank":a[3],"power":a[4],"target":a[5],"shots":a[6],"pos":units.get(id,{}).get("pos",a[2])}
	s.squads=units.values()
	s.effects=data[3]; s.flashes=data[4]; s.winners=data[6]; s.serial=data[7]
	if data[8]!=null:
		move([s.elapsed,data[8]])
		smooth(ui,1.0)
	for f in s.flashes:
		if f.age<s.elapsed-before+0.00001: ui.sound.cue(f.get("ritual",f.get("kind","")))
	ui.selected=ui.selected.filter(func(id):return s.sites[id].owner==ui.me)
	if data[5]:
		s.result="Победа" if ui.me in s.winners else "Поражение"
		ui.screen="result"
		ui.sound.cue("victory" if ui.me in s.winners else "defeat")
	elif ui.countdown<=0:
		ui.screen="battle"

func move(packet):
	if packet[0]<latest: return
	latest=packet[0]
	motion.clear()
	var p=packet[1]
	for i in range(0,p.size(),3):
		motion[int(p[i])]=Vector2(p[i+1],p[i+2])

func smooth(ui,dt):
	for q in ui.game.squads:
		if motion.has(q.uid):
			q.pos=q.pos.lerp(motion[q.uid],minf(1,dt*22))
