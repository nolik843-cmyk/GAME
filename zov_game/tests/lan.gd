extends "res://tests/realtime.gd"

var games=[]
var prefix="user://lan_"+str(OS.get_process_id())
const IP4="127.0.0.1"

func pump(n: int):
	for i in n:
		for g in games:
			g._physics_process(1.0/60)
		OS.delay_msec(2)

func run():
	for i in 4:
		var g=load("res://realtime/Main.tscn").instantiate()
		g.profile=g.Profile.new(prefix+str(i))
		g.profile.rename_player(["Александр","Илья","Андрей","Мария"][i])
		root.add_child(g)
		g.set_physics_process(false)
		g.faction=i%3
		g.choose_color(3)
		g.action("friends")
		games.append(g)
	ui=games[0]
	capture("lan_entry")
	ui.room.start(IP4,true)
	check(ui.room.phase=="lobby","Открытие комнаты")
	for i in range(1,4):
		games[i].room.field.text=IP4
		games[i].action("lan_join")
		pump(45)
	pump(45)
	for g in games:
		print(g.room.phase," ",g.me," ",g.room.members.size()," ",g.room.status)
		check(g.room.members.size()==4 and g.room.phase=="lobby","Четыре игрока")
	if failures:
		quit(1)
		return
	check(not ui.room.can_start(),"Ожидание гостей")
	for i in range(1,4):
		games[i].action("lan_ready")
	pump(40)
	check(ui.room.can_start(),"Готовность")
	ui.action("lan_speed")
	pump(30)
	check(not ui.room.can_start(),"Сброс готовности")
	for i in range(1,4):
		games[i].action("lan_ready")
	pump(40)
	capture("lan_lobby")
	ui.action("lan_start")
	pump(275)
	var guest=games[1]
	for g in games:
		print(g.screen," ",g.room.phase," ",g.game.elapsed)
		check(g.screen=="battle" and not g.game.bots,"Запуск")
		check(g.game.pattern==ui.game.pattern and g.map_id==ui.map_id,"Карта и схема")
		check(g.game.sites.keys()==ui.game.sites.keys(),"Здания")
		check(g.game.actors[g.me].type==g.faction,"Фракция")
		check(g.game.actors.map(func(a):return a.color).count(g.game.actors[g.me].color)==1 and g.COLORS[g.me]==g.PALETTE[g.game.actors[g.me].color],"Цвет")
	if failures:
		quit(1)
		return
	guest.endpoint.send({"kind":"dispatch","sources":["start_0"],"target":"start_1"})
	pump(20)
	check(ui.game.actors[0].sent==0,"Нельзя отправить чужих")
	guest.selected=["start_1"]
	guest.dispatch("start_0")
	pump(18)
	for g in games:
		check(g.game.actors[1].sent>0 and g.game.squads.size()==1,"Синхронизация приказа")
	ui.game.sites.start_2.power=100
	games[2].endpoint.send({"kind":"upgrade","target":"start_2"})
	ui.game.actors[3].energy=900.0
	games[3].endpoint.send({"kind":"ability","id":"locusts","pos":Vector2(420,311),"target":""})
	pump(20)
	for g in games:
		check(g.game.sites.start_2.remaining>0,"Модернизация")
		check("locusts" in g.game.actors[3].used,"Доп")
		g.recording=true
		g.render()
		g.recording=false
	ui.game.squads.clear()
	for b in ui.game.buildings:
		b.owner=1
	pump(70)
	for g in games:
		check(g.screen=="result" and g.game.result==("Победа" if g==guest else "Поражение"),"Результат "+str(g.me))
		check(g.profile.get_stat("games")==0,"Дружеский матч")
	for g in games:
		g.action("lan_exit")
		check(g.screen=="menu" and g.me==0 and g.game.bots,"Выход")
		g.action("friends")
	ui.room.start(IP4,true)
	guest.room.start(IP4,false)
	pump(60)
	check(guest.room.members.size()==2,"Повторное подключение")
	ui.action("lan_exit")
	pump(60)
	check(guest.room.phase=="off","Закрытие комнаты")
	for i in 4:
		games[i].room.stop()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(prefix+str(i)))
	print("Сеть — проверок ",checks,", ошибок ",failures)
	quit(1 if failures else 0)
