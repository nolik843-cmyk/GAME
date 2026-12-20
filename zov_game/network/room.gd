extends Node

# Прямой ENet без ретрансляции команд между гостями.
const PORT := 28741
const VERSION := "zov-3"
const LIMIT := 524288
const INTERVAL := 1.0/20
var peer: ENetMultiplayerPeer
var host := false
var phase := "off"
var address := ""
var members := []
var online := {}
var pending := {}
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

const Stream=preload("res://network/stream.gd")
var stream=Stream.new()
var password=LineEdit.new()
var title=LineEdit.new()
var chat=LineEdit.new()
var messages=[]
var advanced=false
var udp=PacketPeerUDP.new()
var found={}
var beacon=0.0
var heart=0.0
var leader=0
var missing={}
var wait_left=0.0
var retry_at=0.0
var reconnecting=false
var probe=0.0
var token=Crypto.new().generate_random_bytes(16).hex_encode()
var round_id=0
var ping=0
var loss=0.0
var setup_data=[]
var active_password=""
var marker=Vector2.ZERO
var marker_until=0.0

func signal_ally(pos):
	if host: route(ui.me,pos)
	else: post(1,"mark",pos)

func route(i,pos):
	if phase!="battle" or not ui.game.team_mode or not pos is Vector2 or not Rect2(0,0,1280,720).has_point(pos): return
	var target=i^1
	if target==ui.me:
		marker=pos
		marker_until=clock+3.0
	elif members[target].id>1: post(members[target].id,"mark",pos)


func entry(node,placeholder,x,y,w,n):
	node.position=Vector2(x,y)
	node.size=Vector2(w,38)
	node.placeholder_text=placeholder
	node.max_length=n
	node.add_theme_font_size_override("font_size",17)
	add_child(node)
	node.hide()

func _ready():
	ui=get_parent()
	entry(field,"IPv4 ведущего",642,458,258,15)
	entry(title,"Название комнаты",171,216,320,24)
	entry(password,"Пароль, если нужен",171,271,320,24)
	password.secret=true
	entry(chat,"Сообщение  ·  Enter",165,507,950,78)
	field.text_submitted.connect(func(_value):ui.action("lan_join"))
	chat.text_submitted.connect(func(t):
		if t.strip_edges():
			if host: line(ui.me,t)
			else: post(1,"chat",t)
		chat.clear())

func inputs():
	title.visible=phase=="off" and ui.screen=="friends"
	password.visible=title.visible
	field.visible=advanced and title.visible
	chat.visible=phase=="lobby" and ui.screen=="friends"

func line(i,t):
	messages.append(members[i].name+"  ·  "+t.strip_edges().left(78))
	messages=messages.slice(-2)
	broadcast("chat",messages)
	ui.queue_redraw()

func open():
	status=""
	addresses.clear()
	for ip in IP.get_local_addresses():
		if ip.is_valid_ip_address() and not ":" in ip and not ip.begins_with("127.") and not ip.begins_with("169.254."):
			if ip.begins_with("26."): addresses.push_front(ip)
			else: addresses.append(ip)
	index=0
	ui.screen="friends"
	if not udp.is_bound():
		udp.bind(PORT+1,"0.0.0.0")
		udp.set_broadcast_enabled(true)
	inputs()

func discover():
	if not udp.is_bound(): return
	if host and phase=="lobby" and clock>=beacon:
		beacon=clock+1
		var bytes=var_to_bytes([VERSION,options.title,members.size(),active_password!=""])
		for ip in (["26.255.255.255"] if address.begins_with("26.") else ["255.255.255.255"]):
			udp.set_dest_address(ip,PORT+1)
			udp.put_packet(bytes)
	for k in mini(32,udp.get_available_packet_count()):
		var raw=udp.get_packet()
		if raw.size()>512 or host: continue
		var info=bytes_to_var(raw)
		if info is Array and info.size()==4 and info[0]==VERSION and info[1] is String and info[2] is int and info[3] is bool:
			found[udp.get_packet_ip()]=[info[1].left(24),info[2],info[3],clock]
			ui.queue_redraw()
	for ip in found.keys():
		if clock-found[ip][3]>4:
			found.erase(ip)
			ui.queue_redraw()

func identity():
	return {"name":str(ui.profile.get_stat("name","Игрок")).left(14),"race":ui.faction,"color":ui.teams[0],"level":ui.profile.level(),"token":token,"password":active_password}

