extends Node

# Прямой ENet без ретрансляции команд между гостями.
const PORT := 28741
const VERSION := "zov-lan-1"
const LIMIT := 524288
const INTERVAL := 1.0/20
var peer: ENetMultiplayerPeer
var host := false
var phase := "off"
var address := ""
var members := []
var online := {}
var pending := {}
var sent := {}
var status := ""
var timer := 0.0
var clock := 0.0
var options := {}
var ui
var field := LineEdit.new()
var addresses := []
var index := 0
var failure := ""
var last_sync := 0
var quitting := false

func _ready():
	ui=get_parent()
	field.position=Vector2(663,311)
	field.size=Vector2(395,54)
	field.max_length=15
	field.placeholder_text="IPv4 ведущего"
	field.alignment=HORIZONTAL_ALIGNMENT_CENTER
	field.add_theme_font_size_override("font_size",22)
	field.hide()
	add_child(field)
	field.text_submitted.connect(func(_value):ui.action("lan_join"))

func open():
	status=""
	addresses.clear()
	for ip in IP.get_local_addresses():
		if ip.is_valid_ip_address() and not ":" in ip and not ip.begins_with("127.") and not ip.begins_with("169.254."):
			if ip.begins_with("26."):
				addresses.push_front(ip)
			else:
				addresses.append(ip)
	index=0
	ui.screen="friends"
	field.show()

func identity():
	return {"name":str(ui.profile.get_stat("name","Игрок")).left(14),"race":ui.faction,"color":ui.teams[0],"level":ui.profile.level()}

func start(ip: String, serving: bool):
	if phase!="off":
		return
	if not ip.is_valid_ip_address() or ":" in ip or ip in ["0.0.0.0","255.255.255.255"]:
		status="Укажите IPv4 из окна Radmin VPN"
		return
	host=serving
	peer=ENetMultiplayerPeer.new()
	peer.peer_connected.connect(connected)
	peer.peer_disconnected.connect(disconnected)
	var err: Error
	if host:
		peer.set_bind_ip(ip)
		err=peer.create_server(PORT,3)
	else:
		err=peer.create_client(ip,PORT)
	if err!=OK:
		peer=null
		status="Проверьте адрес и доступность порта UDP %d"%PORT
		return
	address=ip
	last_sync=Time.get_ticks_msec()
	field.hide()
	status=""
	if host:
		phase="lobby"
		options={"pace":ui.pace_index,"spells":ui.spells_on}
		register(1,identity())
	else:
		phase="joining"
	ui.buttons.clear()

func connected(id: int):
	online[id]=true
	if host:
		pending[id]=Time.get_ticks_msec()
	elif id==1:
		post(1,"hello",identity())

func disconnected(id: int):
	online.erase(id)
	pending.erase(id)
	sent.erase(id)
	if phase in ["off","done"]:
		return
	if not host:
		failure="Связь с ведущим потеряна"
		return
	var i=seat(id)
	if i<0:
		return
	if phase=="lobby":
		members.remove_at(i)
		broadcast_lobby()
	else:
		failure="Игрок вышел. Дружеский бой остановлен"

func seat(id: int) -> int:
	for i in members.size():
		if members[i].id==id:
			return i
	return -1

func register(id: int, data: Dictionary):
	if phase!="lobby" or members.size()>=4 or seat(id)>=0:
		return
	if not data.get("race") is int or data.race not in range(3) or not data.get("color") is int or data.color not in range(8):
		return
	if not data.get("name") is String or not data.get("level") is int:
		return
	var color: int=data.color
	while members.any(func(m):return m.color==color):
		color=(color+1)%8
	var title: String=data.name.replace("\n"," ").replace("\r"," ").strip_edges().left(14)
	members.append({"id":id,"name":title if title else "Игрок","race":data.race,"color":color,"ready":id==1,"level":clampi(data.level,1,100000)})
	pending.erase(id)
	broadcast_lobby()

