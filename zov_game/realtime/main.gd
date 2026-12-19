extends "res://realtime/painter.gd"

const Checkpoint = preload("res://realtime/checkpoint.gd")
var notice := ""
var notice_until := 0
const Session = preload("res://realtime/session.gd")
const Maps = preload("res://maps/catalog.gd")
const Profile = preload("res://realtime/profile.gd")
const Local = preload("res://network/local.gd")
const Spells = preload("res://abilities/catalog.gd").LABELS
const COLORS = [Color("81fa54"),Color("ff6c48"),Color("eb85ff"),Color("ccd2d7")]
const NEUTRALS = ["house_small","house_large","highrise","tower_small","tower_question","ruins_question"]
const LEVELS = ["Очень лёгкий","Лёгкий","Средний","Сложный","Эксперт"]
const CENTER = Vector2(640,360)
var game := Session.new()
var endpoint := Local.new(0,game.command)
var profile := Profile.new()
var receipt := {}
var pending := ""
var editor := LineEdit.new()
var feedback := ""
var faction: int = profile.get_stat("faction")
var level: int = profile.get_stat("level5",profile.get_stat("level",1)+1)
var rivals: Array = profile.get_stat("rivals",[(faction+1)%3,(faction+2)%3])
var map_id := Maps.preferred()
var cities := Maps.available()
var backgrounds := {}
var screen := "menu"
var buttons := {}
var selected := []
var ritual := ""
var pressed := ""
var pointer := Vector2.ZERO
var countdown := 0.0
var paths: bool = profile.get_stat("paths",true)
var portraits := []
var sound := preload("res://realtime/sound.gd").new()
var music_volume := 50
var effect_volume := 75
var quality := 2
var fullscreen := false
var previous_screen := ""
var last_screen := ""
const QUALITY = ["Низкое","Среднее","Высокое"]

func _ready():
	get_tree().auto_accept_quit=false
	add_child(sound)
	music_volume=profile.get_stat("music",50)
	effect_volume=profile.get_stat("sounds",75)
	quality=profile.get_stat("quality",2)
	fullscreen=profile.get_stat("fullscreen",false)
	apply_options()
	editor.position=Vector2(383,272)
	editor.size=Vector2(514,56)
	editor.max_length=14
	editor.alignment=HORIZONTAL_ALIGNMENT_CENTER
	editor.add_theme_font_size_override("font_size",24)
	editor.placeholder_text="Имя игрока"
	editor.text_submitted.connect(func(_value): action("save_name"))
	add_child(editor)
	editor.hide()
	for id in cities:
		backgrounds[id] = Maps.read(id).background
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map=") and cities.has(arg.substr(6)):
			map_id = arg.substr(6)
			screen = "prep"
	if "--resume" in OS.get_cmdline_user_args():
		checkpoint(false)
	var sheet: Image = load("res://assets/faction_crests.webp").get_image()
	for i in [1,0,2]:
		var key := "res://crest%d.png" % portraits.size()
		portraits.append(key)
		var w: int = sheet.get_width()/3
		var crop: Image = sheet.get_region(Rect2i(i*w,0,w,sheet.get_height()))
		textures[key] = ImageTexture.create_from_image(crop)

func prepare():
	selected.clear()
	pressed = ""
	ritual = ""
	receipt.clear()
	game.start(map_id,faction,level,rivals,profile.bonuses())
	screen = "count"
	countdown = 4
	buttons.clear()

func _physics_process(dt):
	if screen == "count":
		var old := ceili(countdown)
		countdown -= dt
		if old!=ceili(countdown) and countdown>0:
			sound.cue("count")
		if countdown <= 0:
			screen = "battle"
	elif screen == "battle":
		game.tick(dt)
		for f in game.flashes:
			if f.age==0.0:
				sound.cue(f.get("kind","magic"))
		if selected:
			selected = selected.filter(func(id): return game.sites[id].owner == 0)
		if game.result:
			screen = "result"
			sound.cue("victory" if game.result=="Победа" else "defeat")
			receipt=profile.finish(game)
	if notice_until and Time.get_ticks_msec()>=notice_until:
		notice_until=0
		queue_redraw()
	if screen!=last_screen or screen in ["count","battle"]:
		last_screen=screen
		queue_redraw()

