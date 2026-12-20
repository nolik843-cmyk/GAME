extends Node2D
# Capture the same drawing commands for offline previews on headless systems.
var recording := false
var frame := []
var textures := {}
var font := ThemeDB.fallback_font
const GOLD = Color("ffda86")
const MINT = Color("95f7cf")
const INK = Color("0a141eef")
const WHITE = Color("edf7ff")
const MUTED = Color("a3bdc6")

func box(rect: Rect2, color: Color):
	if recording:
		frame.append(["rect",rect.position.x,rect.position.y,rect.size.x,rect.size.y,color.to_html()])
	else:
		draw_rect(rect,color)

func panel(r: Rect2, color := INK, rim := Color("62838c")):
	box(r.grow(2),Color("04090e"))
	box(r,rim)
	box(r.grow(-1),color)
	box(Rect2(r.position+Vector2.ONE,Vector2(r.size.x-2,2)),Color("ffffff1c"))

func say(value, x: float, y: float, size := 18, color := WHITE):
	var s := str(value)
	var p := Vector2(x,y+size*0.35)
	if recording:
		frame.append(["text",p.x,p.y,size,color.to_html(),s])
	else:
		p.x -= font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*0.5
		draw_string_outline(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,4,Color("06111c"))
		draw_string(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func art(key: String, p: Vector2, height: float, flip := false, alpha := 1.0, width := 0.0):
	var path := key if key.contains("://") else "res://realtime/art/"+key+".png"
	if not textures.has(path):
		textures[path] = load(path)
	var t: Texture2D = textures[path]
	var w := width if width else height*t.get_width()/t.get_height()
	var rect := Rect2(p-Vector2(w,height)/2,Vector2(w,height))
	if recording:
		frame.append(["image",rect.position.x,rect.position.y,w,height,path.trim_prefix("res://"),flip,alpha])
	else:
		if flip:
			rect.size.x *= -1
		draw_texture_rect(t,rect,false,Color(1,1,1,alpha))

func stroke(a: Vector2,b: Vector2,c: Color,w: float):
	if recording:
		frame.append(["line",a.x,a.y,b.x,b.y,c.to_html(),w])
	else:
		draw_line(a,b,c,w,true)

func mark(p: Vector2,c: Color):
	for j in 64:
		var a := Vector2.RIGHT.rotated(TAU*j/64)*Vector2(53,23)
		var b := Vector2.RIGHT.rotated(TAU*(j+1)/64)*Vector2(53,23)
		stroke(p+a,p+b,c,3)
		if j%4 == 0:
			stroke(p+a,p+a*1.16,c,2)

func arrow(a: Vector2,b: Vector2,team: Color):
	var d := a.direction_to(b)
	if a.distance_to(b)<73:
		return
	var end := b-d*36
	for w in [7,4]:
		var color := Color("0d2715") if w==7 else team
		stroke(a+d*35,end,color,w)
		for side in [-1,1]:
			stroke(end,end-d.rotated(0.44*side)*16,color,w)

# Материалы и тени сохраняют исходную яркость. Перекрашиваем один раз на сочетание.
func tinted(path: String, team: Color, unit := false) -> String:
	var alias := ("user://mob_" if unit else "user://")+team.to_html(false)+"_"+path.get_file()
	if not textures.has(alias):
		if not textures.has(path):
			textures[path]=load(path)
		var img: Image = textures[path].get_image()
		if img.is_compressed():
			img.decompress()
		var glow := Image.create_empty(img.get_width(),img.get_height(),false,Image.FORMAT_RGBA8) if not unit else null
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x,y)
				if c.a<0.01:
					continue
				var weight := smoothstep(0.06,0.12,c.h)*(1-smoothstep(0.18,0.24,c.h))*smoothstep(0.28,0.65,c.s)*smoothstep(0.31,0.66,c.v)
				if unit:
					weight = maxf(weight,smoothstep(0.06,0.45,c.v)*0.52)
				if weight>0:
					var light := Color.from_hsv(team.h,maxf(0.62,team.s),c.v,c.a)
					if unit:
						light.v=minf(1,light.v*1.35)
					elif weight>0.35:
						glow.set_pixel(x,y,Color(team.lightened(0.35),weight*c.a))
					img.set_pixel(x,y,c.lerp(light,weight))
		if glow:
			glow.resize(maxi(1,img.get_width()/5),maxi(1,img.get_height()/5),Image.INTERPOLATE_LANCZOS)
			glow.resize(img.get_width(),img.get_height(),Image.INTERPOLATE_BILINEAR)
			textures[alias+".glow.png"]=ImageTexture.create_from_image(glow)
		textures[alias]=ImageTexture.create_from_image(img)
	if recording and not unit and not FileAccess.file_exists(alias+".glow.png"):
		textures[alias+".glow.png"].get_image().save_png(alias+".glow.png")
	if recording and not FileAccess.file_exists(alias):
		textures[alias].get_image().save_png(alias)
	return alias

