extends "res://scripts/coastal_map.gd"

const VALLEY_STOPS := [185.0, 550.0, 998.0]
const VALLEY_TRACK := [[-20,320],[100,304],[185,302],[284,303],[368,288],[445,267],
	[550,257],[644,257],[741,264],[813,259],[910,241],[998,234],[1110,234],[1220,243]]

func stop_positions() -> Array:
	return VALLEY_STOPS

func track_points() -> Array:
	return VALLEY_TRACK

func _draw() -> void:
	random.seed = 82643
	if not cutout:
		_valley_sky()
	_ridge(165,28,0.9,Color("#847f80"))
	_ridge(187,21,2.0,Color("#777f70"))
	_ridge(215,22,3.1,Color("#858d68"))
	polygon([[0,249],[191,231],[353,242],[482,213],[640,224],[800,240],
		[970,205],[1100,198],[1200,218],[1200,432],[0,432]],Color("#bcaf82"))
	_river()
	_tea_rows(Vector2(318,226),125,6)
	_tea_rows(Vector2(360,315),149,9)
	_tea_rows(Vector2(462,350),169,9)
	_tea_rows(Vector2(888,274),128,7)
	_forest()
	_road([[0,350],[98,333],[177,340],[237,323],[306,296],[381,270],[486,244],[557,221]],10)
	_road([[799,294],[881,304],[972,292],[1019,271],[1089,262],[1200,280]],9)
	_workshops()
	_tea_hamlet()
	_bathhouse()
	_viaduct()
	_rail()
	for i in 3:
		var x: float = VALLEY_STOPS[i]
		var tone: Color = [Color("#a85f42"),Color("#748251"),Color("#7d6675")][i]
		_station(Vector2(x,track_y(x)),tone,1.0,i < 2 or connected,detail[i])
	for i in 3:
		for level in mini(4,detail[i]):
			var x: float = VALLEY_STOPS[i] - 80 + level * 29
			_house(Vector2(x,track_y(x)+40+level*3),Vector2(21,12),13+level*3,level+i,1)
	_foreground_gardens()
	for i in 100:
		var x := random.randf_range(0,1200)
		var y := random.randf_range(360,432)
		if x < 360 or x > 780:
			draw_line(Vector2(x,y),Vector2(x+3,y-2),Color("#98936f"),1,true)
	for i in 18:
		var x := 18.0 + i * 17
		_tree(Vector2(x,396+sin(i*1.3)*18),0.68 + 0.15 * cos(i),i%4)

func _valley_sky() -> void:
	for i in 65:
		draw_rect(Rect2(0,3*i,1200,3),Color("#afa2ac").lerp(Color("#f6d6a5"),i/64.0))
	draw_circle(Vector2(282,73),27,Color("#fff0ca"),true,-1,true)
	if night_sky:
		draw_circle(Vector2(291,67),24,Color("#c8b5a9"),true,-1,true)
	_cloud(Vector2(106,90),0.82,Color("#f0dec0"))
	_cloud(Vector2(842,43),0.76,Color("#f2dfc2"))
	_cloud(Vector2(1044,74),0.52,Color("#edd6bb"))
	_ridge(133,35,0.0,Color("#ad9b96"))

func _ridge(y: float, height: float, phase_offset: float, tone: Color) -> void:
	var points := []
	for i in 41:
		var x := float(i*30)
		var ridge_y := y+height*(sin(i*.48+phase_offset)*.68+cos(i*.24+phase_offset)*.51+sin(i*1.2)*.13)
		points.append([x,ridge_y])
	points.append([1200,432])
	points.append([0,432])
	polygon(points,tone)

func _river() -> void:
	var spine := PackedVector2Array([Vector2(701,187),Vector2(696,208),Vector2(739,239),
		Vector2(754,265),Vector2(718,301),Vector2(669,332),Vector2(649,359),
		Vector2(583,394),Vector2(512,446)])
	for layer in 3:
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		for i in spine.size():
			var tangent := spine[mini(i+1,spine.size()-1)]-spine[maxi(0,i-1)]
			var normal := tangent.orthogonal().normalized()
			var width := lerpf(0.8,29.0,sqrt(float(i)/(spine.size()-1)))
			var half_width: float = width * [1.0,0.88,0.71][layer]
			left.append(spine[i]+normal*half_width)
			right.append(spine[i]-normal*half_width)
		right.reverse()
		left.append_array(right)
		draw_colored_polygon(left,[Color("#938b6f"),Color("#d2c39a"),Color("#6d9291")][layer])
	for i in 42:
		var segment := random.randi_range(1,spine.size()-2)
		var pos := spine[segment].lerp(spine[segment+1],random.randf())
		pos.x += random.randf_range(-8,8)
		draw_line(pos,pos+Vector2(random.randf_range(2,8),0),Color("#bfc6af"),1,true)