func hit(p: Vector2) -> String:
	var nearest := 1.0
	var key := ""
	for s in game.buildings:
		var delta: Vector2 = (p-s.pos+Vector2(0,24))/Vector2(49,52)
		if delta.length_squared()<nearest:
			key = s.id
			nearest = delta.length_squared()
	return key

func dispatch(target: String):
	var sources := selected.filter(func(id): return id != target and game.sites[id].power > 0)
	if endpoint.send({"kind":"dispatch","sources":sources,"target":target}):
		sound.cue("order")
		selected.clear()
	pressed = ""

func _input(e):
	if e is InputEventMouseMotion or e is InputEventMouseButton or e is InputEventKey:
		queue_redraw()
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F11:
		action("fullscreen")
		return
	if editor.visible and e is InputEventKey:
		if e.pressed and e.keycode==KEY_ESCAPE:
			action("profile")
		return
	if e is InputEventKey and e.pressed and not e.echo and e.ctrl_pressed:
		if e.keycode==KEY_S and screen in ["battle","pause"]:
			checkpoint(true)
		if e.keycode==KEY_L and screen in ["battle","menu","pause"]:
			checkpoint(false)
		return
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		pending=""
		feedback=""
		if screen == "battle" and (ritual or selected):
			cancel()
		elif screen == "battle":
			screen = "pause"
		elif screen == "pause":
			screen = "battle"
		elif screen=="settings" and previous_screen=="pause":
			screen="pause"
		elif screen != "count":
			screen = "menu"
		buttons.clear()
		return
	if e is InputEventMouseMotion:
		pointer = e.position
	if not e is InputEventMouseButton:
		return
	pointer = e.position
	if e.button_index == MOUSE_BUTTON_RIGHT:
		cancel()
		return
	if e.button_index != MOUSE_BUTTON_LEFT:
		return
	if e.pressed:
		for key in buttons:
			if buttons[key].has_point(pointer):
				buttons.clear()
				action(key)
				return
	if screen != "battle":
		return
	var id := hit(pointer)
	if not e.pressed:
		if pressed and id and id != pressed:
			dispatch(id)
		pressed = ""
		return
	if ritual:
		game.preview(0,ritual,pointer)
		sound.cue("magic")
		cancel()
	elif not id:
		cancel()
	elif game.sites[id].owner == 0 and (e.shift_pressed or not selected or id in selected):
		if e.shift_pressed and id in selected:
			selected.erase(id)
		else:
			if id not in selected:
				selected.append(id)
			pressed = id
	else:
		dispatch(id)

func cancel():
	pressed = ""
	selected.clear()
	ritual = ""

