extends "res://realtime/painter.gd"

const EMBER = "res://realtime/art/ember.svg"
const INSECT = "res://realtime/art/locust.svg"

# Only simulation time drives animation. Pausing also freezes every particle.
func sparks(p: Vector2, t: float, color: Color, count: int, spread := 1.0):
	for i in count:
		var angle := -PI*(0.08+0.84*fposmod(i*0.618,1.0))
		var v := Vector2.RIGHT.rotated(angle)*(65+26*(i%4))*spread
		var point := p+v*t+Vector2(0,142*t*t)
		var a := 1.0-smoothstep(0.06,0.68,t)
		stroke(point,point-(v+Vector2(0,284*t)).normalized()*4,Color(color,a),1.6)
		if i%2==0:
			art(EMBER,point,12,false,a*0.8)

func ripple(p: Vector2, size: float, color: Color, fade: float, phase: float):
	var prev := p+Vector2(size,0)
	for i in range(1,41):
		var angle := TAU*i/40
		var point := p+Vector2(cos(angle),0.46*sin(angle))*size
		var a := fade*(0.65+0.32*cos(angle*3-phase))
		stroke(prev,point,Color(color,a*0.33),5)
		stroke(prev,point,Color(color,a),1.6)
		prev=point

func renovation(p: Vector2, size: Vector2, clock: float, ratio: float):
	for i in 4:
		var t := fposmod(clock*1.35+i*0.25,1.0)
		var pos := p+Vector2(sin(i*19.0+clock)*size.x*0.34,-size.y*t*0.85)
		art(EMBER,pos,14+ratio*10,false,sin(t*PI))
		if i==0:
			sparks(pos,t*0.35,GOLD,4,0.48)

func reward(p: Vector2, age: float, team: Color, bonus: int):
	var t := age/0.8
	var rise := 1.0-pow(1.0-t,3)
	var pos := p-Vector2(0,32+rise*55)
	ripple(p,30+rise*43,team,1-t,age*10)
	sparks(p-Vector2(0,40),age,GOLD,13)
	art(EMBER,pos,68,false,0.58*sin(t*PI))
	say("+%d"%bonus if bonus else "Улучшено",pos.x,maxf(17,pos.y),22 if bonus else 15,Color(GOLD,1-smoothstep(0.72,1.0,t)))

func change_owner(p: Vector2, age: float, previous: Color, current: Color):
	var t := age/0.8
	ripple(p,58*(1-t),previous,1-t,age*8)
	ripple(p,77*sqrt(t),current,sin(t*PI),-age*8)
	for n in 6:
		var a := n*TAU/6+age*3
		var pt := p+Vector2(cos(a)*35,sin(a)*13-78*t)
		stroke(pt,pt+Vector2(0,16),Color(current,sin(t*PI)),2.0)

func dissolve(p: Vector2, age: float, team: Color):
	for j in 9:
		var a := age*1.25
		var end := p+Vector2(sin(21*j+age*5)*a*33,-a*(20+j*4))
		stroke(end,end+Vector2(1,4),Color(team,sin(a*PI)),2.1)

func storm(key: String,p: Vector2,r: float,time: float,quality: int):
	var count: int = [12,22,32][quality]
	if key=="acid_rain":
		art("gas",p,r*1.45,false,0.24+0.07*sin(5*time))
		for i in count:
			var t := fposmod(i*0.618+time*(1.9+0.17*(i%4)),1)
			var ground: Vector2 = p+Vector2.RIGHT.rotated(i*2.4)*r*sqrt((i+0.5)/count)
			var v := Vector2(-14,62)
			var drop := ground-v*(1-t)
			stroke(drop,drop-v*0.26,Color("224e26af"),3)
			stroke(drop,drop-v*0.19,Color("bcff5cdf"),1.4)
			if t>0.79:
				stroke(ground-Vector2(4,3),ground,Color("d4ff62"),1.4)
				stroke(ground,ground+Vector2(5,-3),Color("85ed23"),1.4)
	elif key=="locusts":
		for i in count:
			var a: float = i*2.4+time*(1.65+0.21*(i%5))
			var orbit := Vector2(cos(a),sin(a))*r*(0.16+0.74*i/count)
			var wing := sin(time*32+i)*2.4
			art(INSECT,p+orbit+Vector2(0,wing),13+wing,sin(a)>0,0.94,21)

func eruption(p: Vector2, age: float, r: float, quality: int):
	var t := age/0.8
	var alpha := 1.0-smoothstep(0.54,1,t)
	ripple(p,r*sqrt(t),Color("ff7326"),alpha,t*8)
	art(EMBER,p,r*2.4,false,alpha*0.72)
	for i in [3,6,9][quality]:
		var a: float = i*2.4
		var ground: Vector2 = p+Vector2.RIGHT.rotated(a)*r*(0.32+0.06*i)
		var pos := p.lerp(ground,t)-Vector2(0,sin(t*PI)*(49+i*5))
		art("fire",pos,18+16*(1-t),i%2==0,alpha)
		art("boulder",pos,9,false,alpha)
	art("fire",p-Vector2(0,42),70+sin(t*PI)*58,false,alpha)
	sparks(p,age,Color("ffac34"),10,1.7)

func summon(p: Vector2, age: float, color: Color, count: int):
	var t := age/0.8
	var alpha := sin(t*PI)
	ripple(p,60-24*t,color,alpha,t*9)
	for i in 3:
		var a := TAU*i/3+age*4
		art("aura",p+Vector2(cos(a)*32,sin(a)*15-50*t),44,i==2,alpha)
	say("+%d"%count,p.x,maxf(18,p.y-55-43*t),21,Color(MINT,alpha))

func enchant(key: String, p: Vector2, time: float):
	if key=="bloodlust":
		for i in 3:
			var a := time*5+TAU*i/3
			var pos := p+Vector2(cos(a)*27,sin(a)*10)
			stroke(pos,pos+Vector2(-sin(a)*14,cos(a)*5),Color("df174c94"),6)
			stroke(pos,pos+Vector2(-sin(a)*14,cos(a)*5),Color("ff7682"),2)
	elif key=="rage":
		for i in 3:
			var t := fposmod(time*1.25+i/3.0,1.0)
			var peak := p+Vector2(0,-32*t)
			for side in [-1,1]:
				stroke(peak,peak+Vector2(10*side,7),Color(GOLD,sin(PI*t)),2)