func post(id: int, kind: String, data=null) -> bool:
	if not online.has(id) or not peer or peer.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED:
		return false
	var raw := var_to_bytes([VERSION,kind,data])
	if raw.size()>LIMIT:
		return false
	var packet := PackedByteArray()
	packet.resize(4)
	packet.encode_u32(0,raw.size())
	packet.append_array(raw.compress(FileAccess.COMPRESSION_FASTLZ))
	peer.set_target_peer(id)
	peer.transfer_mode=MultiplayerPeer.TRANSFER_MODE_RELIABLE
	return peer.put_packet(packet)==OK

func broadcast(kind: String,data=null):
	for m in members:
		if m.id!=1:
			post(m.id,kind,data)

func broadcast_lobby():
	broadcast("lobby",[members,options])
	ui.buttons.clear()
	ui.queue_redraw()

func send(command: Dictionary) -> bool:
	if phase!="battle":
		return false
	return post(1,"order",command)

func order(i: int, data: Dictionary) -> bool:
	if phase!="battle" or i<1 or ui.game.actors[i].place or not data.get("target") is String:
		return false
	match data.get("kind"):
		"dispatch":
			if not data.get("sources") is Array or data.sources.size()>ui.game.buildings.size():
				return false
			for source in data.sources:
				if not source is String:
					return false
		"upgrade","ability":
			pass
		_:
			return false
	return ui.game.command(i,data)

func handle(id: int, kind: String, data):
	if host:
		var i=seat(id)
		if kind=="hello" and pending.has(id) and data is Dictionary:
			register(id,data)
		elif i>0 and kind=="ready" and phase=="lobby" and data is bool:
			members[i].ready=data
			broadcast_lobby()
		elif i>0 and kind=="order" and data is Dictionary:
			if not order(i,data):
				post(id,"reject")
		elif i>0 and kind=="ack":
			sent[id]=maxi(0,sent.get(id,0)-1)
		elif i>0 and kind=="leave":
			peer.disconnect_peer(id)
		return
	if id!=1:
		return
	match kind:
		"lobby":
			if phase not in ["joining","lobby"]:
				return
			members=data[0]
			options=data[1]
			ui.me=seat(peer.get_unique_id())
			if ui.me<1:
				failure="Место в комнате не найдено"
				return
			phase="lobby"
			ui.buttons.clear()
		"start":
			if phase=="lobby":
				begin(data)
		"frame":
			if phase in ["count","battle"]:
				apply_frame(data)
				post(1,"ack")
		"reject":
			ui.notice="Приказ не выполнен. Проверьте цель и гарнизон"
			ui.notice_until=Time.get_ticks_msec()+1700
		"end":
			if phase!="done":
				failure="Ведущий закрыл комнату"
	ui.queue_redraw()

func poll(dt: float):
	if phase=="done" and host:
		peer.poll()
		while peer.get_available_packet_count()>0:
			peer.get_packet()
		return
	if phase in ["off","done"]:
		return
	peer.poll()
	var now := Time.get_ticks_msec()
	if peer.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED:
		failure="Нет связи. Проверьте Radmin VPN и адрес ведущего"
	for n in mini(128,peer.get_available_packet_count()):
		var id := peer.get_packet_peer()
		var packet := peer.get_packet()
		if packet.size()<5 or packet.size()>LIMIT:
			continue
		var size := packet.decode_u32(0)
		if size<1 or size>(4096 if host else LIMIT):
			continue
		var raw := packet.slice(4).decompress(size,FileAccess.COMPRESSION_FASTLZ)
		if raw.size()!=size:
			continue
		var msg=bytes_to_var(raw)
		if not msg is Array or msg.size()!=3 or msg[0]!=VERSION or not msg[1] is String:
			continue
		last_sync=now
		handle(id,msg[1],msg[2])
	if host:
		for id in pending.keys():
			if now-pending[id]>8000:
				peer.disconnect_peer(id)
				pending.erase(id)
	elif phase=="joining" and now-last_sync>9000:
		failure="Комната недоступна. Проверьте IP и версию игры"
	elif phase in ["count","battle"] and now-last_sync>12000:
		failure="Ведущий перестал отвечать"
	if failure:
		var reason=failure
		stop()
		open()
		status=reason
		ui.queue_redraw()
		return
	clock+=dt
	if phase=="joining":
		ui.queue_redraw()