func action(key: String):
	queue_redraw()
	sound.cue("click")
	if key=="settings":
		previous_screen=screen
	if key=="quit":
		close_game()
		return
	if key in ["music","sounds","quality","fullscreen"]:
		match key:
			"music": music_volume=(music_volume+25)%125
			"sounds": effect_volume=(effect_volume+25)%125
			"quality": quality=(quality+1)%3
			"fullscreen": fullscreen=not fullscreen
		apply_options()
		if not profile.commit({"music":music_volume,"sounds":effect_volume,"quality":quality,"fullscreen":fullscreen}):
			notice="Не удалось записать настройки"
			notice_until=Time.get_ticks_msec()+2000
		return
	feedback=""
	if key=="retry":
		receipt=profile.finish(game)
		return
	if key=="rename":
		screen="rename"
		editor.text=profile.get_stat("name","Игрок")
		editor.show()
		editor.grab_focus()
		editor.select_all()
		return
	if key=="save_name":
		if not profile.rename_player(editor.text):
			feedback="Проверь имя и доступ к файлу профиля"
			return
		key="profile"
	editor.hide()
	if key.begins_with("buy_"):
		pending=key.substr(4)
		return
	if key=="confirm_buy" and pending:
		feedback=profile.purchase(pending)
		if not feedback:
			feedback=profile.rules.skills[pending].title+" • куплен ранг "+str(profile.rank_of(pending))
		pending=""
		return
	pending=""
	if key.begins_with("f_"):
		faction = int(key.right(1))
		profile.update("faction",faction)
	elif key.begins_with("map_"):
		map_id = key.substr(4)
		Maps.remember(map_id)
	elif key.begins_with("level_"):
		level = int(key.right(1))
		profile.update("level5",level)
	elif key=="count":
		if rivals.size()==2:
			rivals.pop_back()
		else:
			rivals.append((rivals[0]+1)%3)
		profile.update("rivals",rivals)
	elif key.begins_with("bot_"):
		var i := int(key.right(1))
		rivals[i] = (rivals[i]+1)%3
		profile.update("rivals",rivals)
	elif Spells.has(key):
		var next := "" if key == ritual else key
		cancel()
		ritual = next
	elif key == "start":
		prepare()
	elif key == "paths":
		paths = not paths
		profile.update("paths",paths)
	else:
		screen = key
		cancel()

func button(key: String,title: String,x: int,y: int,w: int,h:=46,active:=false):
	var r := Rect2(x,y,w,h)
	buttons[key] = r
	var hot := r.has_point(pointer)
	panel(r,Color("1b5746") if active else (Color("26465a") if hot else Color("152839")),GOLD if hot or active else Color("567480"))
	say(title,x+w/2.0,y+h/2.0,20,GOLD if active else WHITE)

func _draw():
	render()
	if Time.get_ticks_msec()<notice_until:
		say(notice,640,35,20,GOLD)

func render():
	buttons.clear()
	if screen in ["battle","count","pause","result"]:
		field()
		if screen == "battle":
			hud()
		else:
			overlay()
		return
	art(backgrounds[map_id],CENTER,720,false,1,1280)
	box(Rect2(0,0,1280,720),Color("02081497"))
	if screen == "menu":
		menu()
	elif screen == "prep":
		prep()
	elif screen in ["profile","rename","store","skills"]:
		progress_page()
	else:
		info()

func menu():
	var f: Dictionary = game.rules.factions[faction].duplicate()
	var boosts := profile.bonuses()
	for stat in boosts:
		f[stat]*=boosts[stat]
	panel(Rect2(48,28,1184,75))
	art("unit%d"%faction,Vector2(101,65),63)
	buttons["profile"]=Rect2(48,28,272,75)
	say(profile.get_stat("name","Игрок"),217,54,17,GOLD)
	say("Профиль   •   Ур. %d   ›"%profile.level(),217,82,15,MINT)
	var data := [["Рейтинг",profile.rating()],["Звание",f.rank],["Победы",profile.rate()],["Монеты",profile.get_stat("coins",0)],["Кристаллы",profile.get_stat("gems",0)]]
	for i in 5:
		var x := [400,595,790,956,1132][i] as int
		say(data[i][0],x,51,15,MUTED)
		say(data[i][1],x,78,19,GOLD)
	panel(Rect2(75,148,597,501),Color("081522cd"))
	say(f.name.to_upper(),373,194,35,GOLD)
	art(portraits[faction],Vector2(253,370),259)
	for j in 3:
		say(["Атака","Скорость","Прирост"][j],505,270+j*79,17,MUTED)
		say(["× %.2f"%f.attack,"%d пикс./с"%f.speed,"%.2f / с"%f.growth][j],505,302+j*79,22,MINT)
	for i in 3:
		button("f_%d"%i,game.rules.factions[i].name,98+i*188,564,175,54,i==faction)
	say("ЗОМБИ   •   ОБОРОТНИ   •   ВАМПИРЫ",944,171,21,GOLD)
	button("quit","Выход",1077,111,155,38)
	var entries := {"prep":"Играть","top":"Топ 100","friends":"Игра с друзьями","skills":"Навыки","store":"Магазин","settings":"Настройки"}
	if FileAccess.file_exists(Checkpoint.PATH):
		say("Ctrl+L — продолжить сохранённый бой",944,656,16,MUTED)
	var j := 0
	for k in entries:
		button(k,entries[k],756,220+j*70,377,53,j==0)
		j += 1