func connect_to(ip,serving):
	if peer: peer.close()
	online.clear()
	pending.clear()
	peer=ENetMultiplayerPeer.new()
	peer.peer_connected.connect(connected)
	peer.peer_disconnected.connect(disconnected)
	var err
	if serving:
		peer.set_bind_ip(ip)
		err=peer.create_server(PORT,6)
	else:
		err=peer.create_client(ip,PORT)
	address=ip
	last_sync=Time.get_ticks_msec()
	if err!=OK:
		peer=null
		return false
	host=serving
	return true

func start(ip:String,serving:bool):
	if phase!="off": return
	active_password=password.text
	if not ip.is_valid_ip_address() or ":" in ip or not connect_to(ip,serving):
		status="Проверьте адрес и порт UDP 28741"
		return
	status=""
	leader=0
	ui.me=0
	if host:
		phase="lobby"
		options={"pace":ui.pace_index,"spells":ui.spells_on,"title":title.text.strip_edges().left(24) if title.text.strip_edges() else identity().name,"mode":0,"map":"","pattern":-1,"custom":{},"level":2}
		register(1,identity())
	else: phase="joining"
	ui.buttons.clear()
	inputs()

func connected(id:int):
	online[id]=true
	peer.get_peer(id).set_timeout(4,1200,3200)
	if host: pending[id]=Time.get_ticks_msec()
	elif id==1: post(1,"hello",identity())

func disconnected(id:int):
	online.erase(id)
	pending.erase(id)
	if phase=="off": return
	if not host:
		if phase in ["battle","count"]: retry_at=clock
		else: failure="Соединение закрыто"
		return
	var i=seat(id)
	if i<0: return
	if phase in ["lobby","done"]:
		members[i].gone=true
		if phase=="lobby": compact()
		else: broadcast("scores",members)
	else: lost(i)

func lost(i):
	if members[i].gone or members[i].bot: return
	if missing.is_empty() and wait_left<=0: wait_left=15.0
	missing[i]=true
	broadcast("wait",[wait_left,missing,members,leader])
	ui.cancel()

func recover_link(dt):
	wait_left=maxf(0,wait_left-dt)
	if not host:
		if reconnecting and wait_left<=0:
			failure="Время переподключения истекло"
			return
		if reconnecting and probe>0 and clock>=probe:
			migrate()
			return
		if reconnecting and clock>=retry_at:
			retry_at=clock+1.3
			connect_to(members[leader].ip,false)
		return
	if missing.is_empty() or wait_left>0: return
	for i in missing:
		members[i].gone=true
		ui.game.forfeit(i)
	missing.clear()
	broadcast("wait",[0,{},members,leader])
	sync(true)

func reconnect():
	reconnecting=true
	probe=clock+2.6
	retry_at=clock
	wait_left=15.0
	ui.cancel()

func migrate():
	probe=0.0
	ui.cancel()
	var old=leader
	for i in members.size():
		if i!=old and not members[i].bot and not members[i].gone and not missing.has(i):
			leader=i
			break
	if leader==old:
		failure="Нет доступного ведущего"
		return
	retry_at=clock+0.2
	if leader!=ui.me: return
	if not connect_to(members[leader].ip,true):
		failure="Не удалось принять комнату"
		return
	reconnecting=false
	ui.endpoint=ui.Local.new(ui.me,ui.game.command)
	members[leader].id=1
	stream=Stream.new()
	for i in members.size():
		if i!=leader:
			members[i].id=-100-i
			lost(i)

func seat(id:int)->int:
	for i in members.size():
		if members[i].id==id: return i
	return -1

