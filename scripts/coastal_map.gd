extends Node2D

const SIZE := Vector2(1200, 432)
const STOPS := [216.0, 584.0, 972.0]
const BASE_TRACK := [[-24, 306], [106, 283], [216, 278], [334, 279], [434, 272],
	[505, 260], [584, 257], [704, 256], [819, 244], [882, 226], [972, 220], [1088, 220], [1230, 207]]
const INK := Color("#2a3936")
const TRACK := Color("#4c534a")
const CREAM := Color("#f2db9b")
const SEA := Color("#467c7c")
const SHRUBS := [Color("#608064"), Color("#7d9567"), Color("#94a46a"), Color("#507664")]
const ROOFS := [Color("#507476"), Color("#c18360"), Color("#d5ab70"), Color("#6b7e77"), Color("#725e5b")]
const WALLS := [Color("#ede0b4"), Color("#dacda5"), Color("#eac991"), Color("#e7e0c1")]
const ROAD := Color("#b6ae87")

var detail: Array[int] = [0, 0, 0]
var connected := false
var season := 0
var cutout := false
var night_sky := false
var random := RandomNumberGenerator.new()

func configure(levels: Array[int], extension: bool, new_season: int, dark_sky: bool) -> bool:
	if detail == levels and connected == extension and season == new_season and night_sky == dark_sky:
		return false
	detail = levels.duplicate()
	connected = extension
	season = new_season
	night_sky = dark_sky
	queue_redraw()
	return true

func track_points() -> Array:
	return BASE_TRACK

func stop_positions() -> Array:
	return STOPS

func track_y(x: float) -> float:
	var points := track_points()
	for index in range(1, points.size()):
		var start: Array = points[index - 1]
		var finish: Array = points[index]
		if x <= finish[0]:
			return lerpf(start[1], finish[1], smoothstep(0, 1, inverse_lerp(start[0], finish[0], x)))
	return points[-1][1]

func train_x(progress: float) -> float:
	var start := clampi(floori(progress), 0, 1)
	var stops := stop_positions()
	return lerpf(stops[start], stops[start + 1], clampf(progress - start, 0.0, 1.0))

func _draw() -> void:
	random.seed = 59441
	if not cutout:
		_sky()
	_land()
	_water()
	_roads()
	_town()
	_rail()
	_station(Vector2(STOPS[0], track_y(STOPS[0])), Color("#b96348"), 1.0, true, detail[0])
	_station(Vector2(STOPS[1], track_y(STOPS[1])), Color("#4b7e77"), 1.10, true, detail[1])
	_station(Vector2(STOPS[2], track_y(STOPS[2])), Color("#9f7653"), 0.92, connected, detail[2])
	_coast_details()

func polygon(points: Array, color: Color) -> void:
	var vertices := PackedVector2Array()
	for point in points:
		vertices.append(Vector2(point[0], point[1]))
	draw_colored_polygon(vertices, color)

func path(points: Array, color: Color, width: float) -> void:
	var vertices := PackedVector2Array()
	for point in points:
		vertices.append(Vector2(point[0], point[1]))
	draw_polyline(vertices, color, width, true)

func oval(x: float, y: float, radius: float, height: float, color: Color) -> void:
	draw_set_transform(Vector2(x, y), 0, Vector2(1.0, height / radius))
	draw_circle(Vector2.ZERO, radius, color, true, -1, true)
	draw_set_transform(Vector2.ZERO)

