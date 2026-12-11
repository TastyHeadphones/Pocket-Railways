extends Node2D

const Valley := preload("res://scripts/valley_service.gd")
const Map := preload("res://scripts/coastal_map.gd")
const LIVERIES := [Color("#cf7357"), Color("#68a39a"), Color("#e2b96e")]
const PEOPLE := [Color("#564843"), Color("#cd805e"), Color("#507772"), Color("#c1a35e")]

var model: RefCounted
var landscape: Map
var show_atmosphere := true
var visual_time := 0.0
var night := 0.0
var rain := false

func _draw() -> void:
	if model == null:
		return
	var time := visual_time if show_atmosphere else 0.0
	if show_atmosphere:
		if model is Valley:
			_spring_steam(time)
		else:
			_coastal_ripples(time)
		_birds(time)
	for station_index in model.unlocked:
		var stop: float = landscape.stop_positions()[station_index]
		var count := mini(11, ceili(model.queues[station_index] / 3.8))
		for i in count:
			var p := Vector2(stop - 39 + i * 6.6 + sin(time * 1.3 + i * 1.7) * 1.5, landscape.track_y(stop) - 11 - i % 3 * 1.5)
			_person(p, i)
	_draw_train()
	if show_atmosphere:
		if night > 0.05:
			_lighting()
		if rain:
			_rain()

func _coastal_ripples(time: float) -> void:
	for i in 22:
		var x := fposmod(i*42.3 + time * (2.2 + i % 3), 460.0)
		var y := 371.0 + maxf(0.0, x-116.0)*0.072 + i%4*7
		var opacity := (sin(time*1.5+i)+1.0) * 0.19
		draw_line(Vector2(x,y),Vector2(x+4+i%5,y),Color(0.77,0.88,0.75,opacity),1.2,true)

func _spring_steam(time: float) -> void:
	for i in 5:
		var phase := fposmod(time*0.32+i*0.23,1.0)
		var pos := Vector2(1043.0+i*12+sin(time+i)*3,309-phase*19)
		draw_arc(pos,2.5+3*phase,0.3,2.5,7,Color(0.97,0.95,0.85,sin(phase*PI)*0.54),1.5,true)

func _person(p: Vector2, index: int) -> void:
	draw_line(p, p + Vector2(-0.7, -3.0), Color("#514439"), 0.9)
	draw_line(p + Vector2(1.3,0), p + Vector2(0.7,-3), Color("#514439"), 0.9)
	draw_rect(Rect2(p+Vector2(-1.4,-5.0),Vector2(3.0,3.3)), PEOPLE[index%PEOPLE.size()])
	draw_circle(p+Vector2(0,-6.3),1.25,Color("#dfb18a"),true,-1,true)

func _birds(time: float) -> void:
	for i in 5:
		var x := fposmod(216 + time * 10.0 + i * 12.8, 1230.0) - 10
		var y := 109 + sin(time*0.35+i*0.63) * 11 + i*2.7
		var beat := sin(time*8 + i*0.4) * 1.4
		draw_polyline(PackedVector2Array([Vector2(x-3,y-1-beat),Vector2(x,y),Vector2(x+3,y-1-beat)]),Color("#5a7874"),1.0,true)

func _draw_train() -> void:
	var engine_x := landscape.train_x(model.world_position())
	var active_direction: int = model.direction
	if not model.moving:
		if model.station == 0:
			active_direction = 1
		elif model.station == model.unlocked - 1:
			active_direction = -1
	var cars := mini(4, 2 + int((model.fleet - 1) / 2.0))
	if model is Valley:
		cars = 3 if model.observation_running else 1
	for i in range(cars-1, -1, -1):
		var x := engine_x - active_direction * (i * 34 - (cars - 1) * 17)
		var y := landscape.track_y(x)
		var tilt := (landscape.track_y(x + 9) - landscape.track_y(x - 9)) / 18.0
		draw_set_transform(Vector2(x,y), atan(tilt))
		if model is Valley:
			_valley_car(i == 0, active_direction, model.observation_running)
		else:
			_car(i == 0, active_direction, LIVERIES[model.livery])
	draw_set_transform(Vector2.ZERO)