func register(id:int,data:Dictionary):
	if data.get("password")!=active_password or not data.get("token") is String or data.token.is_empty():
		post(id,"error","Неверный пароль")
		return
	if phase in ["count","battle"]:
		for i in members.size():
			if members[i].token==data.token.sha256_text() and i!=leader and not members[i].gone:
				var prior=members[i].id
				members[i].id=id
				if prior>1 and prior!=id and online.has(prior):
					peer.disconnect_peer(prior,true)
					online.erase(prior)
				pending.erase(id)
				missing.erase(i)
				if missing.is_empty(): wait_left=0
				post(id,"resume",[members,leader,options,setup_data,round_id])
				broadcast("wait",[wait_left,missing,members,leader])
				sync(true)
				return
		post(id,"error","Бой уже начался")
		return
	if phase!="lobby" or members.size()>=4 or seat(id)>=0 or (options.mode==2 and members.size()>=2):
		post(id,"error","Нет свободных мест")
		return
	if not data.get("race") is int or data.race not in range(3) or not data.get("color") is int or data.color not in range(8): return
	if not data.get("name") is String or not data.get("level") is int: return
	var color:int=data.color
	while members.any(func(m):return m.color==color): color=(color+1)%8
	var name_text=data.name.replace("\n"," ").left(14)
	members.append({"id":id,"name":name_text,"race":data.race,"color":color,"ready":id==1,"level":clampi(data.level,1,100000),"ip":address if id==1 else peer.get_peer(id).get_remote_address(),"token":data.token.sha256_text(),"wins":0,"played":0,"gone":false,"bot":false,"again":false,"ms":0})
	pending.erase(id)
	broadcast_lobby()
func post(id: int, kind: String, data=null) -> bool:
	return deliver(id,kind,pack_message(kind,data))

func pack_message(kind,data):
	var raw := var_to_bytes([VERSION,kind,data])
	if raw.size()>LIMIT:
		return PackedByteArray()
	var packet := PackedByteArray()
	packet.resize(4)
	packet.encode_u32(0,raw.size())
	packet.append_array(raw.compress(FileAccess.COMPRESSION_FASTLZ))
	return packet

func deliver(id,kind,packet):
	if packet.is_empty(): return false
	if not online.has(id) or not peer or peer.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED:
		return false
	peer.set_target_peer(id)
	peer.transfer_channel=1 if kind=="move" else (2 if kind=="order" else 0)
	peer.transfer_mode=MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED if kind=="move" else MultiplayerPeer.TRANSFER_MODE_RELIABLE
	return peer.put_packet(packet)==OK

func broadcast(kind: String,data=null):
	var packet=pack_message(kind,data)
	for m in members:
		if m.id>1 and not m.gone:
			deliver(m.id,kind,packet)

func broadcast_lobby():
	broadcast("lobby",[members,options,leader])
	ui.buttons.clear()
	ui.queue_redraw()

func send(command: Dictionary) -> bool:
	if phase!="battle":
		return false
	return post(1,"order",command)

func order(i: int, data: Dictionary) -> bool:
	if phase!="battle" or i<0 or i==leader or wait_left>0 or ui.game.actors[i].place or not data.get("target") is String:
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

func handle(id:int,kind:String,data):
	if host:
		var i=seat(id)
		if kind=="hello" and pending.has(id) and data is Dictionary: register(id,data)
		elif i>=0 and not members[i].gone:
			if kind=="ready" and phase=="lobby" and data is bool:
				members[i].ready=data
				broadcast_lobby()
			elif kind=="order" and data is Dictionary:
				if not order(i,data): post(id,"reject")
			elif kind=="mark": route(i,data)
			elif kind=="chat" and phase=="lobby" and data is String: line(i,data)
			elif kind=="look" and phase=="lobby" and data in ["race","color"]: look(i,data)
			elif kind=="vote" and phase=="done": vote(i,data)
			elif kind=="leave": peer.disconnect_peer(id)
		return
	if id!=1: return
	match kind:
		"error": failure=str(data)
		"chat": messages=data
		"mark":
			marker=data
			marker_until=clock+3.0
		"lobby","resume":
			members=data[0]
			if kind=="lobby":
				options=data[1]
				leader=data[2]
				phase="lobby"
				ui.screen="friends"
			else:
				leader=data[1]
				options=data[2]
				setup_data=data[3]
				round_id=data[4]
				reconnecting=false
			ui.me=seat(peer.get_unique_id())
			if ui.me<0: failure="Нет места в комнате"
			ui.buttons.clear()
			inputs()
		"wait":
			wait_left=data[0]
			missing=data[1]
			members=data[2]
			leader=data[3]
			if wait_left>0: ui.cancel()
		"scores": members=data
		"metrics":
			if data.size()==members.size():
				for i in members.size(): members[i].ms=data[i]
		"start":
			if phase in ["lobby","done"]:
				members=data[0]
				options=data[1]
				round_id=data[3]
				begin(data[2])
		"move":
			if phase=="battle" and data[0]==round_id: stream.move(data[1])
		"frame":
			if phase in ["count","battle"] and data[0]==round_id:
				stream.apply(ui,data[1])
				if ui.game.result:
					phase="done"
					quitting=false
				elif ui.countdown<=0: phase="battle"
		"reject":
			ui.notice="Приказ не выполнен. Проверьте цель и гарнизон"
			ui.notice_until=Time.get_ticks_msec()+1700
		"end":
			if phase not in ["count","battle"]: failure="Ведущий закрыл комнату"
			else:
				reconnect()
				probe=clock+0.12
	ui.queue_redraw()