func prep():
	panel(Rect2(67,30,1146,657))
	say("ПОДГОТОВКА К БОЮ",640,77,29,GOLD)
	var i := 0
	for id in cities:
		button("map_"+id,cities[id],106,132+i*55,320,46,id==map_id)
		i += 1
	art(backgrounds[map_id],Vector2(638,286),244,false,1,383)
	say("КАРТА",638,134,16,MUTED)
	say(cities[map_id],638,437,20,MINT)
	button("count","Соперников   ‹   %d   ›"%rivals.size(),853,132,319,46)
	for n in rivals.size():
		var y := 223+n*125
		art("unit%d"%rivals[n],Vector2(898,y+29),76)
		say("Бот %d"%(n+1),1055,y-9,17,COLORS[n+1])
		button("bot_%d"%n,"‹  "+game.rules.factions[rivals[n]].name+"  ›",947,y+12,223)
	say("СЛОЖНОСТЬ СОПЕРНИКОВ",640,494,16,MUTED)
	for n in 5:
		button("level_%d"%n,LEVELS[n],106+216*n,519,202,46,n==level)
	button("menu","Назад",106,606,320)
	say("Игрок   •   "+game.rules.factions[faction].name,638,629,19,COLORS[0])
	button("start","В бой",853,606,319,48,true)

func info():
	panel(Rect2(236,120,808,485))
	var titles := {"top":"Топ 100","friends":"Игра с друзьями","rituals":"Допы","settings":"Настройки"}
	say(titles[screen],640,180,32,GOLD)
	match screen:
		"settings":
			button("fullscreen","Полный экран   •   "+toggle(fullscreen),275,235,350,48,fullscreen)
			button("quality","Графика   •   "+QUALITY[quality],655,235,350,48)
			button("music","Музыка   •   %d%%"%music_volume,275,302,350,48)
			button("sounds","Звуки   •   %d%%"%effect_volume,655,302,350,48)
			button("paths","Стрелки в пути   •   "+toggle(paths),275,369,350,48,paths)
			say("F11   •   Полный экран",830,393,18,MUTED)
			say("Нажми на параметр для смены значения",640,453,17,GOLD)
			say("ЛКМ — приказ     Shift — группа     ПКМ — отмена     Esc — пауза",640,493,17)
		"rituals":
			for i in 5:
				var k = Spells.keys()[i]
				art(k,Vector2(383,247+51*i),46)
				say(Spells[k],580,247+51*i)
			say("В бою доступен просмотр анимаций без расхода энергии.",640,495,16,MINT)
		"top":
			say("Мировая таблица недоступна в локальной игре.",640,280)
			say("Сыграно боёв   %d       Победы   %d       Доля побед   %s"%[profile.get_stat("games"),profile.get_stat("wins"),profile.rate()],640,355,20,MINT)
		"friends":
			say("Для приглашений нужна сетевая игра.",640,300)
			button("prep","Играть с ботами",460,380,360)
	button("pause" if screen=="settings" and previous_screen=="pause" else "menu","Назад",490,533,300)

func badge(p: Vector2,owner: int,count: int):
	var w := maxf(25,12+str(count).length()*11)
	panel(Rect2(p.x-w/2,p.y-12,w,24),Color("101520"),COLORS[owner])
	say(count,p.x,p.y,17,COLORS[owner])

