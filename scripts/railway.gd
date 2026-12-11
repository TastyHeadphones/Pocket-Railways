extends Control

const Company := preload("res://scripts/railway_company.gd")
const Valley := preload("res://scripts/valley_service.gd")
const ValleyMap := preload("res://scripts/valley_map.gd")
const Model := preload("res://scripts/railway_model.gd")
const Save := preload("res://scripts/railway_save.gd")
const Locale := preload("res://scripts/railway_locale.gd")
const Coast := preload("res://scripts/coastal_map.gd")
const Motion := preload("res://scripts/railway_motion.gd")
const RailAudio := preload("res://scripts/railway_audio.gd")
const BASE_FONT := preload("res://assets/fonts/Manrope-Medium.ttf")
const DISPLAY_FONT := preload("res://assets/fonts/Manrope-ExtraBold.ttf")

const DARK := Color("#101b20")
const PANEL := Color("#17262b")
const BORDER := Color("#304349")
const TEXT := Color("#f6e8c9")
const MUTED := Color("#a8b8af")
const MINT := Color("#bfe2ad")
const CORAL := Color("#f0a887")
const SCALE_WIDTHS := [0.58, 0.76, 0.92]
const SEASONS := ["SPRING", "SUMMER", "AUTUMN", "WINTER"]
const TAB_KEYS := ["STATIONS", "FLEET", "EXPANSION"]

var company := Company.new()
var model: Model:
	get: return company.active_line()
var catalog := Locale.new()
var settings := {
	"locale": "", "sound": false, "reduced": false, "desktop": false,
	"top": true, "pass": true, "edge": 1, "screen": -1, "width": 1,
	"normal_x": -100000, "normal_y": -100000, "normal_w": 1280, "normal_h": 720,
}
var regular: FontVariation
var bold: FontVariation
var stage: Control
var board: Control
var world: Control
var map: Node2D
var map_viewport: SubViewport
var map_texture: TextureRect
var motion: Node2D
var audio: Node
var view_is_desktop := false
var selected_station := 0
var tab := 0
var modal := ""
var offline := {}
var save_error := false
var notice := ""
var notice_left := 0.0
var panel_labels: Dictionary = {}
var panel_buttons: Dictionary = {}
var dynamic_labels: Dictionary = {}
var station_buttons: Array[Button] = []
var nav_buttons: Array[Button] = []

var clock_tick := 0
var wall_tick := 0
var next_save := 15.0
var update_time := 0.0
var screen_count := 0
var requested_window := false

func _ready() -> void:
	get_tree().auto_accept_quit = false
	catalog.register()
	var loaded := Save.load_slot()
	var stored_settings: Variant = loaded.get("settings")
	if stored_settings is Dictionary:
		for key in settings:
			var value: Variant = stored_settings.get(key)
			if typeof(value) == typeof(settings[key]):
				settings[key] = value
			elif settings[key] is int and value is float and is_finite(value):
				settings[key] = int(clampf(value, -100000.0, 100000.0))
	settings.width = clampi(settings.width, 0, SCALE_WIDTHS.size()-1)
	settings.edge = clampi(settings.edge, 0, 1)
	if not loaded.is_empty():
		company.decode(loaded.railway)
		var elapsed := Save.elapsed(loaded)
		var old_cash := model.cash
		var old_riders := company.riders()
		company.advance(elapsed)
		if elapsed >= 30:
			offline = {"time": elapsed, "cash": model.cash-old_cash, "riders": company.riders()-old_riders}
			modal = "offline"
		_save(false)
	_set_locale(settings.locale)
	audio = RailAudio.new()
	audio.name = "CoastalAudio"
	add_child(audio)
	audio.set_enabled(settings.sound)
	OS.low_processor_usage_mode = true
	OS.low_processor_usage_mode_sleep_usec = 19000
	clock_tick = Time.get_ticks_msec()
	wall_tick = int(Time.get_unix_time_from_system())
	screen_count = DisplayServer.get_screen_count()
	get_window().size_changed.connect(_fit_stage)
	_build()
	_apply_window.call_deferred()

