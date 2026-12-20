extends SceneTree
func _initialize(): call_deferred("go")
func go():
	var u=load("res://realtime/Main.tscn").instantiate()
	root.add_child(u)
	u.recording=true
	u.profile=u.Profile.new("user://qa_progress.cfg")
	for k in ["menu","prep","settings","history","friends","lan_manual","lan_exit","workshop"]:
		u.action(k)
		u.render()
	var w=u.work
	w.action("owner")
	w.action("mirror")
	var event=InputEventMouseButton.new()
	event.button_index=1
	event.pressed=true
	event.position=Vector2(144,300)
	w.mouse(event)
	assert(w.valid(w.draft,2))
	for i in w.ITEMS.size(): w.prop([640,320,i])
	w.draw()
	w.action("test")
	assert(u.game.buildings.size()==2)
	u.render()
	u.action("menu")
	var s=u.game
	var samples=0
	for k in 5:
		for i in 3:
			u.level=k
			u.faction=i
			u.rivals=[1,2,0]
			u.map_id=u.cities.keys()[samples]
			u.prepare()
			u.screen="battle"
			u.render()
			for j in 900:
				s.tick(0.05)
				if j%300==0:u.render()
			assert(u.Checkpoint.save(s,u.map_id,"user://qa_check.save"))
			assert(u.Checkpoint.restore("user://qa_check.save").size()>0)
			samples+=1
	print("CPU + SAVES ",samples)
	s.start("ring",0,2,[1,2,1],{},[0,1,2,3],{"team":true,"pattern":1,"unlock":100})
	s.bots=false
	var a=s.sites.start_0
	var b=s.sites.start_1
	assert(s.command(0,{"kind":"dispatch","sources":[a.id],"target":b.id}))
	s.arrive(s.squads[0])
	assert(b.power>10 and b.owner==1)
	s.squads.clear()
	var total=0
	var old=0
	var net=u.room.Stream.new()
	for i in 100:
		for j in 3: s.tick(1.0/60)
		var data=net.encode(u,i%20==0)
		total+=var_to_bytes(["zov-3","frame",[1,data[0]]]).compress(0).size()
		old+=var_to_bytes(["zov-lan-1","frame",[0,s.elapsed,s.actors,s.buildings,s.squads,s.effects,s.flashes,s.result]]).compress(0).size()
	print("100 frames ",old," -> ",total)
	s.forfeit(1)
	assert(b.owner==4)
	for k in s.rules.rituals:
		s.actors[0].type=maxi(0,int(s.rules.rituals[k].race))
		s.actors[0].energy=1000
		a.power=10
		var ok=s.command(0,{"kind":"ability","id":k,"target":a.id,"pos":a.pos})
		assert(ok)
		print(k," ",ok)
		if ok:assert(not s.command(0,{"kind":"ability","id":k,"target":a.id,"pos":a.pos}))
	print("END")
	quit()
