extends RefCounted

const CENTER = Vector2(640,350)
const POWER = [10,15,20,7,27,8]
const NAMES = ["Малый дом","Большой дом","Многоэтажка","Электрическая ратуша","Каменная ратуша","Руины"]
var items := []
var serial := 3

func place(p: Vector2, kind: int, owner := 4):
	var id := "start_%d"%owner if owner!=4 else "site_%d"%serial
	if owner==4:
		serial+=1
	items.append({"pos":CENTER+p,"sprite":kind,"power":POWER[kind],"owner":owner,"id":id,"name":NAMES[kind]})

# У старых карт сохраняем порядок и координаты объектов для загрузки сохранений.
func build(city: Dictionary, count: int) -> Array:
	# Формат строки — x, y, тип. Первые count строк задают старты.
	if city.has("layouts"):
		var rows: Array=city.layouts[str(count)]
		for i in rows.size():
			var row: Array=rows[i]
			place(Vector2(row[0],row[1])-CENTER,int(row[2]),i if i<count else 4)
		return items
	var f: Array = city.get("formation",[465,185,173,39,5,5])
	var variant := int(f[4])
	var tower := 3+variant%2
	if count==3:
		for i in 3:
			var angle := deg_to_rad(-90.0+i*120)
			var start := Vector2([227,226,226,227,226,224][variant],0).rotated(angle)
			place(start,0,i)
			var flank: Vector2 = Vector2(0,[156,154,156,154,152,154][variant]).rotated(angle)*signf(f[5]+0.5)
			place(start+flank,0 if variant%2==0 else 1)
			place(start-flank,5)
			place(Vector2(-140,0).rotated(angle),tower)
		place(Vector2.ZERO,7-tower)
	else:
		var signs := [Vector2(1,1),Vector2(-1,-1),Vector2(-1,1),Vector2(1,-1)]
		for i in 4:
			var flip: Vector2 = signs[i]
			if i<count:
				place(Vector2(f[0],f[1])*flip,0,i)
			else:
				place(Vector2(f[0],f[1])*flip,2)
			place(Vector2(f[0]-f[2],f[1]-f[3])*flip,0 if variant%2==0 else 1)
			place(Vector2(133+variant*6,154+variant*7)*flip,5)
		for sign_x in [-1,1]:
			place(Vector2(sign_x*(475-variant*12),0),1 if variant%2==0 else 0)
			place(Vector2(sign_x*(230-variant*8),0),tower)
		place(Vector2.ZERO,7-tower)
	return items