func _tea_rows(p: Vector2, width: float, rows: int) -> void:
	var leaf := Color("#778753")
	if season == 2:
		leaf = Color("#a39655")
	elif season == 3:
		leaf = Color("#a9b2a1")
	for i in rows:
		var start := p + Vector2(-3*i,5*i)
		var points := [[start.x,start.y],[start.x+width*0.45,start.y-7],[start.x+width,start.y-4]]
		path(points,leaf.darkened(.18),4.4)
		for pt in points:
			pt[1] -= 1.5
		path(points,leaf.lightened(.18),1.8)

func _forest() -> void:
	for i in 138:
		var x := random.randf_range(0,1200)
		var y := random.randf_range(184,233)
		if x > 660 and x < 770:
			continue
		var h := random.randf_range(9,22)
		var color := Color("#536e65").lerp(Color("#8a9975"),random.randf())
		draw_line(Vector2(x,y),Vector2(x,y-5),Color("#635c4d"),1)
		polygon([[x-h*.30,y-3],[x,y-h],[x+h*.30,y-3]],color)
		polygon([[x,y-h],[x+h*.30,y-3],[x,y-4]],color.darkened(.10))

func _workshops() -> void:
	for i in 6:
		var x := 28.0 + (i%3)*49
		var y := 250.0 + floorf(i/3.0)*32
		_house(Vector2(x,y),Vector2(37,19),22,i+2,1)
	for x in [63.0,126.0]:
		polygon([[x,250],[x+10,250],[x+8,202],[x+3,202]],Color("#935f4c"))
		draw_rect(Rect2(x+2,200,8,3),Color("#604f49"))
		for i in 5:
			draw_line(Vector2(x+2,211+i*7),Vector2(x+8,211+i*7),Color("#bd8e6a"),1)
	for i in 3:
		_house(Vector2(202+i*36,322+i*4),Vector2(27,13),16,i+2,0)
	for i in 8:
		var x := 57.0+i*12
		var y := 297.0+sin(i*PI/7)*4.5
		if i > 0:
			draw_line(Vector2(x-12,297+sin((i-1)*PI/7)*4.5),Vector2(x,y),INK,1)
		draw_rect(Rect2(x-2.5,y+1,5,6),Color("#d68658"))

func _tea_hamlet() -> void:
	for i in 6:
		var x := 467.0 + (i%3)*40
		var y := 210.0 + floorf(i/3.0)*22
		_house(Vector2(x,y),Vector2(28,15),16+i%3*3,i+3,0)
	_house(Vector2(574,291),Vector2(51,22),23,1,1)
	for i in 5:
		draw_rect(Rect2(578+8*i,280,5,5),Color("#7b8a63"))

func _bathhouse() -> void:
	for i in 3:
		var x := 1029.0+i*38
		var y := 217.0-i*5
		_house(Vector2(x,y),Vector2(36,19),26-i*3,4,0)
	oval(1075,314,54,17,Color("#7e8073"))
	oval(1075,311,48,14,Color("#9cb5a3"))
	for i in 8:
		var angle := TAU*i/8
		oval(1075+cos(angle)*50,313+sin(angle)*15,6.0,3.5,Color("#a09b8c"))
	_house(Vector2(1107,296),Vector2(32,13),15,0,0)

func _viaduct() -> void:
	for i in 4:
		var x := 685.0+i*32
		var y := track_y(x)+5
		polygon([[x-3,y],[x+4,y],[x+7,y+26],[x-6,y+26]],Color("#786f63"))
		draw_rect(Rect2(x-8,y+24,16,3),Color("#9b8d77"))
	for x in range(667,803,4):
		draw_rect(Rect2(x,track_y(x)+4,5,5),Color("#9d8773"))

func _foreground_gardens() -> void:
	_road([[831,398],[873,367],[929,349],[971,334],[1021,327],[1059,314]],6)
	polygon([[686,427],[752,390],[805,371],[843,360],[876,360],[846,376],[792,389],[730,423]],
		Color("#a29e77"))
	polygon([[817,360],[858,346],[931,333],[949,334],[915,342],[865,350],[839,365]],
		Color("#a4a07a"))
	for i in 7:
		_tree(Vector2(777+i*15,386-i*4+sin(i)*3),0.58+(i%3)*0.08,i%4)
	_house(Vector2(902,364),Vector2(47,21),20,3,0)
	draw_rect(Rect2(904,356,43,3),Color("#696c57"))
	for i in 5:
		draw_line(Vector2(906+i*9,358),Vector2(906+i*9,364),Color("#776e56"),1.5)
	for i in 4:
		var p := Vector2(1008+i*34,371+i*4)
		path([[p.x,p.y],[p.x+10,p.y-6],[p.x+28,p.y-5]],Color("#9a956e"),8)
		for tuft in 4:
			draw_circle(p+Vector2(4+tuft*6,-2-tuft%2*2),3.6,Color("#899662"),true,-1,true)
	for i in 6:
		var pos := Vector2(1121+i*16,356+sin(i*0.7)*5)
		_tree(pos,0.76+i%2*0.2,i%4)
	for i in 4:
		var post := Vector2(987+i*22,340-i*4)
		draw_line(post,post-Vector2(0,8),Color("#76634f"),1.5,true)
		draw_rect(Rect2(post.x-2,post.y-10,4,4),Color("#efd294"))
