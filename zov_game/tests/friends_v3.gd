extends SceneTree
var players=[]
var frames=0
var step=0
var started=0
var h
var g
var mode=0
func _initialize():
	call_deferred("run")
func run():
	mode=int(OS.get_environment("MODE"))
	for i in (4 if mode==1 else 2):
		var u=load("res://realtime/Main.tscn").instantiate()
		root.add_child(u)
		u.recording=true
		u.profile=load("res://realtime/profile.gd").new("user://qa_guest%d.cfg"%i)
		u.room.open()
		u.render()
		u.room.start("127.0.0.1",i==0)
		players.append(u)
	h=players[0]
	g=players[1]
	var a={"name":"Проба","map":"winter_square","props":[[950,360,0]],"sites":[[122,200,0,0,10,0,0],[411,200,0,1,10,0,0],[122,500,0,2,10,0,0],[411,500,0,3,10,0,0],[622,300,4,4,20,0,1]]}
	assert(h.work.valid(a,4))
	var db=h.work.DB
	assert(db.write([a,a,a],"user://qa_check.sqlite"))
	assert(db.read("user://qa_check.sqlite").size()==3)
	if mode==1:
		h.work.saved=[a]
		h.room.action("lan_custom")
	h.room.options.mode=mode
	print("START ",mode)
func _process(_dt):
	if not h:return false
	frames+=1
	if frames%150==0:print(step," ",players.map(func(u):return [u.room.phase,u.room.status,u.room.wait_left,u.me,u.room.host]))
	if frames>2100:
		quit(2)
		return false
	match step:
		0:
			if players.all(func(u):return u.room.phase=="lobby" and u.room.members.size()==players.size()):
				for u in players:
					u.render()
					if u!=h:u.room.action("lan_ready")
				step=1
		1:
			if h.room.can_start():
				h.room.launch()
				h.countdown=0.1
				step=2
		2:
			if players.all(func(u):return u.screen=="battle"):
				for u in players:u.render()
				var t=g.game.buildings.filter(func(b):return b.owner==4)[0]
				g.endpoint.send({"kind":"dispatch","sources":["start_%d"%g.me],"target":t.id})
				step=3
		3:
			if h.game.squads and g.game.squads:
				print("ORDER OK ",g.game.squads[0].pos)
				if mode==1:
					var lost=h
					players.erase(h)
					h=players.filter(func(u):return u.me==1)[0]
					g=players.filter(func(u):return u.me==2)[0]
					lost.room.stop()
				elif mode==0:g.room.peer.close()
				step=4
				started=frames
		4:
			if h.room.host and not h.room.missing and frames-started>75 and not g.room.reconnecting:
				print("LINK OK ",h.me)
				for b in h.game.buildings:b.owner=h.me
				h.game.squads.clear()
				step=5
		5:
			if players.all(func(u):return u.screen=="result"):
				for u in players:
					u.render()
					u.room.action("lan_again")
				step=6
		6:
			if players.all(func(u):return u.screen=="count" or u.screen=="friends"):
				print("FINISH ",players.map(func(u):return [u.screen,u.me,u.room.round_id]))
				for u in players:u.room.stop()
				quit()
	return false
