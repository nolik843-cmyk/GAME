extends SceneTree
func _initialize():
	var s=load("res://realtime/session.gd").new()
	var total=0
	var bad=0
	var few=100
	var count=0
	var minb=100
	var unique={}
	for id in s.Maps.available():
		for n in range(2,5):
			for p in 20:
				s.start(id,0,2,[1,2,1].slice(0,n-1),{},[0,1,2,3],{"pattern":p})
				var towers=0
				total+=1
				unique[str(s.buildings.map(func(b):return b.pos))]=1
				minb=mini(minb,s.buildings.size())
				for b in s.buildings:
					var v=false
					for q in s.buildings:
						if b.id==q.id:continue
						if absf(b.pos.x-q.pos.x)<120 and absf(b.pos.y-q.pos.y)<145:bad+=1
						if s.kind(q) not in [3,4] and ((q.pos-b.pos)*Vector2(1,2)).length()<=137.5:v=true
					if s.kind(b) in [3,4]:
						towers+=1
						count+=1
						if not v:bad+=1
				few=mini(few,towers)
	assert(total==960 and unique.size()==960 and bad==0)
	print([total,bad,few,count,minb,unique.size()])
	quit()