func _sky() -> void:
	var zenith := Color("#7facac")
	var horizon := Color("#e6d8a9")
	for i in 75:
		draw_rect(Rect2(0, i * 3, SIZE.x, 3), zenith.lerp(horizon, i / 74.0))
	if night_sky:
		for point in [Vector2(72,61),Vector2(227,53),Vector2(334,36),Vector2(464,59),
			Vector2(639,40),Vector2(705,71),Vector2(826,52),Vector2(913,29),Vector2(1159,62)]:
			draw_circle(point,1.35,Color("#f3edce"),true,-1,true)
		draw_circle(Vector2(1045,77),23,Color("#f7ebc3"),true,-1,true)
		draw_circle(Vector2(1054,68),20,zenith.lerp(horizon,0.31),true,-1,true)
	else:
		draw_circle(Vector2(1045,77),46,Color(1.0,0.90,0.67,0.17),true,-1,true)
		draw_circle(Vector2(1045,77),31,Color("#ffe4a2"),true,-1,true)
	var white := Color("#e9e2c2")
	_cloud(Vector2(149, 58), 0.9, white)
	_cloud(Vector2(352, 82), 0.72, white.lightened(0.1))
	_cloud(Vector2(747, 40), 0.65, white)
	_cloud(Vector2(1122, 57), 0.53, white)
	polygon([[0,139],[65,130],[101,135],[173,126],[254,141],[332,123],[382,109],[425,119],
		[486,111],[530,74],[555,62],[584,66],[623,109],[677,132],[738,141],[817,126],
		[868,112],[942,135],[1005,131],[1082,115],[1200,135],[1200,221],[0,221]], Color("#7d9a93"))
	polygon([[486,111],[530,74],[555,62],[584,66],[615,100],[597,94],[586,104],[573,84],[561,96],[551,91],[538,101],[541,84],[518,99]], Color("#eddfb9"))
	polygon([[0,153],[65,132],[111,139],[179,162],[253,158],[302,146],[375,168],[477,154],
		[521,165],[604,146],[653,148],[718,137],[772,155],[858,143],[900,131],
		[951,129],[1003,151],[1095,129],[1154,135],[1200,155],[1200,234],[0,234]], Color("#6c8b7c"))
	polygon([[0,176],[77,165],[126,183],[185,168],[273,176],[326,160],[410,178],[488,173],
		[590,180],[708,154],[778,159],[836,152],[893,162],[943,141],[1009,153],[1088,149],
		[1168,160],[1200,152],[1200,252],[0,252]], Color("#597e6c"))

func _cloud(p: Vector2, zoom: float, color: Color) -> void:
	oval(p.x, p.y + 5 * zoom, 48 * zoom, 5.6 * zoom, color)
	oval(p.x - 15 * zoom, p.y, 29 * zoom, 7.0 * zoom, color)
	oval(p.x + 8 * zoom, p.y - 4 * zoom, 20 * zoom, 9.0 * zoom, color)
	oval(p.x + 19 * zoom, p.y + 12 * zoom, 28 * zoom, 2.0 * zoom, Color(color, 0.52))

func _land() -> void:
	polygon([[0,190],[133,184],[257,193],[321,182],[378,191],[481,175],[582,187],[669,184],
		[784,174],[908,160],[992,159],[1075,157],[1200,179],[1200,432],[0,432]], Color("#8fa576"))
	polygon([[0,201],[155,208],[259,202],[361,207],[430,191],[477,195],[579,207],[694,204],
		[786,188],[929,178],[1018,169],[1200,188],[1200,432],[0,432]], Color("#9caf78"))
	polygon([[0,319],[194,307],[334,321],[460,310],[594,320],[683,305],[827,309],[976,286],[1200,297],[1200,432],[0,432]], Color("#93a472"))
	polygon([[875,198],[1055,178],[1175,193],[1147,205],[939,221]], Color("#adba80"))
	polygon([[827,231],[1092,208],[1200,216],[1200,234],[829,254]], Color("#abb882"))
	polygon([[827,285],[1022,272],[1139,264],[1200,275],[1200,283],[1001,292],[837,303]], Color("#839969"))
	for i in 270:
		var x := random.randf_range(0, 1200)
		var y := random.randf_range(187, 424)
		var green := Color(0.87, 0.83, 0.58, random.randf_range(0.17, 0.42))
		draw_rect(Rect2(x, y, random.randf_range(1, 5), 1), green)
	for i in 8:
		var x := 52.0 + i * 10
		path([[x,237],[x+36,213],[x+82,216]], Color("#a9b57d"), 3)
		path([[x,238],[x+36,214],[x+82,217]], Color("#81966d"), 1)

