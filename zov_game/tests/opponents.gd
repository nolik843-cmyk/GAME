extends SceneTree
const Session = preload("res://realtime/session.gd")
const Maps = preload("res://maps/catalog.gd")
const Save = preload("res://realtime/checkpoint.gd")
const AI = preload("res://realtime/opponent.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String):
	checks += 1
	if not ok:
		push_error(label)
		failures += 1

func fixture(level: int):
	var s := Session.new()
	s.start("rail_yard",0,level,[0],{},[0,1],{"legacy":true})
	s.bots=false
	# Изолируем перехват от нейтральной ратуши на пути.
	s.sites.site_4.pos=Vector2(687,250)
	s.sites.start_1.pos=Vector2(200,100)
	s.sites.start_0.pos=Vector2(800,100)
	s.sites.start_0.power=17
	s.sites.start_1.power=3
	s.command(0,{"kind":"dispatch","sources":["start_0"],"target":"start_1"})
	return s

func _initialize():
	for level in 5:
		for id in Maps.available():
			for rivals in [[2],[2,2],[2,2,2]]:
				var s := Session.new()
				s.start(id,1,level,rivals)
				check(s.actors.size()==1+rivals.size() and s.stats(1).name=="Вампиры","Состав")
				check(s.buildings.filter(func(b):return b.base).size()==rivals.size()+1,"Старт")
				var path := "user://ai_%s.save"%OS.get_process_id()
				check(Save.save(s,id,path),"Запись")
				var loaded := Save.restore(path)
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
				check(loaded.has("session") and loaded.session.actors==s.actors and loaded.session.difficulty==level,"Загрузка")
				for n in 1200:
					s.tick(1.0/60)
				for i in range(1,s.actors.size()):
					check(s.actors[i].sent>0,"Бот бездействует "+id)
				check(s.actors[1].captures>0 or (s.actors.size()==3 and s.actors[2].captures>0),"Захват "+id)
		var game = fixture(level)
		var donor = game.sites.site_3
		donor.owner=1
		donor.pos=Vector2(200,240)
		donor.power=23
		AI.play(game,1)
		check(game.squads.size()==2 and game.squads.back().target=="start_1","Подкрепление")
		for n in 330:
			game.tick(1.0/60)
		check(game.sites.start_1.owner==1,"Защита")
		game=fixture(level)
		game.sites.start_1.power=30
		AI.play(game,1)
		check(game.squads.size()==2,"Встречный приказ")
		for n in 175:
			game.tick(1.0/60)
		check(game.squads.size()==1 and game.squads[0].owner==1 and game.squads[0].power==13,"Перехват до цели")
		game=fixture(level)
		game.elapsed=22
		AI.play(game,1)
		check(game.actors[1].used.is_empty() and game.actors[1].energy==100,"Не хватает энергии")
		check(game.sites.start_1.power==3 and game.squads.size()==1,"Слабый гарнизон остаётся")
	print("ИИ: ",checks," проверок, ошибок ",failures)
	quit(1 if failures else 0)