func _process(delta: float) -> void:
	var tick := Time.get_ticks_msec()
	var wall := int(Time.get_unix_time_from_system())
	var elapsed := float(tick - clock_tick) / 1000.0
	if wall - wall_tick > 2:
		elapsed = maxf(elapsed, wall - wall_tick)
	clock_tick = tick
	wall_tick = wall
	var previous := model.trips
	company.advance(elapsed)
	if model.trips > previous and elapsed < 3:
		audio.arrival()
	notice_left = maxf(0.0, notice_left - delta)
	next_save -= elapsed
	if next_save <= 0.0:
		_save()
		next_save = 15.0
	update_time += delta
	if update_time >= 0.20:
		update_time = 0.0
		if view_is_desktop and DisplayServer.get_screen_count() != screen_count:
			screen_count = DisplayServer.get_screen_count()
			_apply_window()
		_refresh()
	if motion != null:
		var hour := _hour()
		var darkness := 1.0 - smoothstep(0.10, 0.28, sin((hour-5.0) * TAU / 24.0))
		var daytime := Color.WHITE.lerp(Color("#687c9c"), darkness * 0.74)
		var drizzle := _raining()
		map_texture.modulate = daytime.lerp(Color("#a7b9bf"), 0.22 if drizzle else 0.0)
		motion.night = darkness
		motion.rain = drizzle and not settings.reduced
		motion.show_atmosphere = not settings.reduced
		motion.visual_time = float(tick) / 1000.0
		motion.queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save()
		get_tree().quit()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE and not modal.is_empty():
		_close_modal()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_F10 and _supports_desktop():
		_change_window_mode()
		get_viewport().set_input_as_handled()

func _set_locale(preference: String) -> void:
	var resolved := Locale.resolve(preference if not preference.is_empty() else OS.get_locale())
	TranslationServer.set_locale(resolved)
	regular = FontVariation.new()
	regular.base_font = BASE_FONT
	bold = FontVariation.new()
	bold.base_font = DISPLAY_FONT
	var scripts := {
		"ja": preload("res://assets/fonts/PocketNotoJP.otf"),
		"ko": preload("res://assets/fonts/PocketNotoKR.otf"),
		"zh_CN": preload("res://assets/fonts/PocketNotoSC.otf"),
	}
	var supports: Array[Font] = []
	if scripts.has(resolved):
		supports.append(scripts[resolved])
	for locale in scripts:
		if locale != resolved:
			supports.append(scripts[locale])
	regular.fallbacks = supports
	bold.fallbacks = supports

func _build() -> void:
	if is_instance_valid(stage):
		remove_child(stage)
		stage.queue_free()
	dynamic_labels.clear()
	panel_labels.clear()
	panel_buttons.clear()
	station_buttons.clear()
	nav_buttons.clear()
	stage = Control.new()
	stage.name = "RailwayDashboard" if not view_is_desktop else "DesktopRailway"
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	stage.size = _logical_size()
	if not view_is_desktop:
		_box(stage,Rect2(0,0,1280,720),DARK)
		_build_header()
	_build_world()
	if view_is_desktop:
		_build_dock()
	else:
		_build_operations()
	_build_notice()
	if not modal.is_empty():
		_disable_focus(stage)
		_build_modal()
	_fit_stage()
	_refresh()

func _build_header() -> void:
	_logo(Rect2(40,24,44,44))
	_label(stage,tr("TITLE"),Rect2(97,19,430,35),30,TEXT,true)
	_label(stage,tr("DIVISION"),Rect2(99,56,420,14),11,MUTED,true)
	_stat("cash", "TREASURY", 675, 194, MINT)
	_stat("riders", "RIDERS", 877, 120, TEXT)
	_stat("income", "PER_MIN", 1007, 121, TEXT)
	var settings_button := _button(stage,tr("SETTINGS"),Rect2(1133,27,107,38),_open_settings)
	settings_button.name = "SettingsButton"

func _stat(key: String, caption: String, x: float, width: float, color: Color) -> void:
	_box(stage,Rect2(x-12,28,1,34),BORDER)
	_label(stage,tr(caption),Rect2(x,23,width,18),11,MUTED,true)
	dynamic_labels[key] = _label(stage,"",Rect2(x,39,width,28),23,color,true)

func _build_world() -> void:
	var region := Rect2(40,92,1200,432) if not view_is_desktop else Rect2(40,-66,1200,432)
	world = Control.new()
	world.name = "CoastalDiorama"
	world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.position = region.position
	world.size = region.size
	world.clip_contents = true
	stage.add_child(world)
	map_viewport = SubViewport.new()
	map_viewport.name = "SceneryViewport"
	map_viewport.size = Vector2i(Coast.SIZE)
	map_viewport.transparent_bg = true
	map_viewport.disable_3d = true
	map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	world.add_child(map_viewport)
	map = ValleyMap.new() if company.viewing_valley else Coast.new()
	map.name = "Scenery"
	map.cutout = view_is_desktop
	map_viewport.add_child(map)
	map_texture = TextureRect.new()
	map_texture.name = "SceneryTexture"
	map_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_texture.texture = map_viewport.get_texture()
	world.add_child(map_texture)
	motion = Motion.new()
	motion.name = "RailwayAnimation"
	motion.model = model
	motion.landscape = map
	world.add_child(motion)
	if view_is_desktop:
		return
	_chip(world,tr("VALLEY_LINE" if company.viewing_valley else "LINE"),Rect2(18,17,187,28),Color("#233b3a"),TEXT)
	_button(world,tr("TO_COAST" if company.viewing_valley else "TO_VALLEY"),Rect2(214,17,192,28),_switch_route,false,13).name = "SwitchRouteButton"
	dynamic_labels.weather = _chip(world,"",Rect2(933,17,249,28),Color("#233b3a"),TEXT)
	for i in 3:
		var station_index := i
		var x: float = map.stop_positions()[i]
		var y: float = map.track_y(x) - 99
		_box(world,Rect2(x,y+27,1,14),Color("#edd9a6"))
		var marker := _button(world,tr(_station_key(i)),Rect2(x-65,y,130,27),
			func(): _select_station(station_index), false, 12)
		marker.name = _station_key(i).to_pascal_case() + "Marker"
		station_buttons.append(marker)
	_box(world,Rect2(0,431,1200,1),Color("#c2b38b"))