func _water() -> void:
	var sand := Color("#d0c39b")
	polygon([[0,352],[84,352],[139,361],[222,364],[293,379],[373,380],[456,383],[508,365],
		[568,347],[626,331],[698,305],[731,274],[727,247],[700,223],[716,195],
		[743,181],[769,179],[753,201],[770,225],[796,251],[798,280],[767,313],[719,344],
		[620,373],[574,397],[548,432],[0,432]], sand)
	polygon([[0,359],[86,359],[147,367],[202,370],[302,386],[373,386],[463,391],[516,371],
		[572,355],[630,337],[704,311],[737,276],[735,246],[708,223],[724,197],
		[748,181],[764,180],[748,204],[766,230],[789,253],[790,279],[762,308],[716,338],
		[617,366],[567,393],[538,432],[0,432]], SEA)
	path([[1,366],[89,365],[152,373],[206,376],[301,392],[374,392],[460,397],[519,378],
		[578,362],[633,344],[708,319],[752,276],[745,244],[718,222]], Color("#86a698"), 2)
	for i in 86:
		var x := random.randf_range(0, 548)
		var from_y := 366.0 if x < 155 else (379.0 if x < 300 else (398.0 if x < 478 else 414.0))
		var y := random.randf_range(from_y, 430)
		var ripple := Color(0.72, 0.86, 0.75, random.randf_range(0.14, 0.56))
		draw_line(Vector2(x, y), Vector2(x + random.randf_range(3, 19), y), ripple, 1.1, true)

func _roads() -> void:
	_road([[0,343],[147,332],[280,339],[337,314],[379,281],[417,250],[496,249],[575,221],[676,223]], 15)
	_road([[205,334],[238,317],[292,307],[347,307],[411,321],[483,336],[526,318],[593,300],[680,296]], 12)
	_road([[497,243],[535,276],[567,301],[586,328],[573,345]], 10)
	_road([[796,327],[819,298],[835,264],[854,231],[897,199],[966,196],[1046,177],[1200,196]], 13)
	_road([[827,281],[902,270],[986,265],[1082,245],[1118,222],[1172,214],[1200,217]], 15)
	_road([[985,264],[1024,298],[1082,302],[1200,281]], 11)

func _road(points: Array, width: float) -> void:
	path(points, Color("#829273"), width + 4)
	path(points, ROAD, width)
	path(points, Color("#c3bc95"), 1)

func _town() -> void:
	for i in 45:
		var x := random.randf_range(0, 1200)
		var y := random.randf_range(174, 207)
		if x < 690 or x > 805:
			_tree(Vector2(x, y), random.randf_range(0.30, 0.62), i % 4)
	for i in 15:
		var x := 936.0 + (i % 8) * 34
		var y := 175.0 + floorf(i / 8.0) * 17 + random.randf_range(-7, 6)
		if x < 1200:
			_house(Vector2(x, y), Vector2(random.randf_range(19, 32), 12), random.randf_range(9, 19), i, 0)
	for i in 22:
		var x := 21.0 + i * 31.0
		var y := 239.0 + sin(i * 1.15) * 13 - x * 0.036
		if x < 180 or x > 291 and (x < 550 or x > 640):
			_house(Vector2(x, y), Vector2(random.randf_range(22, 34), random.randf_range(10, 16)),
				random.randf_range(11, 20), i, 0)
	for i in 12:
		var x := 18.0 + i * 32.0
		var y := 326.0 + sin(i * 1.32) * 11
		if i not in [6, 9, 10]:
			_house(Vector2(x, y), Vector2(random.randf_range(26, 38), 15), random.randf_range(12, 24), i + 2, 0)
	for i in 7:
		var x := 396.0 + i * 33.0
		var y := 304.0 + sin(i * 1.55) * 9
		_house(Vector2(x, y), Vector2(random.randf_range(25, 38), 14), random.randf_range(15, 27), i + 9, 1 if i % 4 == 1 else 0)
	for i in 7:
		var x := 841.0 + i * 46
		var y := 281.0 + sin(i * 1.77) * 13
		if i not in [2, 3]:
			_house(Vector2(x, y), Vector2(random.randf_range(27, 38), 15), random.randf_range(14, 28), i, 0)
	for i in 36:
		var x := random.randf_range(0, 1200)
		var y := random.randf_range(279, 383) if x < 700 else random.randf_range(285, 410)
		if (x < 150 and y < 346) or (x > 635 and x < 715 and y < 323) or x > 810 or (x > 260 and x < 530 and y > 348 and y < 378):
			_tree(Vector2(x, y), random.randf_range(0.55, 1.12), i % 4)
	_pagoda(Vector2(1088, 208))
	_tori(Vector2(1061, 228))
	_fields()
	_developments()
	for p in [Vector2(37, 281), Vector2(117, 258), Vector2(158, 251), Vector2(303, 262),
		Vector2(333, 239), Vector2(458, 223), Vector2(534, 223), Vector2(627, 201), Vector2(654, 242),
		Vector2(856, 199), Vector2(1009, 245), Vector2(1139, 237), Vector2(1168, 267)]:
		_tree(p, 0.68, int(p.x) % 4)