func building(s: Dictionary):
	var tex: String
	var h: float = [71,85,101,70,94,63][s.sprite]
	if s.owner == 3:
		tex = "res://assets/neutral/"+NEUTRALS[s.sprite]+".png"
	else:
		var kind: int = game.actors[s.owner].type
		if s.base:
			tex = "res://assets/city/team_%d.png"%kind
			h = 99
		else:
			tex = ("altar" if s.sprite>=3 else "home")+str(kind)
	art(tex,s.pos+Vector2(0,12-h/2),h)
	badge(s.pos+Vector2(0,11),s.owner,s.power)

func field():
	art(game.background,CENTER,720,false,1,1280)
	var hover := hit(pointer) if screen=="battle" else ""
	if hover:
		mark(game.sites[hover].pos,COLORS[game.sites[hover].owner])
	for id in selected:
		var p: Vector2 = game.sites[id].pos
		mark(p,COLORS[0])
		arrow(p,game.sites[hover].pos if hover else pointer)
	if paths:
		for q in game.squads:
			if q.owner==0:
				arrow(q.pos,game.sites[q.target].pos)
	for s in game.buildings:
		building(s)
	for q in game.squads:
		var left: bool = game.sites[q.target].pos.x<q.pos.x
		for i in mini(1 if quality==0 else 3,q.power):
			var offset := Vector2([0,-16,16][i],[-12,0,0][i]+sin(game.elapsed*17+i)*2.1)
			art("unit%d"%game.actors[q.owner].type,q.pos+offset+Vector2(0,-17),39,left)
		badge(q.pos+Vector2(0,-59),q.owner,q.power)
	for f in game.flashes:
		if f.has("kind"):
			clash(f)
			continue
		art(f.art,f.pos-Vector2(0,20+f.age*25),60+85*f.age,false,1-f.age/0.8)

		if f.get("actor",0)>0:
			say("Бот %d • %s (просмотр)"%[f.actor,Spells[f.ritual]],clampf(f.pos.x,155,1125),maxf(25,f.pos.y-98),14,COLORS[f.actor])

func hud():
	button("pause","Пауза",1159,12,107,36)
	panel(Rect2(382,630,516,90))
	art("energy",Vector2(422,666),49)
	var amount: float = game.actors[0].energy
	say("%d / %d"%[amount,game.rules.energy.limit],813,663,18,GOLD)
	box(Rect2(402,700,476,10),Color("253443"))
	box(Rect2(402,700,476*amount/game.rules.energy.limit,10),GOLD)
	var hint := ""
	for i in 5:
		var k: String = Spells.keys()[i]
		var x := 464+57*i
		button(k,"",x,640,51,50,k==ritual)
		art(k,Vector2(x+25,665),46)
		if buttons[k].has_point(pointer) or ritual==k:
			hint = Spells[k]+"   •   Укажи точку для просмотра анимации"
	if ritual:
		art(ritual,pointer,47,false,0.7)
	if hint:
		panel(Rect2(355,584,570,36))
		say(hint,640,602,16,MINT)

