extends RefCounted

const Maps = preload("res://maps/catalog.gd")
const Session = preload("res://realtime/session.gd")
const PATH = "user://realtime_v1.save"

static func save(game: Session, id: String, path := PATH) -> bool:
	if game.result or game.actors.size() not in [2,3,4]:
		return false
	var f := FileAccess.open(path,FileAccess.WRITE)
	if not f:
		return false
	f.store_var([id,game.difficulty,game.elapsed,game.actors,game.sites,game.squads,4,game.match_id,game.modifiers,{"pace":game.pace,"unlock":game.unlock,"spells":game.spells,"legacy":game.legacy,"effects":game.effects}])
	f.flush()
	return f.get_error()==OK

static func restore(path := PATH) -> Dictionary:
	var f := FileAccess.open(path,FileAccess.READ)
	if not f:
		return {}
	var data = f.get_var(false)
	if not data is Array or data.size() not in [6,7,9,10] or not data[0] is String or not Maps.available().has(data[0]):
		return {}
	var state := Session.new()
	if not data[1] is int or data[1] not in range(5) or not data[2] is float or not data[3] is Array or data[3].size() not in [2,3,4] or not data[4] is Dictionary or not data[5] is Array:
		return {}
	if data.size()==6:
		data[1]=clampi(data[1]+1,1,3)
	elif (data.size()==7 and data[6]!=2) or (data.size()==9 and data[6]!=3):
		return {}
	var count: int = data[3].size()
	var old: bool = data.size()<10
	var options := {"legacy":true}
	if not old:
		if data[6]!=4 or not compatible({"pace":1.0,"unlock":1,"spells":true,"legacy":false,"effects":[]},data[9]):
			return {}
		options=data[9]
		if options.pace not in [0.5,1.0,1.5,2.0] or options.unlock<1:
			return {}
		for fx in options.effects:
			if not compatible({"key":"","pos":Vector2.ZERO,"age":0.0,"ticks":0,"actor":0},fx) or fx.actor not in range(count) or not state.rules.rituals.has(fx.key):
				return {}
			if not is_finite(fx.age) or fx.age<0 or fx.age>state.rules.rituals[fx.key].duration or fx.ticks not in range(6):
				return {}
	state.start(data[0],0,data[1],[1,2,0].slice(0,count-1),{},[0,1,4,2],options)
	state.effects=options.get("effects",[])
	var used := []
	for i in count:
		var actor = data[3][i]
		if not actor is Dictionary:
			return {}
		if old:
			actor.merge({"used":[],"spent":0,"killed":0,"lost":0,"improved":0,"place":0})
		actor.get_or_add("color",[0,1,4,2][i])
		if actor.color not in range(8) or actor.color in used:
			return {}
		used.append(actor.color)
		if not compatible(state.actors[i],data[3][i]) or data[3][i].type not in [0,1,2]:
			return {}
	if state.sites.size()!=data[4].size():
		return {}
	var bonuses := 0
	for id in state.sites:
		var b = data[4].get(id)
		if not b is Dictionary:
			return {}
		if old and b.get("owner")==3:
			b.owner=4
		b.merge({"bonus":0,"initial":state.sites[id].initial,"rank":0,"remaining":0.0,"reload":0.0})
		if not b.bonus is int or b.bonus<0 or b.initial!=state.sites[id].initial or not b.progress is float or not is_finite(b.progress):
			return {}
		if b.bonus>0:
			bonuses+=1
			if b.owner!=4 or bonuses>1 or b.bonus<state.rules.neutral.bonus_min or b.bonus>state.rules.neutral.bonus_max:
				return {}
		if b.rank not in range(4) or not b.remaining is float or not b.reload is float:
			return {}
		if not is_finite(b.remaining) or not is_finite(b.reload) or b.remaining<0 or b.reload<0 or (b.rank==3 and b.remaining>0):
			return {}
		if not compatible(state.sites[id],b) or (b.owner!=4 and b.owner not in range(count)) or b.power<0 or b.id!=id:
			return {}
		for key in ["bonus","power","owner","progress","rank","remaining","reload"]:
			state.sites[id][key]=b[key]
	for q in data[5]:
		if not compatible({"power":0,"pos":Vector2.ZERO,"owner":0,"target":""},q) or q.owner not in range(count) or not state.sites.has(q.target) or q.power<=0 or q.get("rank",0) not in range(4):
			return {}
		if not q.get("air",false) is bool or not q.get("origin",q.pos) is Vector2 or not q.get("shots",[]) is Array:
			return {}
		for shot in q.get("shots",[]):
			if not compatible({"source":"","actor":0,"damage":0,"left":0.0},shot) or not state.sites.has(shot.source):
				return {}
			if shot.actor not in [0,1,2,3,4] or shot.damage<=0 or not is_finite(shot.left) or shot.left<=0:
				return {}
			if old and shot.actor==3:
				shot.actor=4
	state.actors=data[3]
	if data.size()>=9:
		if not data[7] is String or not data[7].is_valid_identifier() or not data[8] is Dictionary:
			return {}
		for key in data[8]:
			if key not in ["attack","defense","speed","growth"] or not data[8][key] is float or not is_finite(data[8][key]) or data[8][key]<1.0:
				return {}
		state.match_id=data[7]
		state.set_modifiers(data[8])
	else:
		state.match_id="legacy_%d"%hash(data)
		state.set_modifiers({})
	state.elapsed=data[2]
	state.squads=data[5]
	return {"id":data[0],"session":state}

static func compatible(template: Dictionary, value) -> bool:
	if not value is Dictionary:
		return false
	for key in template:
		if typeof(template[key])!=typeof(value.get(key)):
			return false
	return true