func can_start() -> bool:
	return members.size()>=2 and members.all(func(m):return m.ready)

func launch():
	if not host or phase!="lobby" or not can_start():
		return
	peer.refuse_new_connections=true
	var map=ui.Maps.random_city(members.size(),ui.profile.get_stat("recent",[]))
	var pattern=ui.Session.Patterns.choose(ui.profile,map)
	var recent=ui.profile.get_stat("recent",[]).duplicate()
	recent.append(map)
	ui.Session.Patterns.remember(ui.profile,map,pattern,recent.slice(-10))
	var setup=[map,pattern]
	broadcast("start",setup)
	begin(setup)
	sync(true)

func begin(setup: Array):
	var races=members.map(func(m):return m.race)
	var colors=members.map(func(m):return m.color)
	ui.map_id=setup[0]
	ui.faction=races[ui.me]
	for i in members.size():
		ui.COLORS[i]=ui.PALETTE[colors[i]]
	var game=ui.game
	game.start(setup[0],races[0],0,races.slice(1),{},colors,{"pattern":setup[1],"pace":ui.SPEEDS[options.pace],"spells":options.spells,"unlock":members.map(func(m):return m.level).min()})
	game.bots=false
	if not host:
		ui.endpoint=self
	ui.receipt.clear()
	ui.cancel()
	ui.trim_cache()
	ui.buttons.clear()
	ui.countdown=4
	ui.next_wing=0.0
	ui.screen="count"
	phase="count"
	timer=0.0
	quitting=false

func sync(force:=false):
	if not host or phase not in ["count","battle"]:
		return
	if not force and clock-timer<INTERVAL:
		return
	timer=clock
	var s=ui.game
	var data=[ui.countdown,s.elapsed,s.actors,s.buildings,s.squads,s.effects,s.flashes,s.result]
	for m in members:
		if m.id!=1 and (force or sent.get(m.id,0)<2):
			if post(m.id,"frame",data):
				sent[m.id]=sent.get(m.id,0)+1

func apply_frame(data: Array):
	var s=ui.game
	var before: float=s.elapsed
	if ceili(ui.countdown)!=ceili(data[0]) and data[0]>0:
		ui.sound.cue("count")
	ui.countdown=data[0]
	s.elapsed=data[1]
	s.actors=data[2]
	s.buildings=data[3]
	for b in s.buildings:
		s.sites[b.id]=b
	s.squads=data[4]
	s.effects=data[5]
	s.flashes=data[6]
	for f in s.flashes:
		if f.age<s.elapsed-before+0.00001:
			ui.sound.cue(f.get("ritual",f.get("kind","")))
	if s.elapsed>=ui.next_wing and s.squads.any(func(q):return q.get("air",false)):
		ui.sound.cue("wings")
		ui.next_wing=s.elapsed+0.68*s.pace
	ui.selected=ui.selected.filter(func(id):return s.sites[id].owner==ui.me)
	if data[7]:
		s.result="Победа" if s.actors[ui.me].place==1 else "Поражение"
		ui.screen="result"
		phase="done"
		quitting=false
		ui.sound.cue("victory" if s.result=="Победа" else "defeat")
	elif ui.countdown<=0:
		ui.screen="battle"
		phase="battle"

func stop():
	if peer:
		if phase!="done":
			if host:
				broadcast("end")
			else:
				post(1,"leave")
		if peer.get_connection_status()!=MultiplayerPeer.CONNECTION_DISCONNECTED and peer.host:
			peer.host.flush()
		peer.close()
	peer=null
	host=false
	phase="off"
	online.clear()
	pending.clear()
	sent.clear()
	members.clear()
	options={}
	failure=""
	status=""
	quitting=false
	field.hide()
	ui.me=0
	ui.game.bots=true
	ui.endpoint=ui.Local.new(0,ui.game.command)
	ui.cancel()
	ui.buttons.clear()
	ui.restore_preferences()
	ui.screen="menu"