func _build_dock() -> void:
	var y := 354.0
	_box(stage,Rect2(40,y,1200,64),PANEL,16,BORDER)
	_logo(Rect2(56,y+13,37,37))
	_label(stage,tr("VALLEY_LINE" if company.viewing_valley else "LINE"),Rect2(106,y+10,280,25),20,TEXT,true)
	dynamic_labels.weather = _label(stage,"",Rect2(106,y+34,295,17),12,MUTED)
	dynamic_labels.cash = _label(stage,"",Rect2(440,y+9,198,42),24,MINT,true)
	dynamic_labels.dock_goal = _label(stage,"",Rect2(635,y+9,330,42),15,TEXT,true)
	_button(stage,tr("SETTINGS"),Rect2(972,y+13,112,38),_open_settings).name = "DesktopSettingsButton"
	_button(stage,tr("MANAGE"),Rect2(1093,y+13,130,38),_change_window_mode,true).name = "ManageRailwayButton"

func _build_operations() -> void:
	for i in TAB_KEYS.size():
		var index := i
		var nav := _button(stage,tr(TAB_KEYS[i]),Rect2(40 + i*138,540,127,34),func(): _select_tab(index),i == tab)
		nav.name = ["StationTab","FleetTab","ExpansionTab"][i]
		nav_buttons.append(nav)
	var desktop_button := _button(stage,tr("DESKTOP"),Rect2(724,540,172,34),_change_window_mode)
	desktop_button.name = "DesktopModeButton"
	desktop_button.disabled = not _supports_desktop()
	_box(stage,Rect2(40,586,856,108),PANEL,12,BORDER)
	_box(stage,Rect2(913,540,327,154),PANEL,12,BORDER)
	_label(stage,tr("DISPATCH"),Rect2(932,552,287,18),11,MINT,true)
	dynamic_labels.goal = _label(stage,"",Rect2(932,573,288,27),18,TEXT,true)
	dynamic_labels.progress = _label(stage,"",Rect2(932,600,287,19),12,MUTED)
	var track := ProgressBar.new()
	track.name = "DispatchProgress"
	track.position = Vector2(932,626)
	track.size = Vector2(286,5)
	track.custom_minimum_size = Vector2(286,5)
	track.show_percentage = false
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_theme_font_size_override("font_size",3)
	track.add_theme_stylebox_override("background",_style(BORDER,2))
	track.add_theme_stylebox_override("fill",_style(MINT,2))
	stage.add_child(track)
	track.size = Vector2(286,5)
	dynamic_labels.bar = track
	var claim := _button(stage,"",Rect2(932,642,286,36),_claim,true,13)
	claim.name = "ClaimDispatchButton"
	dynamic_labels.claim = claim
	board = Control.new()
	board.name = "ManagementPanel"
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.position = Vector2(40,586)
	board.size = Vector2(856,108)
	stage.add_child(board)
	_build_management()