func _fields() -> void:
	for i in 4:
		var x := 935.0 + i * 49
		var y := 327.0 + i * 5
		polygon([[x,y],[x+35,y-8],[x+59,y+13],[x+23,y+23]], Color("#748e65"))
		polygon([[x+2,y-1],[x+35,y-9],[x+58,y+11],[x+23,y+20]], Color("#b4b978"))
		for row in 4:
			path([[x+6+row*6,y+row*4], [x+38+row*5,y-7+row*4]], Color("#829b64"), 1)

func _developments() -> void:
	for i in mini(detail[0], 4):
		_house(Vector2(290 + i * 28, 348 - i * 3), Vector2(26, 14), 18 + i * 4, i + 1, 0)
	for i in mini(detail[1], 4):
		_house(Vector2(560 + i * 30, 317 - i * 6), Vector2(33, 16), 21 + i * 7, i + 4, 1)
	for i in mini(detail[2], 4):
		_house(Vector2(1017 + i * 29, 302 - i * 6), Vector2(25, 15), 21 + i * 5, i + 2, 0)

func _tree(p: Vector2, s: float, variant: int) -> void:
	var tint: Color = SHRUBS[variant]
	if season == 0 and variant == 1:
		tint = Color("#cc9b9b")
	elif season == 2 and variant in [0, 1]:
		tint = Color("#c58b54")
	elif season == 3:
		tint = tint.lerp(Color("#dbe5d5"), 0.64)
	oval(p.x + 4*s, p.y, 11*s, 4*s, Color(0.20, 0.27, 0.23, 0.21))
	draw_line(p, p - Vector2(0, 14*s), Color("#685b48"), 2*s)
	draw_circle(p + Vector2(-4,-11)*s, 8*s, tint.darkened(0.15), true, -1, true)
	draw_circle(p + Vector2(4,-13)*s, 8*s, tint, true, -1, true)
	draw_circle(p + Vector2(-2,-18)*s, 7*s, tint.lightened(0.15), true, -1, true)
	draw_circle(p + Vector2(-4,-20)*s, 3.0*s, tint.lightened(0.29), true, -1, true)