func electric_field(p: Vector2, radius: float, color: Color, time: float):
	var last := p+Vector2(radius,0)
	for i in range(1,65):
		var pt := p+Vector2.RIGHT.rotated(TAU*i/64)*Vector2(radius,radius*0.5)
		var pulse := pow(maxf(0,sin(i*TAU/16-time*3)),6)
		stroke(last,pt,Color(color,0.12),6)
		stroke(last,pt,Color(color,0.48+pulse*0.52),1.2+pulse)
		last=pt

func bolt(a: Vector2,b: Vector2,color: Color,age: float):
	if age>0.34:
		return
	var last := a
	var side := (b-a).normalized().orthogonal()
	for i in range(1,11):
		var pt := a.lerp(b,i/10.0)
		if i<10:
			pt+=side*7*sin(i*17.3+floor(age*25)*7)
		stroke(last,pt,Color(color,0.23),9)
		stroke(last,pt,color,4)
		stroke(last,pt,WHITE,1.3)
		if i in [3,7]:
			var fork := pt+side*(12 if i==3 else -15)
			stroke(pt,fork,Color(color,0.84),2)
			stroke(fork,fork+a.direction_to(b)*9,Color(WHITE,0.74),1)
		last=pt

# Локальные шарниры заданы в долях кадра. Зеркалится весь скелет вместе с позой.
func limb(key: String, region: Rect2, pivot: Vector2, angle: float, base: Transform2D, opacity: float):
	var tex: Texture2D = textures[key]
	var size := tex.get_size()
	var axis := pivot*size
	var transform := base*Transform2D(angle,axis)
	var src := Rect2(region.position*size,region.size*size)
	if recording:
		var offset := transform.translated_local(-axis)
		frame.append(["limb",offset.origin.x,offset.origin.y,offset.x.x,offset.x.y,offset.y.x,offset.y.y,key,opacity,src.position.x,src.position.y,src.size.x,src.size.y,size.x,size.y])
		return
	draw_set_transform_matrix(transform)
	draw_texture_rect_region(tex,Rect2(src.position-axis,src.size),src,Color(1,1,1,opacity))

func gait(key: String, p: Vector2, height: float, left: bool, phase: float, air: bool, race: int, opacity: float):
	var tex: Texture2D = textures[key]
	if not is_inside_tree():
		art(key,p,height,left,opacity)
		return
	var k := height/tex.get_height()
	var pose := Transform2D(0,Vector2(-k if left else k,k),0,p).translated_local(-tex.get_size()*0.5)
	var swing := sin(phase)+0.10*sin(phase*2)
	if air:
		# У крылатого волка оба крыла расположены выше плеч.
		var split := 0.39 if race==0 else 0.34
		var bottom := 0.43 if race==0 else 0.56
		limb(key,Rect2(0,0,split,bottom),Vector2(split,bottom*0.68),swing*0.31,pose,opacity)
		limb(key,Rect2(1-split,0,split,bottom),Vector2(1-split,bottom*0.68),-swing*0.31,pose,opacity)
		limb(key,Rect2(split,0,1-2*split,bottom),Vector2.ZERO,0,pose,opacity)
		limb(key,Rect2(0,bottom,1,1-bottom),Vector2.ZERO,0,pose,opacity)
	else:
		var hip := 0.67
		var cut := 0.54
		limb(key,Rect2(0,hip,cut,1-hip),Vector2(0.43,hip),swing*0.24,pose,opacity)
		limb(key,Rect2(cut,hip,1-cut,1-hip),Vector2(0.62,hip),-swing*0.24,pose,opacity)
		limb(key,Rect2(0,0,0.28,hip),Vector2(0.28,0.40),0.10*sin(phase+0.7),pose,opacity)
		limb(key,Rect2(0.28,0,0.72,hip),Vector2.ZERO,0,pose,opacity)
	if not recording:
		draw_set_transform_matrix(Transform2D.IDENTITY)