func _build_management() -> void:
	match tab:
		0:
			_label(board,tr(_station_key(selected_station)),Rect2(18,10,300,29),22,TEXT,true)
			var blurb: String = "HILL_LOCKED" if selected_station >= model.unlocked else _station_key(selected_station) + "_DESC"
			_label(board,tr(blurb),Rect2(18,40,371,25),13,MUTED)
			panel_labels.detail = _label(board,"",Rect2(18,72,362,19),12,MINT,true)
			_label(board,tr("DEVELOP_TITLE"),Rect2(414,15,190,22),15,TEXT,true)
			_label(board,tr("DEVELOP_DESC"),Rect2(414,44,205,39),12,MUTED,false,HORIZONTAL_ALIGNMENT_LEFT,true)
			var build := _button(board,"",Rect2(635,19,202,68),_invest_selected,true,15)
			build.name = "DevelopDistrictButton"
			panel_buttons.district = build
		1:
			panel_labels.train = _label(board,"",Rect2(18,10,237,27),20,TEXT,true)
			if company.viewing_valley:
				panel_buttons.train = _button(board,"",Rect2(259,10,192,27),_change_train,false,12)
				panel_buttons.train.name = "ChangeTrainButton"
				panel_buttons.train.tooltip_text = tr("PANORAMA_DESC")
			panel_labels.detail = _label(board,"",Rect2(18,40,427,18),13,MUTED)
			panel_buttons.livery = _button(board,"",Rect2(18,67,188,25),_cycle_livery,false,12)
			panel_buttons.fare = _button(board,"",Rect2(217,67,206,25),_cycle_fare,false,12)
			panel_buttons.fare.name = "FarePolicyButton"
			panel_buttons.fare.tooltip_text = tr("FARE_DESC")
			_label(board,tr("CAPACITY"),Rect2(460,8,175,17),12,MUTED,true)
			_label(board,tr("SIGNALS"),Rect2(654,8,183,17),12,MUTED,true)
			panel_buttons.fleet = _button(board,"",Rect2(460,33,175,57),func(): _purchase("fleet"),true,14)
			panel_buttons.signals = _button(board,"",Rect2(654,33,183,57),func(): _purchase("signals"),true,14)
			panel_buttons.fleet.name = "UpgradeCapacityButton"
			panel_buttons.signals.name = "UpgradeSignalsButton"
		2:
			_label(board,tr(_expansion_title()),Rect2(18,10,383,27),21,TEXT,true)
			_label(board,tr(_expansion_description()),Rect2(18,39,461,22),13,MUTED)
			panel_labels.detail = _label(board,"",Rect2(18,72,435,19),12,MINT,true)
			panel_buttons.extension = _button(board,"",Rect2(609,19,228,68),_build_extension,true,15)
			panel_buttons.extension.name = "BuildHillLinkButton"

func _build_notice() -> void:
	var y := 478 if not view_is_desktop else 309
	var popup := _box(stage,Rect2(429,y,422,32),Color("#213c39"),8,Color("#7e9e84"))
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dynamic_labels.notice = _label(popup,"",Rect2(8,1,406,30),13,TEXT,true,HORIZONTAL_ALIGNMENT_CENTER)
	dynamic_labels.notice_box = popup

func _build_modal() -> void:
	var desktop := view_is_desktop
	var background := _box(stage,Rect2(Vector2.ZERO,_logical_size()),Color(0.035,0.065,0.074,0.74))
	background.name = "ModalScrim"
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	if modal == "offline":
		var card := _box(background,Rect2(370,95 if desktop else 190,540,258),PANEL,16,BORDER)
		_label(card,tr("OFFLINE_TITLE"),Rect2(24,20,492,42),30,TEXT,true)
		_label(card,tr("OFFLINE_REPORT") % [offline.time / 60,offline.time % 60],Rect2(24,69,492,29),16,MUTED)
		_label(card,tr("OFFLINE_CASH") % _yen(offline.cash),Rect2(24,109,492,28),20,MINT,true)
		_label(card,tr("OFFLINE_RIDERS") % _number(offline.riders),Rect2(24,141,492,26),17,TEXT)
		_button(card,tr("CONTINUE"),Rect2(24,198,492,39),_close_modal,true)
		return
	var card := _box(background,Rect2(314,23 if desktop else 162,652,377),PANEL,16,BORDER)
	card.name = "SettingsPanel"
	_label(card,tr("SETTINGS"),Rect2(23,16,450,42),28,TEXT,true)
	_button(card,tr("CLOSE"),Rect2(530,22,98,32),_close_modal)
	var locale_select := OptionButton.new()
	locale_select.name = "LanguageSelector"
	locale_select.position = Vector2(326,70)
	locale_select.size = Vector2(302,35)
	locale_select.add_theme_font_override("font",regular)
	locale_select.add_theme_font_size_override("font_size",15)
	for style_name in ["normal","hover","pressed","focus"]:
		var frame := _style(Color("#24383b"),7,BORDER)
		frame.content_margin_left = 10
		frame.content_margin_right = 8
		locale_select.add_theme_stylebox_override(style_name,frame)
	locale_select.get_popup().add_theme_font_override("font",regular)
	locale_select.add_item(tr("AUTOMATIC"))
	for locale in Locale.LOCALES:
		locale_select.add_item(catalog.titles.get(locale,locale))
	locale_select.select(Locale.LOCALES.find(settings.locale)+1)
	locale_select.item_selected.connect(_set_language)
	card.add_child(locale_select)
	_label(card,tr("LANGUAGE"),Rect2(24,69,282,35),15,TEXT,true)
	_setting(card,110,"AMBIENT",tr("ON") if settings.sound else tr("OFF"),func(): _toggle("sound"))
	_setting(card,151,"REDUCED_MOTION",tr("ON") if settings.reduced else tr("OFF"),func(): _toggle("reduced"))
	_box(card,Rect2(24,195,604,1),BORDER)
	_setting(card,205,"COMPANION",tr("DOCKED") if settings.desktop else tr("WINDOWED"),_change_window_mode,not _supports_desktop())
	_setting(card,246,"MONITOR",tr("SCREEN_NUMBER") % (_target_screen()+1),_cycle_screen,not _supports_desktop())
	var width_key: String = ["SMALL", "MEDIUM", "LARGE"][settings.width]
	_button(card,tr(width_key),Rect2(326,289,90,33),_cycle_width)
	_button(card,tr("TOP_EDGE") if settings.edge == 0 else tr("BOTTOM_EDGE"),Rect2(423,289,99,33),_cycle_edge)
	_button(card,tr("PINNED") if settings.top else tr("UNPINNED"),Rect2(529,289,99,33),func(): _toggle("top"))
	_label(card,tr("PLACEMENT"),Rect2(24,289,286,33),15,TEXT,true)
	_setting(card,330,"CLICK_THROUGH",tr("ON") if settings.pass else tr("OFF"),func(): _toggle("pass"))