func _house(p: Vector2, dimensions: Vector2, h: float, style: int, shop: int) -> void:
	var x := p.x
	var y := p.y
	var w := dimensions.x
	var side := dimensions.y
	var roof: Color = ROOFS[posmod(style, ROOFS.size())]
	var wall: Color = WALLS[posmod(style, WALLS.size())]
	if season == 3:
		roof = roof.lerp(Color("#e5e7da"), 0.55)
	polygon([[x-2,y-2],[x+w+12,y+5],[x+w+side+20,y-side*0.45],[x+side,y-side*0.49]], Color(0.19,0.28,0.22,0.22))
	polygon([[x+w,y],[x+w+side,y-side*.61],[x+w+side,y-h-side*.61],[x+w,y-h]], wall.darkened(0.23))
	draw_rect(Rect2(x,y-h,w,h), wall)
	draw_rect(Rect2(x,y-3,w,3), wall.darkened(0.28))
	var roof_end := y-h-2
	var ridge := roof_end - (9.0 if shop == 0 else 4.0)
	polygon([[x-4,roof_end],[x+w+4,roof_end],[x+w+side+3,roof_end-side*.61],[x+side-4,roof_end-side*.61]], roof)
	polygon([[x-3,roof_end],[x+w+4,roof_end],[x+w+side*.48,ridge-side*.30],[x+side*.5-2,ridge-side*.30]], roof.lightened(.18))
	polygon([[x+w+4,roof_end],[x+w+side+3,roof_end-side*.61],[x+w+side*.48,ridge-side*.30]], roof.darkened(.16))
	path([[x-4,roof_end],[x+w+4,roof_end],[x+w+side+3,roof_end-side*.61]], roof.darkened(.34), 1.8)
	path([[x+side*.5-2,ridge-side*.30],[x+w+side*.48,ridge-side*.30]], roof.lightened(.34), 1)
	var columns := maxi(2, int(w / 10))
	for i in columns:
		var window_x := x + 5 + i * (w-9) / columns
		draw_rect(Rect2(window_x,y-h+4,4,4), Color("#546b65"))
		draw_rect(Rect2(window_x+1,y-h+5,2,2), Color("#b3bd9c"))
		if h > 23:
			draw_rect(Rect2(window_x,y-h+12,4,3), Color("#64766d"))
	draw_rect(Rect2(x+w*.6,y-7,4,7), Color("#726c55"))
	if shop == 1:
		for i in 6:
			draw_rect(Rect2(x+2 + i * (w-4)/6.0, y-9, (w-4)/6.0, 4), roof if i % 2 == 0 else Color("#e9d6a2"))

func _pagoda(p: Vector2) -> void:
	var x := p.x
	var y := p.y
	draw_rect(Rect2(x-18,y-4,36,5), Color("#676e5d"))
	draw_rect(Rect2(x-12,y-44,24,41), Color("#ad7054"))
	for i in 3:
		var width := 20.0 - i*3
		var z := y - 11.0 - i * 13
		polygon([[x-width,z],[x-width+6,z-4],[x-8,z-9],[x+8,z-9],[x+width-6,z-4],[x+width,z]], Color("#466861"))
		path([[x-width,z],[x+width,z]], Color("#304d4c"), 2)
		draw_rect(Rect2(x-3,z+2,6,5), Color("#ead396"))
	draw_line(Vector2(x,y-42), Vector2(x,y-54), Color("#a28a57"), 1.5, true)
	draw_circle(Vector2(x,y-54), 2, CREAM)

func _tori(p: Vector2) -> void:
	var red := Color("#a85643")
	for dx in [-7.0, 7.0]:
		draw_line(p+Vector2(dx,0), p+Vector2(dx*.8,-17), red, 2.5, true)
	path([[p.x-12,p.y-21],[p.x-8,p.y-18],[p.x+8,p.y-18],[p.x+12,p.y-21]], INK, 2.5)
	draw_line(p+Vector2(-9,-13), p+Vector2(9,-13), red, 2)

