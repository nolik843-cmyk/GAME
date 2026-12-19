extends "res://tests/realtime.gd"

const Profile = preload("res://realtime/profile.gd")
const Save = preload("res://realtime/checkpoint.gd")

func run():
	var path := "user://progress_%d.cfg"%OS.get_process_id()
	var slot := path+".save"
	var p := Profile.new(path)
	check(p.rating()==1500 and p.level()==1 and p.rate()=="—","Старт")
	check(not p.rename_player("  ") and p.rename_player("Александр"),"Имя")
	check(p.purchase("unknown")!="" and p.purchase("attack")!="","Недостаточно денег")
	ui=load("res://realtime/Main.tscn").instantiate()
	ui.profile=p
	ui.faction=0
	ui.level=2
	ui.rivals=[1]
	root.add_child(ui)
	ui.map_id="rail_yard"
	ui.prepare(true)
	check(p.finish(ui.game).has("error"),"Нет награды до завершения")
	check(Save.save(ui.game,ui.map_id,slot),"Слот")
	ui.screen="battle"
	# Script both sides of a duel through the normal dispatch interface.
	# При новом приросте отправленный ботом отряд должен погибнуть у нейтралов.
	ui.game.sites.site_7.power=60
	ui.game.bots=false
	for i in 300:
		ui._physics_process(1.0/60)
	ui.game.command(0,{"kind":"dispatch","sources":["start_0"],"target":"start_1"})
	for i in 300:
		ui._physics_process(1.0/60)
	ui.game.command(1,{"kind":"dispatch","sources":["start_1"],"target":"site_7"})
	for i in 720:
		ui._physics_process(1.0/60)
	check(ui.screen=="result" and ui.receipt.rating==8 and p.get_stat("xp")==60,"Результат")
	capture("reward")
	ui.recording=false
	p=Profile.new(path)
	ui.profile=p
	var old=Save.restore(slot).session
	old.result="Поражение"
	check(p.finish(old).has("error") and p.get_stat("games")==1,"Повтор слота")
	for result in ["Победа","Поражение","Победа","Победа","Победа","Поражение"]:
		ui.prepare(true)
		ui.game.result=result
		check(not p.finish(ui.game).has("error"),"Новая партия")
	check(p.level()==4 and p.rating()==1524 and p.losses()==2 and p.rate()=="71%","Статистика")
	check(p.get_stat("coins")==280 and p.get_stat("gems")==6,"Начисления")
	ui.action("profile")
	capture("profile")
	ui.action("store")
	ui.action("buy_attack")
	ui.action("store")
	check(p.rank_of("attack")==0,"Отмена")
	for id in ["attack","defense","speed","growth"]:
		ui.action("buy_"+id)
		ui.action("confirm_buy")
		check(p.rank_of(id)==1,"Покупка "+id)
	capture("shop")
	ui.action("skills")
	capture("skills")
	ui.recording=false
	p=Profile.new(path)
	check(p.get_stat("coins")==180 and p.get_stat("gems")==4 and p.get_stat("name")=="Александр","Перезапуск")
	check(p.bonuses().attack==1.03 and p.bonuses().speed==1.04,"Множители")
	var s := Session.new()
	s.start("rail_yard",0,2,[0],p.bonuses())
	check(s.stats(0).attack>s.stats(1).attack and s.stats(0).defense>s.stats(1).defense,"Только игрок")
	check(old.stats(0).speed==120 and s.stats(0).speed>120,"Старый бой")
	check(Save.save(s,"rail_yard",slot) and Save.restore(slot).session.stats(0)==s.stats(0),"Снимок навыков")
	s.bots=false
	s.command(0,{"kind":"dispatch","sources":["start_0"],"target":"start_1"})
	s.command(1,{"kind":"dispatch","sources":["start_1"],"target":"start_0"})
	s.tick(0.1)
	check(s.squads[0].pos.distance_to(s.sites.start_0.pos)>s.squads[1].pos.distance_to(s.sites.start_1.pos),"Скорость")
	for i in 1550:
		s.tick(1.0/60)
	check(s.actors[0].grown>s.actors[1].grown,"Прирост")
	p.update("coins",2000)
	for n in 4:
		check(p.purchase("attack")=="","Следующий ранг")
	var money=p.get_stat("coins")
	check(p.purchase("attack")!="" and p.get_stat("coins")==money,"Лимит")
	p.path=path+"/missing.cfg"
	check(p.purchase("defense")!="" and p.get_stat("coins")==money,"Откат")
	var legacy := ConfigFile.new()
	legacy.set_value("profile","games",9)
	legacy.set_value("profile","wins",4)
	legacy.save(path)
	p=Profile.new(path)
	check(p.losses()==5 and p.rating()==1500 and p.level()==1,"Старый профиль")
	for file in [slot,path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Профиль: ",checks," проверок, ошибок ",failures)
	quit(1 if failures else 0)