func _setting(card: Control, y: float, key: String, value: String, action: Callable, disabled: bool = false) -> void:
	_label(card,tr(key),Rect2(24,y,282,34),15,TEXT,true)
	var button := _button(card,value,Rect2(326,y,302,34),action)
	button.disabled = disabled

func _refresh() -> void:
	if not is_instance_valid(stage):
		return
	var hour := _hour()
	var minute := int(hour * 60.0) % 60
	var season := int(floorf(model.seconds / Model.DAY_SECONDS / 3.0)) % SEASONS.size()
	var day := 1 + int(floorf(model.seconds / Model.DAY_SECONDS))
	_update_label(dynamic_labels.weather,tr("CLOCK") % [tr(SEASONS[season]),day,int(hour),minute],12)
	if map.configure(model.districts,model.unlocked == 3,season,hour < 6.0 or hour >= 19.0):
		map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_update_label(dynamic_labels.cash,_yen(model.cash),23)
	var target: int = model.contract_target()
	var orders: Array = Valley.ORDERS if company.viewing_valley else Model.CONTRACT_KEYS
	var evergreen: bool = model.contract >= orders.size()
	var goal_text := tr("CARRY_CONTRACT") % _number(target) if evergreen else tr(orders[model.contract])
	if view_is_desktop:
		_update_label(dynamic_labels.dock_goal,goal_text,15)
	else:
		_update_label(dynamic_labels.riders,_number(company.riders()),23)
		_update_label(dynamic_labels.income,_yen(company.net_per_minute()),23)
		_update_label(dynamic_labels.goal,goal_text,18)
		var progress: int = mini(target,model.contract_progress())
		dynamic_labels.progress.text = tr("PROGRESS") % [_number(progress),_number(target)]
		dynamic_labels.bar.value = 100.0 * progress / target
		dynamic_labels.claim.disabled = progress < target
		var claim_text := tr("CLAIM") % _yen(model.contract_reward())
		_update_button(dynamic_labels.claim,claim_text,13)
		for i in station_buttons.size():
			var marker := station_buttons[i]
			marker.modulate = Color.WHITE if i < model.unlocked else Color("#f1d7af")
			_skin_button(marker, i == selected_station)
		_refresh_management()
	dynamic_labels.notice_box.visible = notice_left > 0.0 or save_error
	_update_label(dynamic_labels.notice, tr("SAVE_ERROR") if save_error else notice,13)