func overlay():
	box(Rect2(0,0,1280,720),Color("0208148c"))
	if screen == "count":
		say("Сгущаем краски…" if countdown>3 else str(ceili(countdown)),640,354,44 if countdown>3 else 92,GOLD)
		say("Выбери своё здание и цель   •   Shift для группы   •   ПКМ для отмены",640,448,19)
	elif screen == "pause":
		panel(Rect2(417,215,446,291))
		say("Пауза",640,255,32,GOLD)
		say("Ctrl+S — сохранить    Ctrl+L — загрузить",640,295,16,MUTED)
		button("battle","Продолжить",463,328,354,50,true)
		button("settings","Настройки",463,394,354,40)
		button("menu","Выйти в меню",463,448,354,40)
	else:
		panel(Rect2(180,105,920,510))
		say(game.result,640,165,40,GOLD)
		say("%s    •    %02d:%02d"%[cities[map_id],int(game.elapsed)/60,int(game.elapsed)%60],640,218,19)
		for j in 4:
			say(["Фракция","Прирост","Отправлено","Захвачено"][j],334+201*j,292,17,MUTED)
		for i in game.actors.size():
			var a = game.actors[i]
			for j in 4:
				say([("Бот %d · "%i if i else "")+game.stats(i).name,a.grown,a.sent,a.captures][j],334+201*j,347+53*i,20,COLORS[i])
		if receipt.has("error"):
			say(receipt.error,640,493,18,GOLD)
		elif receipt:
			say("Опыт +%d     Монеты +%d     Рейтинг %+d     Кристаллы +%d     Уровень %d"%[receipt.xp,receipt.coins,receipt.rating,receipt.gems,receipt.level],640,493,18,GOLD)
		if receipt.get("retry",false):
			button("retry","Повторить запись",667,527,343,46,true)
		else:
			button("start","Ещё бой",667,527,343,46,true)
		button("menu","В меню",270,527,343)

func checkpoint(save: bool):
	if save:
		notice = "Бой сохранён" if Checkpoint.save(game,map_id) else "Не удалось сохранить бой"
	else:
		var slot := Checkpoint.restore()
		if slot.is_empty():
			notice = "Нет подходящего сохранения"
		else:
			game = slot.session
			map_id = slot.id
			level = game.difficulty
			rivals = game.actors.slice(1).map(func(a): return a.type)
			faction = game.actors[0].type
			endpoint = Local.new(0,game.command)
			screen = "battle"
			buttons.clear()
			cancel()
			notice = "Бой загружен"
	notice_until = Time.get_ticks_msec()+2200

func progress_page():
	panel(Rect2(93,44,1094,632))
	if screen=="rename":
		say("Имя игрока",640,209,32,GOLD)
		say("До 14 символов",640,357,18,MUTED)
		button("profile","Отмена",382,416,241)
		button("save_name","Сохранить",657,416,241,46,true)
		say(feedback,640,515,18,GOLD)
		return
	var tabs := {"profile":"Профиль","skills":"Навыки","store":"Магазин"}
	var index := 0
	for k in tabs:
		button(k,tabs[k],132+196*index,81,184,47,k==screen)
		index+=1
	say("Монеты   %d"%profile.get_stat("coins"),830,104,19,GOLD)
	say("Кристаллы   %d"%profile.get_stat("gems"),1040,104,19,MINT)
	if screen=="profile":
		player_page()
	else:
		training_page()
	button("menu","В меню",134,593,240)
	if screen=="skills":
		button("rituals","Допы",905,593,240)
	elif screen=="profile":
		button("rename","Изменить имя",905,593,240)
	if not profile.writable:
		say("Ошибка чтения профиля",640,615,17,GOLD)

func player_page():
	art(portraits[faction],Vector2(315,318),243)
	say(profile.get_stat("name","Игрок"),315,481,26,GOLD)
	say(game.rules.factions[faction].name,315,523,19,MUTED)
	var step := int(profile.rules.xp_per_level)
	var xp: int = profile.get_stat("xp")%step
	say("Уровень %d"%profile.level(),655,202,30,GOLD)
	say("%d / %d опыта"%[xp,step],1021,202,20,MINT)
	box(Rect2(540,244,568,13),Color("2a4252"))
	box(Rect2(540,244,568.0*xp/step,13),MINT)
	say("До следующего уровня осталось %d опыта"%[step-xp],824,289,17,MUTED)
	var fields := [["Боёв",profile.get_stat("games")],["Побед",profile.get_stat("wins")],["Поражений",profile.losses()],["Доля побед",profile.rate()],["Рейтинг",profile.rating()],["Всего опыта",profile.get_stat("xp")]]
	for n in 6:
		var x := 624+n%3*200
		var y := 364+int(n/3)*109
		say(fields[n][0],x,y,17,MUTED)
		say(fields[n][1],x,y+39,27,WHITE)
	say("За уровень   +%d кристалла"%profile.rules.gems_per_level,640,615,17,MINT)

