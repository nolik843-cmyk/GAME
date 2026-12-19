extends "res://tests/realtime.gd"

const Checkpoint = preload("res://realtime/checkpoint.gd")
const Profile = preload("res://realtime/profile.gd")

func run():
	var temp := "user://release_%s.cfg"%OS.get_process_id()
	ui=load("res://realtime/Main.tscn").instantiate()
	ui.profile=Profile.new(temp)
	ui.map_id="rail_yard"
	ui.paths=true
	root.add_child(ui)
	ui.action("settings")
	capture("settings")
	ui.recording=false
	for key in ["music","sounds","quality","fullscreen","paths"]:
		ui.action(key)
	var saved := Profile.new(temp)
	check(saved.get_stat("quality")==0 and saved.get_stat("fullscreen")==true and not saved.get_stat("paths"),"Графика")
	check(saved.get_stat("music")==75 and saved.get_stat("sounds")==100,"Громкость")
	for k in ui.sound.CUES:
		check(ui.sound.bank[k].get_length()>0.05,k)
	check(ui.sound.music.stream.loop and ui.sound.music.stream.get_length()>47,"Музыка")
	ui.action("quality")
	ui.action("quality")
	ui.action("fullscreen")
	ui.action("paths")
	ui.screen="battle"
	var s=ui.game
	var variants := 0
	var seen := {}
	var tick_count := 0
	var started := Time.get_ticks_msec()
	for map in Maps.available():
		for faction in 3:
			for level in 5:
				for count in [1,2,3]:
					var rivals := [(faction+1)%3,(faction+2)%3,faction].slice(0,count)
					s.start(map,faction,level,rivals,{},[0,1,4,2],{"unlock":8})
					var label := "%s %d %d %d"%[map,faction,level,count]
					var invalid := 0
					for b in s.buildings:
						if b.owner==4:
							seen[b.sprite]=true
						if ui.hit(b.pos)!=b.id:
							invalid+=1
					check(invalid==0,"Выбор объекта "+label)
					check(s.command(0,{"kind":"dispatch","sources":["start_0"],"target":"site_3"}),label)
					for n in 1200:
						s.tick(1.0/60)
						tick_count+=1
						if s.result:
							break
					check(s.actors[1].sent>0,label+" бот")
					check(s.squads.all(func(q):return q.power>0 and q.pos.is_finite()),label+" отряды")
					check(s.buildings.all(func(b):return b.power>=0 and (b.owner==4 or b.owner<count+1)),label+" гарнизон")
					variants+=1
	print(variants," вариантов, ",tick_count," тактов за ", Time.get_ticks_msec()-started," мс")
	check(seen.size()==6,"Все типы нейтральных построек на картах")
	for faction in 3:
		s.start("rail_yard",faction,2,[1])
		for site in s.buildings:
			if not site.base:
				site.owner=0
		ui.recording=true
		ui.frame.clear()
		ui.render()
		for prefix in ["0_","1_","2_","3_","4_","5_","6_"]:
			check(ui.frame.any(func(row):return row[0]=="image" and row[5].ends_with(prefix+str(faction)+"_0.png")),prefix)
		ui.recording=false
		for spell in ui.Spells:
			var energy=s.actors[0].energy
			check(not s.command(0,{"kind":"ability","id":spell,"pos":Vector2(450,330)}) and s.actors[0].energy==energy,"Отказ без энергии")
	s.start("rail_yard",0,2,[1],{},[0,1],{"legacy":true})
	s.bots=false
	var home=s.sites.start_0
	var foe=s.sites.start_1
	home.power=24
	check(s.command(0,{"kind":"dispatch","sources":["start_0"],"target":"site_9"}),"Выход")
	home.owner=1
	s.tick(1.0/60)
	check(s.result=="" and s.squads.size()==1,"Последний отряд в пути")
	for i in 360:
		s.tick(1.0/60)
		if s.flashes.any(func(f):return f.get("kind")=="capture"):
			break
	check(s.sites.site_9.owner==0 and s.result=="","Возврат с захватом")
	for i in 16:
		s.tick(1.0/60)
	ui.pointer=Vector2.ZERO
	capture("capture")
	ui.recording=false
	s.sites.site_9.owner=1
	s.tick(1.0/60)
	check(s.result=="Поражение","Нет войск и домов")
	s.start("rail_yard",2,3,[1])
	s.sites.start_1.owner=0
	s.squads=[{"owner":1,"pos":s.sites.site_7.pos,"power":1,"target":"site_7"}]
	s.tick(1.0/60)
	check(s.result=="Победа","Последний враг уничтожен")
	var t: float=s.elapsed
	s.tick(1.0)
	check(t==s.elapsed,"Итог фиксирован")
	var corrupt := temp+".save"
	var file := FileAccess.open(corrupt,FileAccess.WRITE)
	file.store_var(["rail_yard",9])
	file.close()
	check(Checkpoint.restore(corrupt).is_empty(),"Повреждённое сохранение")
	for path in [temp,corrupt]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Финальная проверка: ",checks,". Ошибок: ",failures)
	quit(1 if failures else 0)