func _refresh_management() -> void:
	match tab:
		0:
			if selected_station >= model.unlocked:
				panel_labels.detail.text = tr("SURVEY")
				panel_buttons.district.disabled = false
				_update_button(panel_buttons.district,tr("VIEW_EXTENSION"),15)
			else:
				_update_label(panel_labels.detail,tr("STATION_STATS") % [floori(model.queues[selected_station]),model.districts[selected_station]],12)
				_show_cost("district", selected_station, "INVEST", model.districts[selected_station] >= Model.MAX_UPGRADE)
		1:
			_update_label(panel_labels.detail,tr("FLEET_STATS") % [model.capacity(),model.fleet,model.signals],13)
			var train_key := "LOCAL_01"
			if company.viewing_valley:
				var valley := company.valley
				train_key = "PANORAMA" if valley.observation_running else "REED_CAR"
				var choice := tr("BUY_TRAIN") % _yen(Valley.OBSERVATION_PRICE)
				if valley.owns_observation:
					choice = tr("USE_REED" if valley.observation_selected else "USE_PANORAMA")
				panel_buttons.train.disabled = not valley.owns_observation and model.cash < Valley.OBSERVATION_PRICE
				_update_button(panel_buttons.train,choice,12)
			_update_label(panel_labels.train,tr(train_key),20)
			var liveries := ["LIVERY_RED","LIVERY_TEAL","LIVERY_GOLD"]
			_update_button(panel_buttons.livery,tr("FACTORY_PAINT") if company.viewing_valley and model.livery == 0 else tr(liveries[model.livery]),12)
			var fares := ["FARE_STANDARD","FARE_COMMUNITY","FARE_PLUS"]
			_update_button(panel_buttons.fare,tr(fares[model.fare_policy]),12)
			_show_cost("fleet", 0, "UPGRADE", model.fleet >= Model.MAX_UPGRADE)
			_show_cost("signals", 0, "UPGRADE", model.signals >= Model.MAX_UPGRADE)
		2:
			var status_key := "LINK_ON" if model.unlocked == 3 else "LINK_OFF"
			if not company.viewing_valley and model.unlocked == 2:
				status_key = "VALLEY_PREREQUISITE"
			_update_label(panel_labels.detail,tr(status_key),12)
			if _offering_charter():
				_update_label(panel_labels.detail,tr("CHARTER_INCLUDES"),12)
				_update_button(panel_buttons.extension,tr("BUILD") % _yen(Company.VALLEY_PRICE),15)
				panel_buttons.extension.disabled = model.cash < Company.VALLEY_PRICE
			else:
				_show_cost("extension", 0, "BUILD", model.unlocked == 3)

func _show_cost(kind: String, index: int, label_key: String, finished: bool) -> void:
	var button: Button = panel_buttons[kind]
	_update_button(button,tr("MAX_LEVEL") if finished else tr(label_key) % _yen(model.cost(kind,index)),15)
	button.disabled = not model.can_buy(kind,index)

func _station_key(index: int) -> String:
	return Valley.STATIONS[index] if company.viewing_valley else Model.STATION_KEYS[index]

func _offering_charter() -> bool:
	return company.valley == null and company.coast.unlocked == 3

func _expansion_title() -> String:
	if _offering_charter():
		return "CHARTER_TITLE"
	return "SPRINGS_LINK" if company.viewing_valley else "HILL_LINK"

func _expansion_description() -> String:
	if _offering_charter():
		return "CHARTER_DESC"
	return "SPRINGS_LINK_DESC" if company.viewing_valley else "LINK_DESC"

func _build_extension() -> void:
	if _offering_charter():
		if company.open_valley():
			_enter_route()
		return
	_purchase("extension")

func _switch_route() -> void:
	if company.valley == null:
		_select_tab(2)
		return
	company.viewing_valley = not company.viewing_valley
	_enter_route()

func _enter_route() -> void:
	selected_station = 0
	tab = 0
	notice_left = 0.0
	_build()
	_save()

func _change_train() -> void:
	if company.valley.change_train():
		_show_notice(tr("TRAIN_NEXT") if model.moving else tr("UPGRADE_DONE"))
		_refresh()
		_save()

func _select_tab(index: int) -> void:
	tab = index
	_set_management_view()
	nav_buttons[index].grab_focus()

func _select_station(index: int) -> void:
	selected_station = index
	tab = 0
	_set_management_view()
	station_buttons[index].grab_focus()

func _set_management_view() -> void:
	for item in board.get_children():
		board.remove_child(item)
		item.queue_free()
	panel_labels.clear()
	panel_buttons.clear()
	for index in nav_buttons.size():
		_skin_button(nav_buttons[index],index == tab)
	_build_management()
	_refresh()

func _invest_selected() -> void:
	if selected_station >= model.unlocked:
		_select_tab(2)
	else:
		_purchase("district",selected_station)

func _purchase(kind: String, index: int = 0) -> void:
	if model.buy(kind,index):
		_save()
		if kind == "extension":
			_set_management_view()
			_show_notice(tr("SPRINGS_OPEN" if company.viewing_valley else "PROJECT_OPEN"))
		else:
			_show_notice(tr("UPGRADE_DONE"))
		_refresh()

func _cycle_livery() -> void:
	model.livery = (model.livery + 1) % 3
	_save()
	_refresh()

func _cycle_fare() -> void:
	model.fare_policy = (model.fare_policy + 1) % Model.FARE_LEVELS.size()
	_save()
	_refresh()

func _claim() -> void:
	var amount := model.claim()
	if amount > 0:
		_save()
		_show_notice(tr("DISPATCH_PAID") % _yen(amount))
		_refresh()

func _show_notice(message: String) -> void:
	notice = message
	notice_left = 3.2

func _open_settings() -> void:
	modal = "settings"
	_build()
	_apply_mouse_region()

func _close_modal() -> void:
	modal = ""
	offline.clear()
	_build()
	_apply_mouse_region()

func _set_language(index: int) -> void:
	settings.locale = "" if index == 0 else Locale.LOCALES[index-1]
	_set_locale(settings.locale)
	_save()
	_build()
	_apply_mouse_region()

