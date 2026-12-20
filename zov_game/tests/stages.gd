extends "res://tests/realtime.gd"

const Save = preload("res://realtime/checkpoint.gd")

func move_to(p: Vector2):
	var e := InputEventMouseMotion.new()
	e.position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	ui._input(e)

func run():
	var temp := "user://stages_%d.cfg"%OS.get_process_id()
	ui=load("res://realtime/Main.tscn").instantiate()
	ui.profile=ui.Profile.new(temp)
	root.add_child(ui)
	ui.map_id="rail_yard"
	ui.rivals=[1,2]
	ui.faction=1
	ui.action("prep")
	for index in 8:
		ui.action("color_%d"%index)
		check(ui.teams[0]==index and ui.teams[1]!=index and ui.teams[2]!=index and ui.teams[2]!=ui.teams[1],"Цвет")
	ui.action("color_3")
	check(ui.Profile.new(temp).get_stat("color")==3,"Профиль")
	capture("prep2")
	ui.map_id="rail_yard"
	ui.rivals=[1,2]
	ui.prepare(true)
	ui.screen="battle"
	var s=ui.game
	for b in s.buildings:
		b.bonus=0
	s.bots=false
	for k in 7:
		for race in 4:
			for rank in (1 if race==3 else 4):
				var tex=load("res://realtime/houses/%d_%d_%d.png"%[k,race,rank])
				var img=tex.get_image()
				check(img.get_pixel(0,0).a<0.1 and img.get_used_rect().size.x>45,"Прозрачный спрайт %d %d %d"%[k,race,rank])
	var home=s.sites.start_0
	var tower=s.sites.site_9
	var target=s.sites.site_7
	var second=s.sites.site_8
	var third=s.sites.site_13
	second.owner=0
	third.owner=0
	home.rank=2
	home.power=85
	second.rank=1
	second.power=30
	third.rank=3
	third.power=33
	tower.power=100
	var air={"owner":1,"power":12,"pos":tower.pos+Vector2(70,-24),"target":tower.id}
	s.squads.append(air)
	s.tick(0.01)
	check(air.power==7 and s.flashes.back().kind=="zap","Серая ратуша")
	s.tick(0.1)
	check(air.power==7,"Интервал")
	click(home.pos,true)
	move_to(second.pos)
	move_to(home.pos)
	move_to(third.pos)
	move_to(target.pos)
	check(ui.selected.size()==3,"Выбор без повторов")
	capture("stage5")
	click(target.pos,false)
	check(s.squads.size()==4 and s.squads[1].rank==2 and ui.selected.is_empty(),"Групповой выход")
	s.squads.clear()
	s.flashes.clear()
	home.rank=0
	home.power=100
	second.power=20
	third.power=20
	click(home.pos,true)
	move_to(second.pos)
	click(second.pos,false)
	check(s.squads.size()==1 and s.squads[0].target==second.id and second.power==20,"Своя цель исключена")
	s.squads.clear()
	home.power=100
	click(home.pos,true)
	move_to(second.pos)
	click(Vector2.ZERO,false)
	check(not ui.selected and not s.squads,"Отмена")
	click(home.pos,true)
	move_to(second.pos)
	second.owner=1
	click(target.pos,false)
	check(s.squads.size()==1 and s.squads[0].owner==0,"Потерянный источник")
	s.squads.clear()
	var small=s.sites.site_3
	small.owner=0
	small.bonus=0
	small.power=10
	var upgrade={"kind":"upgrade","target":small.id}
	check(not s.command(1,upgrade),"Чужая постройка")
	ui.pointer=ui.promote_rect(small).get_center()
	capture("upgrade2")
	click(ui.pointer,true)
	click(ui.pointer,false)
	check(small.power==0 and small.remaining==2 and not s.command(0,upgrade),"Оплата до нуля")
	s.advance(small,1.0)
	check(small.power==0 and small.rank==0,"Нет производства")
	check(Save.save(s,ui.map_id,temp+".save"),"Запись")
	var restored=Save.restore(temp+".save").session
	check(restored.sites==s.sites and restored.actors==s.actors,"Таймеры и цвета")
	s.advance(small,1.0)
	check(small.rank==1 and s.capacity(small)==138,"Первое улучшение и округление")
	for rank in [1,2]:
		small.power=s.price(small)
		check(s.command(0,upgrade) and small.remaining==2*(rank+1),"Следующее улучшение")
		s.advance(small,small.remaining)
	check(small.rank==3 and not s.command(0,upgrade),"Последний уровень")
	s.arrive({"target":small.id,"power":400,"owner":2})
	check(small.power==100 and small.rank==0 and small.owner==2,"Лимит при захвате")
	small.power=90
	for count in [50,20]:
		s.arrive({"target":small.id,"power":count,"owner":2})
		s.advance(small,2.0)
		check(small.power==140,"Переполнение")
	check(s.command(2,upgrade),"Начало улучшения")
	s.arrive({"target":small.id,"power":200,"owner":0})
	check(small.remaining==0 and small.power==49,"Срыв модернизации")
	tower.owner=0
	tower.power=0
	tower.reload=0.0
	air.pos=tower.pos+Vector2(20,0)
	air.power=22
	tower.remaining=1.0
	s.squads=[air]
	s.advance(tower,0.1)
	check(air.power==17 and tower.rank==0 and tower.progress==0,"Стрельба при нуле и модернизации")
	s.advance(tower,0.9)
	s.advance(tower,0.6)
	check(air.power==7 and tower.rank==1 and tower.progress==0,"Усиленная стрельба")
	air.owner=0
	s.advance(tower,2.0)
	check(air.power==7 and tower.progress>0,"Своих не трогать")
	tower.power=200
	check(s.radius(tower)==137.5,"Ограничение радиуса")
	var high=s.sites.site_10
	high.owner=2
	high.power=199
	s.advance(high,4.0)
	check(high.power==200,"Лимит высотки")
	for path in [temp,temp+".save"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Этапы 1–5, проверок ",checks,", ошибок ",failures)
	quit(1 if failures else 0)