func _rail() -> void:
	var end := 1187 if connected else 847
	var boundaries := [-14, 1207]
	for i in range(boundaries[0], end + 2, 13):
		var y := track_y(i)
		draw_line(Vector2(i-2,y-6),Vector2(i+2,y+6),Color("#6d604f"), 3, true)
	for y_offset in [-3.0, 3.0]:
		var line_points := PackedVector2Array()
		for x in range(boundaries[0], end + 14, 8):
			line_points.append(Vector2(x,track_y(x) + y_offset))
		draw_polyline(line_points, TRACK, 2.0, true)
		for n in range(line_points.size()):
			line_points[n] -= Vector2(0, 0.7)
		draw_polyline(line_points, Color("#ddd0ae"), 0.8, true)
	if not connected:
		for x in range(end+12, boundaries[1], 13):
			draw_line(Vector2(x,track_y(x)), Vector2(x+5,track_y(x+5)), Color("#6e8063"), 2, true)
	for x in [709, 788]:
		var y := track_y(x)
		draw_rect(Rect2(x-2,y+5,5,15), Color("#6f7767"))
		draw_rect(Rect2(x-3,y+19,7,3), Color("#93937b"))
	var near := PackedVector2Array()
	for x in range(691, 807, 5):
		near.append(Vector2(x, track_y(x)+7))
	draw_polyline(near, INK, 3, true)
	for x in [386, 844]:
		if x == 844 and not connected:
			continue
		var y := track_y(x)
		draw_rect(Rect2(x-9, y-6, 17, 12), Color("#9b9677"))
		draw_line(Vector2(x-3, y-9), Vector2(x-3, y+9), Color("#d9d1a8"), 1)
		draw_line(Vector2(x+2, y-9), Vector2(x+2, y+9), Color("#d9d1a8"), 1)
		draw_line(Vector2(x-9, y+13), Vector2(x-9, y+2), INK, 1.5)
		draw_circle(Vector2(x-9, y+3), 2.2, Color("#bd654b"))

func _station(p: Vector2, tone: Color, s: float, active: bool, expansion: int) -> void:
	var x := p.x
	var y := p.y
	var deck := Color("#ded1a2") if active else Color("#aba786")
	var half := 42.0*s + mini(expansion, 4) * 4
	polygon([[x-half-9,y-8],[x+half,y-8],[x+half+10,y-15],[x-half,y-15]], deck)
	draw_line(Vector2(x-half-9,y-8), Vector2(x+half,y-8), Color("#e8c87f"), 1.5)
	_house(p+Vector2(-22,-20)*s, Vector2(45,17)*s, 22*s, 3, 0)
	polygon([[x-30*s,y-41*s],[x+25*s,y-41*s],[x+35*s,y-48*s],[x-20*s,y-48*s]], tone)
	polygon([[x-31*s,y-40*s],[x+25*s,y-40*s],[x+14*s,y-53*s],[x-16*s,y-53*s]], tone.lightened(0.16))
	draw_rect(Rect2(x-16*s,y-31*s,31*s,5*s), Color("#495951"))
	draw_rect(Rect2(x-13*s,y-29.5*s,25*s,1.8*s), Color("#e9dbab"))
	for dx in [-half+4, half-8]:
		var pos := p + Vector2(dx,-10)
		draw_line(pos,pos+Vector2(0,-13),INK, 1.4)
		draw_circle(pos+Vector2(1,-13),2.1,CREAM)
	if active:
		var awning := Color("#668072")
		draw_rect(Rect2(x-18*s,y-17*s,36*s,2.8*s), awning)
		draw_line(Vector2(x-15*s,y-15*s),Vector2(x-15*s,y-9*s),INK,1.1)
		draw_line(Vector2(x+14*s,y-15*s),Vector2(x+14*s,y-9*s),INK,1.1)

func _coast_details() -> void:
	var pier := Color("#a68d66")
	polygon([[94,360],[109,359],[145,398],[125,400]], pier)
	polygon([[125,400],[145,398],[145,402],[125,404]], pier.darkened(.25))
	for i in 8:
		path([[97+i*4,363+i*4],[109+i*4,363+i*4]], Color("#c5ad7f"), 1)
	polygon([[158,407],[171,403],[206,403],[213,409],[202,415],[169,414]], Color("#ddca94"))
	polygon([[158,408],[211,410],[202,415],[169,414]], Color("#a95743"))
	draw_rect(Rect2(176,399,20,9), Color("#eee2b5"))
	draw_rect(Rect2(180,401,10,3), Color("#476e70"))
	polygon([[57,370],[63,373],[69,368],[67,386],[57,387]], Color("#f1e5bd"))
	draw_rect(Rect2(62,365,1,18), Color("#746a54"))
	polygon([[990,375],[1015,370],[1075,380],[1047,391]], Color("#7b936a"))
	_house(Vector2(1017,379), Vector2(32,15), 18, 4, 0)
