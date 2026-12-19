extends RefCounted

const Maps = preload("res://maps/catalog.gd")
const Session = preload("res://realtime/session.gd")
const PATH = "user://realtime_v1.save"

static func save(game: Session, id: String, path := PATH) -> bool:
	if game.result or game.actors.size() not in [2,3]:
		return false
	var f := FileAccess.open(path,FileAccess.WRITE)
	if not f:
		return false
	f.store_var([id,game.difficulty,game.elapsed,game.actors,game.sites,game.squads,2])
	f.flush()
	return f.get_error()==OK

static func restore(path := PATH) -> Dictionary:
	var f := FileAccess.open(path,FileAccess.READ)
	if not f:
		return {}
	var data = f.get_var(false)
	if not data is Array or data.size() not in [6,7] or not data[0] is String or not Maps.available().has(data[0]):
		return {}
	var state := Session.new()
	if not data[1] is int or data[1] not in range(5) or not data[2] is float or not data[3] is Array or data[3].size() not in [2,3] or not data[4] is Dictionary or not data[5] is Array:
		return {}
	if data.size()==6:
		data[1]=clampi(data[1]+1,1,3)
	elif data[6]!=2:
		return {}
	var count: int = data[3].size()
	state.start(data[0],0,data[1],[1] if count==2 else [1,2])
	for i in count:
		if not compatible(state.actors[i],data[3][i]) or data[3][i].type not in [0,1,2]:
			return {}
	if state.sites.size()!=data[4].size():
		return {}
	for id in state.sites:
		var b = data[4].get(id)
		if not compatible(state.sites[id],b) or (b.owner!=3 and b.owner not in range(count)) or b.power<0 or b.id!=id:
			return {}
		for key in ["power","owner","progress"]:
			state.sites[id][key]=b[key]
	for q in data[5]:
		if not compatible({"power":0,"pos":Vector2.ZERO,"owner":0,"target":""},q) or q.owner not in range(count) or not state.sites.has(q.target) or q.power<=0:
			return {}
	state.actors=data[3]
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