func poll(dt:float):
	clock+=dt
	if ui.screen=="friends": discover()
	if phase=="off": return
	if peer and peer.get_connection_status()!=MultiplayerPeer.CONNECTION_DISCONNECTED: peer.poll()
	var now=Time.get_ticks_msec()
	if not host and not reconnecting and (not peer or peer.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED):
		if phase in ["count","battle"]: reconnect()
		else: failure="Комната недоступна"
	if peer and peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
		receive()
	if host:
		for id in pending.keys():
			if now-pending[id]>8000:
				peer.disconnect_peer(id)
				pending.erase(id)
	elif phase=="joining" and now-last_sync>9000: failure="Комната недоступна"
	if phase in ["count","battle"]:
		if not host and not reconnecting and now-last_sync>3800: reconnect()
		if wait_left>0 or reconnecting or missing:
			recover_link(dt)
			ui.queue_redraw()
		elif not host:
			stream.smooth(ui,dt)
			ui.queue_redraw()
	if failure:
		var reason=failure
		stop()
		open()
		status=reason
		ui.queue_redraw()
		return
	if clock>heart:
		heart=clock+1
		ping=0
		loss=0
		for id in online:
			if not peer or not peer.host: continue
			var link=peer.get_peer(id)
			if not link: continue
			var ms=int(link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
			ping=maxi(ping,ms)
			loss=maxf(loss,link.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS)*100.0/65536)
			if host and seat(id)>=0: members[seat(id)].ms=ms
		if host and phase=="lobby": broadcast("metrics",members.map(func(m):return m.ms))
		if host and missing: broadcast("wait",[wait_left,missing,members,leader])

func receive():
	var now=Time.get_ticks_msec()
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

func look(i,k):
	if k=="race": members[i].race=(members[i].race+1)%3
	else:
		var c=members[i].color
		for j in 8:
			c=(c+1)%8
			if not members.any(func(m):return m.color==c): break
		members[i].color=c
	members[i].ready=i==leader
	broadcast_lobby()

func compact():
	var owner=members[leader]
	members=members.filter(func(m):return not m.bot and not m.gone)
	leader=members.find(owner)
	ui.me=leader
	ui.endpoint=ui.Local.new(leader,ui.game.command)
	for m in members:
		m.ready=m.id==1
		m.again=false
	phase="lobby"
	ui.screen="friends"
	inputs()
	broadcast_lobby()

func vote(i,value):
	if value=="back" or members.any(func(m):return m.gone):
		compact()
		return
	members[i].again=not members[i].again
	broadcast("scores",members)
	if members.all(func(m):return m.bot or m.again):
		options.map=""
		options.custom={}
		options.pattern=-1
		phase="lobby"
		for m in members: m.ready=true
		launch()

func can_start()->bool:
	var n=members.size()
	return n>=2 and (options.mode==0 or (options.mode==1 and n==4) or (options.mode==2 and n in [2,4])) and members.all(func(m):return m.ready)

func launch():
	if not host or phase!="lobby" or not can_start(): return
	if options.custom and not ui.work.valid(options.custom,4 if options.mode else members.size()):
		status="Проверьте число стартов карты"
		return
	if options.mode==2:
		while members.size()<4:
			var bot=members[0].duplicate()
			bot.id=-members.size()
			bot.name="Бот %d"%(members.size()-1)
			bot.race=randi()%3
			bot.bot=true
			bot.token=""
			bot.wins=0
			bot.played=0
			while members.any(func(m):return m.color==bot.color): bot.color=(bot.color+1)%8
			members.append(bot)
	var recent=ui.profile.get_stat("recent",[]).duplicate()
	if setup_data: recent.append(setup_data[0])
	if options.custom: options.map=options.custom.map
	var map=options.map if options.map else ui.Maps.random_city(members.size(),recent)
	var pattern=options.pattern if options.pattern>=0 else ui.Session.Patterns.choose(ui.profile,map)
	if setup_data and options.pattern<0 and pattern==setup_data[1]: pattern=(pattern+1)%ui.Session.Patterns.NAMES.size()
	recent.append(map)
	ui.Session.Patterns.remember(ui.profile,map,pattern,recent.slice(-10))
	for m in members: m.again=false
	round_id+=1
	broadcast("start",[members,options,[map,pattern],round_id])
	begin([map,pattern])
	sync(true)