func _car(front: bool, direction: int, livery: Color) -> void:
	draw_line(Vector2(-15,4),Vector2(17,4),Color(0.15,0.19,0.18,0.34),3,true)
	draw_rect(Rect2(-16,0,32,2.7),Color("#3e4b47"))
	draw_circle(Vector2(-10,2),2.2,Color("#35423f"))
	draw_circle(Vector2(10,2),2.2,Color("#35423f"))
	draw_rect(Rect2(-16,-11,32,12),Color("#e8d9ac"))
	draw_colored_polygon(PackedVector2Array([Vector2(-16,-11),Vector2(-13,-15),Vector2(13,-15),Vector2(16,-11)]),Color("#ede6c5"))
	draw_line(Vector2(-12,-14.5),Vector2(11,-14.5),Color("#fcf0d0"),1.1,true)
	draw_rect(Rect2(-16,-5,32,3.4),livery)
	draw_rect(Rect2(-17,-1,34,1.6),livery.darkened(0.42))
	for i in 5:
		draw_rect(Rect2(-13+i*5.4,-10,4.0,4.0),Color("#476665"))
		draw_line(Vector2(-12+i*5.4,-9.5),Vector2(-10+i*5.4,-9.5),Color("#839b90"),1.0)
	draw_rect(Rect2(-5,-15.5,10,1.3),Color("#939981"))
	if front:
		draw_rect(Rect2(13*direction-1.5,-9.0,3,4.0),Color("#395656"))
		draw_circle(Vector2(15*direction,-4.2),1.5,Color("#fff2ad"),true,-1,true)
		if night > 0.05:
			draw_colored_polygon(PackedVector2Array([Vector2(14*direction,-4),Vector2(33*direction,-8),Vector2(33*direction,3)]),Color(0.96,0.86,0.51,night*0.20))

func _lighting() -> void:
	for s in model.unlocked:
		var x: float = landscape.stop_positions()[s]
		var y := landscape.track_y(x)
		for offset in [-37.0, 36.0]:
			var p := Vector2(x+offset,y-23)
			draw_circle(p,8.0,Color(0.98,0.76,0.41,night*0.15),true,-1,true)
			draw_circle(p,3.0,Color(1.0,0.81,0.45,night*0.38),true,-1,true)
		draw_rect(Rect2(x-12,y-30,24,3),Color(1.0,0.83,0.54,night*0.75))

func _rain() -> void:
	for i in 60:
		var x := fposmod(i*93.53 + visual_time*68, Map.SIZE.x)
		var y := fposmod(i*54.07 + visual_time*240, Map.SIZE.y)
		draw_line(Vector2(x,y),Vector2(x-3,y-9-i%4),Color(0.90,0.96,0.90,0.23),1.0,true)

func _valley_car(front: bool, direction: int, panorama: bool) -> void:
	var paint: Color = LIVERIES[model.livery]
	if model.livery == 0:
		paint = Color("#405c7c") if panorama else Color("#bd873c")
	for wheel in [-10,10]:
		draw_circle(Vector2(wheel,2),2.6,Color("#364441"),true,-1,true)
	draw_rect(Rect2(-16,-2,32,4),Color("#515750"))
	var shell := PackedVector2Array([Vector2(-16,0),Vector2(-17,-8),Vector2(-13,-14),
		Vector2(11,-14),Vector2(17,-9),Vector2(16,0)])
	draw_colored_polygon(shell,paint)
	draw_rect(Rect2(-12,-15,23,2),Color("#cfccb3"))
	if panorama:
		draw_colored_polygon(PackedVector2Array([Vector2(-14,-8),Vector2(-11,-12),Vector2(10,-12),Vector2(15,-8),Vector2(14,-5),Vector2(-14,-5)]),Color("#b4d0c9"))
		for x in [-7,1,9]:
			draw_line(Vector2(x,-12),Vector2(x+1,-5),paint,1.6,true)
		draw_line(Vector2(-15,-3),Vector2(15,-3),Color("#e8be7a"),1.5)
	else:
		for i in 4:
			draw_rect(Rect2(-13+i*7,-11,5,6),Color("#436669"))
		draw_rect(Rect2(-5,-17,8,2),Color("#535c54"))
		draw_rect(Rect2(-15,-3,30,2),Color("#f4dab0"))
	if front:
		draw_circle(Vector2(15*direction,-3),1.6,Color("#fff3b6"),true,-1,true)