func _toggle(key: String) -> void:
	settings[key] = not settings[key]
	audio.set_enabled(settings.sound)
	_save()
	_build()
	_apply_window()

func _cycle_screen() -> void:
	settings.screen = (_target_screen() + 1) % maxi(1,DisplayServer.get_screen_count())
	if not view_is_desktop:
		var target := DisplayServer.screen_get_usable_rect(settings.screen)
		get_window().position = target.position + (target.size - get_window().size) / 2
	_save()
	_build()
	_apply_window()

func _cycle_width() -> void:
	settings.width = (settings.width + 1) % SCALE_WIDTHS.size()
	_save()
	_build()
	_apply_window()

func _cycle_edge() -> void:
	settings.edge = 1 - settings.edge
	_save()
	_build()
	_apply_window()

func _change_window_mode() -> void:
	if not _supports_desktop():
		return
	if not view_is_desktop:
		_remember_window()
	settings.desktop = not settings.desktop
	modal = ""
	_apply_window()
	_save()

func _save(record_window: bool = true) -> void:
	if record_window and not view_is_desktop and DisplayServer.get_name() != "headless":
		_remember_window()
	save_error = Save.store(company,settings) != OK

func _remember_window() -> void:
	var window := get_window()
	settings.normal_x = window.position.x
	settings.normal_y = window.position.y
	settings.normal_w = window.size.x
	settings.normal_h = window.size.y

func _hour() -> float:
	return fposmod(model.seconds,Model.DAY_SECONDS) * 24.0 / Model.DAY_SECONDS

func _raining() -> bool:
	var day := int(model.seconds / Model.DAY_SECONDS)
	return day % 4 == 2 and _hour() >= 10.0 and _hour() <= 20.0

func _number(value: int) -> String:
	return Locale.grouped(value)

func _yen(value: int) -> String:
	return tr("YEN") % _number(value)

func _supports_desktop() -> bool:
	return not OS.has_feature("web") and DisplayServer.get_name() != "headless" and DisplayServer.has_feature(DisplayServer.FEATURE_WINDOW_TRANSPARENCY)

func _target_screen() -> int:
	var count := maxi(1, DisplayServer.get_screen_count())
	var preferred: int = settings.screen
	if preferred >= 0 and preferred < count:
		return preferred
	return clampi(get_window().current_screen,0,count-1)

func _logical_size() -> Vector2:
	return Vector2(1280,432) if view_is_desktop else Vector2(1280,720)

func _apply_window() -> void:
	var window := get_window()
	var desktop: bool = settings.desktop and _supports_desktop()
	var changed := desktop != view_is_desktop
	view_is_desktop = desktop
	Engine.max_fps = 16 if settings.reduced else (24 if desktop else 30)
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	if OS.has_feature("web"):
		_fit_stage()
		return
	if desktop:
		window.borderless = true
		window.transparent_bg = true
		window.set_flag(Window.FLAG_TRANSPARENT,true)
		window.always_on_top = settings.top
		window.unresizable = true
		var screen := DisplayServer.screen_get_usable_rect(_target_screen())
		var width: int = roundi(screen.size.x * SCALE_WIDTHS[settings.width])
		var height := roundi(width * 432.0/1280.0)
		window.min_size = Vector2i(320,100)
		window.size = Vector2i(width,height)
		var y := screen.position.y + 4 if settings.edge == 0 else screen.end.y - height - 4
		window.position = Vector2i(screen.position.x+(screen.size.x-width)/2,y)
	else:
		window.mouse_passthrough_polygon = PackedVector2Array()
		window.set_flag(Window.FLAG_TRANSPARENT,false)
		window.transparent_bg = false
		window.borderless = false
		window.unresizable = false
		window.always_on_top = false
		window.min_size = Vector2i(800,450)
		if changed or not requested_window:
			var target := DisplayServer.screen_get_usable_rect(_target_screen())
			var size_to_restore := Vector2i(clampi(settings.normal_w,800,maxi(800,target.size.x-16)),
				clampi(settings.normal_h,450,maxi(450,target.size.y-48)))
			window.size = size_to_restore
			var stored := Vector2i(settings.normal_x,settings.normal_y)
			var on_screen := false
			for index in DisplayServer.get_screen_count():
				var bounds := DisplayServer.screen_get_usable_rect(index)
				if bounds.has_point(stored + Vector2i(size_to_restore.x/2,25)):
					on_screen = true
			if on_screen:
				window.position = stored
			elif target.has_area():
				window.position = target.position + (target.size-size_to_restore)/2
	requested_window = true
	if changed:
		_build()
	else:
		_fit_stage()
	_apply_mouse_region.call_deferred()