func training_page():
	if pending:
		var d: Dictionary = profile.rules.skills[pending]
		art(d.icon,Vector2(640,245),120)
		say("%s   •   ранг %d"%[d.title,profile.rank_of(pending)+1],640,352,29,GOLD)
		say("Стоимость   %d %s"%[profile.price(pending),"монет" if d.currency=="coins" else "крист."],640,402,22)
		button("store","Отмена",383,468,242)
		button("confirm_buy","Купить",655,468,242,46,true)
		return
	say("Улучшения действуют на все твои фракции со следующего боя",640,171,18,MUTED)
	var row := 0
	for id in profile.rules.skills:
		var d: Dictionary = profile.rules.skills[id]
		var y := 239+row*86
		var rank := profile.rank_of(id)
		var cost := profile.price(id)
		panel(Rect2(134,y-37,1012,74),Color("132639"))
		art(d.icon,Vector2(192,y),61)
		say(d.title,342,y,22)
		say("Ранг %d / %d"%[rank,d.prices.size()],544,y,18,MUTED)
		say("+%d%%"%[rank*d.percent],706,y,23,MINT)
		if cost<0:
			say("Максимум",964,y,19,GOLD)
		elif screen=="skills":
			say("Следующий ранг   +%d%%"%[(rank+1)*d.percent],959,y,17,GOLD)
		else:
			var title := "+%d%%   •   %d %s"%[d.percent,cost,"монет" if d.currency=="coins" else "крист."]
			if profile.get_stat(d.currency)>=cost:
				button("buy_"+id,title,809,y-24,308,48,true)
			else:
				say(title,963,y-9,18,MUTED)
				say("Не хватает средств",963,y+15,14,MUTED)
		row+=1
	if feedback:
		say(feedback,640,551,18,GOLD)
	elif screen=="store":
		say("Монеты начисляются за бои, кристаллы — за уровни",640,551,17,MUTED)

func toggle(value: bool) -> String:
	return "Вкл" if value else "Выкл"

func apply_options():
	sound.mix(music_volume,effect_volume)
	Engine.max_fps=[30,60,120][quality]
	if DisplayServer.get_name()!="headless":
		var window := get_window()
		var mode := Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
		if window.mode!=mode:
			window.mode=mode

func clash(f: Dictionary):
	var t: float = f.age/0.8
	var strike := sin(minf(t*2.7,1.0)*PI)
	var p: Vector2 = f.pos-Vector2(0,26)
	var alpha := 1.0-smoothstep(0.35,1.0,t)
	if quality>0 and t<0.58:
		var step := Vector2(33-22*strike,9*strike)
		var opacity := 1.0-smoothstep(0.22,0.58,t)
		art("unit%d"%f.unit,p-step,46,false,opacity)
		if f.has("foe"):
			art("unit%d"%f.foe,p+Vector2(step.x,-step.y),46,true,opacity)
	if t>0.1:
		art("fire",p-Vector2(0,22*t),30+54*sin(t*PI),false,alpha)
	if quality==2 and t>0.18:
		for n in 7:
			var v := Vector2.RIGHT.rotated(-PI*(n+1)/8.0)
			var pos := p+v*(t-0.18)*106+Vector2(0,t*t*48)
			stroke(pos,pos+v*7,Color(1,0.77,0.35,alpha),2)
	if f.kind=="capture" and t>0.25:
		art("aura",p-Vector2(0,40*t),86+33*t,false,alpha*0.85)

var closing := false

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():
		close_game()

func close_game():
	if closing:
		return
	closing=true
	set_physics_process(false)
	set_process_input(false)
	editor.hide()
	sound.shutdown()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()