func begin(setup:Array):
	setup_data=setup
	marker_until=0
	ui.work.testing=false
	ui.work.label.hide()
	stream=Stream.new()
	if setup[0] not in ui.Maps.ACTIVE or setup[1] not in range(ui.Session.Patterns.NAMES.size()) or (options.custom and (not ui.work.valid(options.custom,members.size()) or options.custom.map!=setup[0])):
		failure="Ошибка проверки карты"
		return
	var races=members.map(func(m):return m.race)
	var colors=members.map(func(m):return m.color)
	ui.map_id=setup[0]
	ui.faction=races[ui.me]
	for i in members.size():
		ui.COLORS[i]=ui.PALETTE[colors[i]]
	var game=ui.game
	game.start(setup[0],races[0],options.level,races.slice(1),{},colors,{"team":options.mode!=0,"cpu":[2,3] if options.mode==2 else [],"custom":options.custom,"pattern":setup[1],"pace":ui.SPEEDS[options.pace],"spells":options.spells,"unlock":members.map(func(m):return m.level).min()})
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
	inputs()
	ui.work.terrain()

func sync(force:=false):
	if not host or phase not in ["count","battle"] or (not force and (wait_left>0 or clock-timer<INTERVAL-0.00001)): return
	timer=clock
	var full=force or clock-stream.checkpoint>=1.0
	if full: stream.checkpoint=clock
	var s=ui.game
	if s.result:
		for i in members.size():
			members[i].played+=1
			if i in s.winners: members[i].wins+=1
		s.result="Победа" if ui.me in s.winners else "Поражение"
		broadcast("scores",members)
	var data=stream.encode(ui,full)
	broadcast("frame",[round_id,data[0]])
	if not full and s.squads: broadcast("move",[round_id,data[1]])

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

	udp.close()
	found.clear()
	messages.clear()
	setup_data=[]
	missing.clear()
	wait_left=0
	reconnecting=false
	leader=0
	inputs()

func action(key:String):
	status=""
	if key.begins_with("lan_found_"):
		start(key.trim_prefix("lan_found_"),false)
		return
	if key.begins_with("lan_kick_") and host:
		peer.disconnect_peer(members[int(key.right(1))].id)
		return
	match key:
		"lan_manual": advanced=not advanced
		"lan_ip":
			if addresses: index=(index+1)%addresses.size()
		"lan_host":
			if addresses: start(addresses[index],true)
			else: status="Включите Radmin VPN и откройте меню заново"
		"lan_join": start(field.text.strip_edges(),false)
		"lan_ready": post(1,"ready",not members[ui.me].ready)
		"lan_start":
			if can_start(): launch()
			else: status="Проверьте число участников и готовность гостей"
		"lan_exit": stop()
		"lan_confirm":
			ui.cancel()
			quitting=not quitting
		"lan_again","lan_back":
			var choice=key.trim_prefix("lan_")
			if host: vote(ui.me,choice)
			else: post(1,"vote",choice)
		"lan_race","lan_color":
			if host: look(ui.me,key.trim_prefix("lan_"))
			else: post(1,"look",key.trim_prefix("lan_"))
		_:
			if not host or phase!="lobby": return
			match key:
				"lan_speed": options.pace=(options.pace+1)%4
				"lan_spells": options.spells=not options.spells
				"lan_mode": options.mode=(options.mode+1)%(3 if members.size()<=2 else 2)
				"lan_level": options.level=(options.level+1)%5
				"lan_map":
					var ids=[""]+ui.Maps.ACTIVE
					options.map=ids[(ids.find(options.map)+1)%ids.size()]
					options.custom={}
				"lan_pattern":
					options.pattern=(options.pattern+2)%(ui.Session.Patterns.NAMES.size()+1)-1
					options.custom={}
				"lan_custom":
					if ui.work.saved:
						options.custom=ui.work.next_map(options.custom)
						options.map=options.custom.map
						options.pattern=-1
					else: status="Сначала сохраните карту в редакторе"
			for m in members: m.ready=m.id==1
			broadcast_lobby()
	inputs()