func action(key: String):
	status=""
	match key:
		"lan_ip":
			if addresses:
				index=(index+1)%addresses.size()
		"lan_host":
			if addresses:
				start(addresses[index],true)
			else:
				status="Включите Radmin VPN и заново откройте этот экран"
		"lan_join":
			start(field.text.strip_edges(),false)
		"lan_copy":
			DisplayServer.clipboard_set(address)
			status="Адрес скопирован"
		"lan_ready":
			post(1,"ready",not members[ui.me].ready)
		"lan_start":
			if can_start():
				launch()
			else:
				status="Нужен хотя бы один друг и готовность всех гостей"
		"lan_speed","lan_spells":
			if host and phase=="lobby":
				if key=="lan_speed":
					options.pace=(options.pace+1)%4
				else:
					options.spells=not options.spells
				for m in members.slice(1):
					m.ready=false
				broadcast_lobby()
		"lan_exit":
			stop()
		"lan_confirm":
			ui.cancel()
			quitting=not quitting

func draw_room():
	ui.panel(Rect2(113,64,1054,591))
	ui.say("ИГРА С ДРУЗЬЯМИ",640,116,32,ui.GOLD)
	if phase=="off":
		ui.say("Подключитесь к одной сети Radmin VPN",640,165,20,ui.MINT)
		ui.panel(Rect2(176,216,444,267))
		ui.panel(Rect2(640,216,444,267))
		ui.say("Ваш адрес в Radmin VPN",398,265,21)
		ui.say("Адрес друга",862,265,21)
		ui.button("lan_ip",(addresses[index]+"    ›" if addresses else "Нет сетевого адреса"),200,311,395,54)
		ui.button("lan_host","Создать комнату",200,397,395,53,true)
		ui.button("lan_join","Подключиться",663,397,395,53,true)
		ui.say("Фракцию и цвет выберите в главном меню. При совпадении цвет сменится автоматически.",640,515,16,ui.MUTED)
	elif phase=="joining":
		ui.say("Подключение к "+address+"…",640,320,26,ui.MINT)
	else:
		ui.say("Ведущий   •   "+address,513,173,22,ui.MINT)
		ui.button("lan_copy","Скопировать IP",788,151,240,44)
		for i in 4:
			var y=235+56*i
			ui.panel(Rect2(181,y-24,918,49),Color("142636"))
			if i>=members.size():
				ui.say("Свободное место",640,y,17,ui.MUTED)
				continue
			var m=members[i]
			var color=ui.PALETTE[m.color]
			ui.say(m.name,347,y,19,color)
			ui.say(ui.game.rules.factions[m.race].name,585,y,18)
			ui.say("Вы" if i==ui.me else "Игрок %d"%(i+1),763,y,17,ui.MINT)
			ui.say("Ведущий" if i==0 else ("Готов" if m.ready else "Ожидание"),964,y,18,ui.GOLD if m.ready else ui.MUTED)
		var speed="Скорость  ×"+str(ui.SPEEDS[options.pace]).replace(".",",")
		var spells="Допы   •   "+ui.toggle(options.spells)
		if host:
			ui.button("lan_speed",speed,231,448,370,44)
			ui.button("lan_spells",spells,679,448,370,44)
		else:
			ui.say(speed,416,471)
			ui.say(spells,864,471)
		ui.say("Без рейтинга и улучшений профиля   •   Общий уровень допов — %d"%members.map(func(m):return m.level).min(),640,518,16,ui.MUTED)
		ui.button("lan_start" if host else "lan_ready","В бой" if host else ("Отменить готовность" if members[ui.me].ready else "Готов"),663,576,368,49,can_start() if host else members[ui.me].ready)
	if status:
		ui.say(status,640,548,17,ui.GOLD)
	ui.button("lan_exit","Выйти из комнаты" if phase=="lobby" else "Назад",249 if phase=="lobby" else 456,576,368,49)