func _fit_stage() -> void:
	if not is_instance_valid(stage):
		return
	var logical := _logical_size()
	var available := get_viewport_rect().size
	var ratio := minf(available.x / logical.x, available.y / logical.y)
	stage.scale = Vector2.ONE * ratio
	stage.position = (available - logical * ratio) * 0.5
	stage.size = logical
	_apply_mouse_region()

func _apply_mouse_region() -> void:
	if not is_instance_valid(stage) or OS.has_feature("web"):
		return
	var window := get_window()
	if not view_is_desktop or not settings.pass or not modal.is_empty():
		window.mouse_passthrough_polygon = PackedVector2Array()
		return
	var top := 353.0 if OS.get_name() != "Windows" else 75.0
	var low := stage.position + Vector2(40,top) * stage.scale
	var high := stage.position + Vector2(1240,420) * stage.scale
	window.mouse_passthrough_polygon = PackedVector2Array([low,Vector2(high.x,low.y),high,Vector2(low.x,high.y)])

func _logo(rect: Rect2) -> void:
	var mark := TextureRect.new()
	mark.position = rect.position
	mark.size = rect.size
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	mark.texture = preload("res://assets/pocket_railways.svg")
	stage.add_child(mark)

func _disable_focus(container: Node) -> void:
	for child in container.get_children():
		if child is BaseButton:
			child.focus_mode = Control.FOCUS_NONE
		_disable_focus(child)

func _label(parent: Control, value: String, rect: Rect2, font_size: int, color: Color,
	strong: bool = false, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",bold if strong else regular)
	label.add_theme_color_override("font_color",color)
	label.clip_text = not wrap
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size",font_size)
		label.text = value
	else:
		_update_label(label,value,font_size)
	parent.add_child(label)
	return label

func _update_label(label: Label, value: String, font_size: int) -> void:
	if label.text != value or not label.has_theme_font_size_override("font_size"):
		label.text = value
		var font := label.get_theme_font("font")
		label.add_theme_font_size_override("font_size",_fit_font(font,value,label.size.x,font_size))

func _button(parent: Control, value: String, rect: Rect2, action: Callable,
	primary: bool = false, font_size: int = 14) -> Button:
	var button := Button.new()
	button.position = rect.position
	button.size = rect.size
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font",bold)
	_skin_button(button,primary)
	_update_button(button,value,font_size)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _update_button(button: Button, value: String, font_size: int) -> void:
	if button.text == value and button.has_theme_font_size_override("font_size"):
		return
	button.text = value
	button.add_theme_font_size_override("font_size",_fit_font(bold,value,button.size.x-14,font_size))

func _fit_font(font: Font, value: String, width: float, max_size: int) -> int:
	var size_to_try := max_size
	while size_to_try > 10 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size_to_try).x > width:
		size_to_try -= 1
	return size_to_try

func _skin_button(button: Button, primary: bool) -> void:
	if button.has_meta("primary") and button.get_meta("primary") == primary:
		return
	button.set_meta("primary",primary)
	var base := MINT if primary else Color("#25383b")
	var ink := Color("#1c302a") if primary else TEXT
	button.add_theme_stylebox_override("normal",_style(base,7,base if primary else BORDER))
	button.add_theme_stylebox_override("hover",_style(base.lightened(0.12),7,MINT))
	button.add_theme_stylebox_override("pressed",_style(base.darkened(0.12),7,MINT))
	button.add_theme_stylebox_override("disabled",_style(Color("#223236"),7,BORDER))
	button.add_theme_stylebox_override("focus",_style(Color(0,0,0,0),7,CORAL,2))
	button.add_theme_color_override("font_color",ink)
	button.add_theme_color_override("font_hover_color",ink)
	button.add_theme_color_override("font_pressed_color",ink)
	button.add_theme_color_override("font_focus_color",ink)
	button.add_theme_color_override("font_disabled_color",MUTED)

func _chip(parent: Control, caption: String, rect: Rect2, background: Color, tint: Color) -> Label:
	var chip := _box(parent,rect,background,6)
	return _label(chip,caption,Rect2(8,0,rect.size.x-16,rect.size.y),12,tint,true,HORIZONTAL_ALIGNMENT_CENTER)

func _box(parent: Control, rect: Rect2, color: Color, radius: int = 0,
	line_color: Color = Color.TRANSPARENT) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.position = rect.position
	panel.size = rect.size
	panel.add_theme_stylebox_override("panel",_style(color,radius,line_color))
	parent.add_child(panel)
	return panel

func _style(color: Color, radius: int, line_color: Color = Color.TRANSPARENT, line: int = 1) -> StyleBoxFlat:
	var surface := StyleBoxFlat.new()
	surface.bg_color = color
	surface.set_corner_radius_all(radius)
	if line_color.a > 0:
		surface.border_color = line_color
		surface.set_border_width_all(line)
	return surface