func draw_room():
	ui.panel(Rect2(113,44,1054,632))
	ui.say("ИГРА С ДРУЗЬЯМИ",640,87,30,ui.GOLD)
	if phase=="off":
		ui.say("Одна сеть Radmin VPN   •   Автоматический поиск комнат",640,137,19,ui.MINT)
		ui.say("Создание комнаты",331,184,20)
		ui.button("lan_host","Создать комнату",171,332,320,49,true)
		ui.say("Пароль также используется для входа",330,408,15,ui.MUTED)
		ui.say("Доступные комнаты",825,184,20)
		if not found: ui.say("Поиск комнат…",825,280,19,ui.MUTED)
		var y=212
		for ip in found.keys().slice(0,4):
			var a=found[ip]
			ui.button("lan_found_"+ip,"%s   %d/4%s"%[a[0],a[1],"  •  пароль" if a[2] else ""],554,y,558,42)
			y+=51
		ui.button("lan_manual","Ручное подключение",171,456,320,42,advanced)
		if advanced:
			ui.button("lan_ip",addresses[index] if addresses else "Нет адреса",171,509,320,38)
			ui.button("lan_join","Войти",916,456,160,42)
	elif phase=="joining": ui.say("Подключение…",640,320,24)
	else:
		ui.say(options.title,640,127,22,ui.MINT)
		for i in members.size():
			var m=members[i]
			var y=166+i*43
			ui.say(m.name+(" • вы" if i==ui.me else ""),284,y,17,ui.PALETTE[m.color])
			ui.say(ui.game.rules.factions[m.race].name,504,y,17)
			ui.say(("Отряд %d"%(1+i/2)) if options.mode else "Сам за себя",663,y,16,ui.MUTED)
			ui.say("Ведущий" if i==leader else ("Готов" if m.ready else "Ожидание"),816,y,16,ui.GOLD)
			ui.say("%d мс"%m.ms,939,y,15)
			if host and i!=leader: ui.button("lan_kick_"+str(i),"Убрать",1000,y-17,105,34)
		var row=[["mode",["Каждый за себя","Два на два","Вдвоём с ИИ"][options.mode]],["speed","× "+str(ui.SPEEDS[options.pace]).replace(".",",")],["spells","Допы "+ui.toggle(options.spells)],["race","Фракция"],["color","Цвет"],["level",ui.LEVELS[options.level] if options.mode==2 else "Без ботов"]]
		for i in row.size():
			var x=159+i*162
			if host or i in [3,4]: ui.button("lan_"+row[i][0],row[i][1],x,321,157,39)
			else: ui.say(row[i][1],x+78,341,16)
		var labels=[options.custom.get("name",ui.cities.get(options.map,"Случайная карта")),("Своя схема" if options.custom else ("Случайная схема" if options.pattern<0 else ui.Session.Patterns.NAMES[options.pattern])),"Мои карты"]
		for i in 3:
			if host: ui.button(["lan_map","lan_pattern","lan_custom"][i],labels[i],160+i*275,372,268,42)
			elif i<2: ui.say(labels[i],294+i*275,393,17)
		if options.map:
			ui.art(ui.backgrounds[options.map],Vector2(1055,407),79,false,1,140)
			if options.custom:
				for b in options.custom.sites:
					var tex="res://realtime/houses/%d_3_0.png"%b[2]
					ui.art(tex,Vector2(985+b[0]*140.0/1280,365+b[1]*79.0/720),10)
		for i in messages.size(): ui.say(messages[i],595,453+i*27,16,ui.MINT)
		ui.button("lan_start" if host else "lan_ready","В бой" if host else ("Отменить готовность" if members[ui.me].ready else "Готов"),663,598,368,49,can_start() if host else members[ui.me].ready)
	if status: ui.say(status,640,569,17,ui.GOLD)
	ui.button("lan_exit","Выйти из комнаты" if phase=="lobby" else "Назад",249 if phase=="lobby" else 456,598,368,49)
