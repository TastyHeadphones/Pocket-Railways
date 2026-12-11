@tool
extends RefCounted

const Model := preload("res://scripts/railway_model.gd")
const Company := preload("res://scripts/railway_company.gd")
const Save := preload("res://scripts/railway_save.gd")
const Locale := preload("res://scripts/railway_locale.gd")

func test_service_and_dispatch() -> String:
	var railway := Model.new()
	if railway.claim() != 0 or railway.buy("district", -1) or railway.buy("district", 2):
		return "An unavailable action succeeded."
	railway.advance(15.0)
	if railway.trips != 1 or railway.riders < railway.contract_target() or railway.cash <= Model.STARTING_CASH:
		return "The first paying arrival should complete the opening dispatch."
	var before := railway.cash
	if railway.claim() != 230 or railway.claim() != 0 or railway.cash != before + 230:
		return "The dispatch reward was incorrect or could be claimed twice."
	return ""

func test_upgrades_extension_and_fares() -> String:
	var railway := Model.new()
	railway.cash = 30_000
	var base_capacity := railway.capacity()
	var base_demand := railway.demand_at(1)
	var base_fare := railway.fare_at(0)
	railway.fare_policy = 1
	if railway.demand_at(1) <= base_demand or railway.fare_at(0) >= base_fare:
		return "The community fare should trade fare revenue for demand."
	var expected := railway.cash - railway.cost("district",1) - railway.cost("fleet") - railway.cost("extension")
	if not railway.buy("district",1) or not railway.buy("fleet") or not railway.buy("extension"):
		return "An affordable investment was refused."
	if railway.cash != expected or railway.capacity() <= base_capacity or railway.unlocked != 3:
		return "An upgrade failed to deduct its quoted price or apply its benefit."
	railway.advance(8.0)
	var position := railway.world_position()
	if not railway.buy("signals") or not is_equal_approx(railway.world_position(),position):
		return "A signalling upgrade moved a train mid-leg."
	var visited_hill := false
	var returned_to_port := false
	for tick in 100:
		railway.advance(1.0)
		if railway.station == 2:
			visited_hill = true
		if visited_hill and railway.station == 0:
			returned_to_port = true
	if not visited_hill or not returned_to_port:
		return "The train failed to serve and return from the extension."
	return ""

func test_offline_matches_continuous_operation() -> String:
	var online := Model.new()
	var offline := Model.new()
	for session in [online,offline]:
		session.cash = 15_000
		session.buy("extension")
		session.buy("district",2)
		session.buy("fleet")
		session.fare_policy = 2
		session.advance(7.25)
	for tick in 621:
		online.advance(0.5)
	offline.advance(310.5)
	if online.cash != offline.cash or online.riders != offline.riders or online.trips != offline.trips:
		return "Offline advancement and live ticks produced different totals."
	if not is_equal_approx(online.world_position(),offline.world_position()):
		return "The two sessions stopped at different places."
	if Save.elapsed({"saved_at": 1}, 500_001) != Model.MAX_OFFLINE or Save.elapsed({"saved_at": 801},800) != 0:
		return "Offline time cap or clock rollback handling is incorrect."
	return ""

func test_dispatch_endgame() -> String:
	var railway := Model.new()
	railway.riders = 1_200
	railway.districts = [0, 1, 2]
	railway.fleet = 2
	railway.unlocked = 3
	for index in Model.CONTRACT_KEYS.size():
		if railway.claim() != Model.CONTRACT_REWARDS[index]:
			return "A route milestone paid the wrong reward."
	if railway.contract_target() != 1_200 or railway.claim() != 5_000 or railway.claim() != 0:
		return "Service charters did not continue after the route milestones."
	return ""

func test_save_round_trip_and_recovery() -> String:
	var path := "user://railway-test-%d-%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	var railway := Model.new()
	railway.advance(31.5)
	railway.fare_policy = 2
	var original := railway.encode()
	var success := Save.store(railway,{"locale":"ja","screen":2},path,1000) == OK
	railway.advance(40.0)
	success = success and Save.store(railway,{"locale":"pl","screen":1},path,1040) == OK
	var latest := Save.load_slot(path)
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file != null:
		file.store_string("corrupted write")
		file.close()
	var fallback := Save.load_slot(path)
	var restored := Model.new()
	restored.decode(fallback.get("railway",{}))
	for suffix in ["", ".bak", ".new", ".bak.new"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	success = success and latest.get("saved_at") == 1040 and fallback.get("saved_at") == 1000
	success = success and restored.cash == original.cash and restored.riders == original.riders
	success = success and is_equal_approx(restored.world_position(), original.station)
	success = success and restored.fare_policy == 2 and fallback.get("settings",{}).get("locale") == "ja"
	return "" if success else "An interrupted save was not recovered, or the restored state differed."

func test_localization_catalog() -> String:
	var catalog := Locale.new()
	catalog.register()
	var file := FileAccess.open(Locale.SOURCE,FileAccess.READ)
	if file == null:
		return "Could not open the translation catalog."
	var header := file.get_line().split("\t")
	if Array(header).slice(1) != Locale.LOCALES:
		return "The catalog does not have all ten requested languages."
	var format_pattern := RegEx.create_from_string("%(?:0\\d+)?[sd]")
	while not file.eof_reached():
		var line := file.get_line()
		if line.is_empty():
			continue
		var row := line.split("\t")
		if row.size() != header.size():
			return "Translation row has the wrong number of columns."
		var source_args := _format_args(format_pattern,row[1])
		for index in range(1,row.size()):
			if row[index].is_empty() or source_args != _format_args(format_pattern,row[index]):
				return "Missing text or inconsistent format placeholders: %s (%s)" % [row[0],header[index]]
	if Locale.resolve("es_MX") != "es_ES" or Locale.resolve("en_GB") != "en" or Locale.resolve("sv") != "en":
		return "Locale detection or fallback failed."
	return ""

func _format_args(pattern: RegEx, value: String) -> Array[String]:
	var placeholders: Array[String] = []
	for entry in pattern.search_all(value):
		placeholders.append(entry.get_string())
	return placeholders

func test_two_line_finances_and_migration() -> String:
	var legacy := Model.new()
	legacy.cash = 12_000
	legacy.buy("extension")
	legacy.advance(7.25)
	var company := Company.new()
	company.decode(legacy.encode())
	if company.valley != null or company.active_line() != company.coast or company.coast.encode() != legacy.encode():
		return "The coastal operation changed when opening a legacy save."
	var starting_cash := legacy.cash
	if not company.open_valley() or company.open_valley() or company.coast.cash != starting_cash - Company.VALLEY_PRICE:
		return "The valley charter must charge exactly once."
	company.advance(45)
	if company.coast.riders == 0 or company.valley.riders == 0 or company.active_line() != company.valley:
		return "Both routes should operate while the valley is selected."
	var balance := company.coast.cash
	var district_cost := company.valley.cost("district",1)
	company.valley.buy("district",1)
	if company.coast.cash != balance-district_cost or company.coast.districts[1] != 0:
		return "Districts are route-specific and cash is shared."
	var resumed := Company.new()
	resumed.decode(JSON.parse_string(JSON.stringify(company.encode())))
	if resumed.valley == null or not resumed.viewing_valley or resumed.coast.cash != company.coast.cash or resumed.valley.districts != company.valley.districts:
		return "Two-route save did not restore the company."
	company.viewing_valley = false
	for step in 600:
		company.advance(0.5)
	resumed.advance(300)
	if company.coast.cash != resumed.coast.cash or company.riders() != resumed.riders() or company.valley.trips != resumed.valley.trips:
		return "Offline operations diverged from two live timetables."
	return ""

func test_valley_train_exchange() -> String:
	var company := Company.new()
	if company.open_valley():
		return "The hill extension should precede the charter."
	company.coast.unlocked = 3
	company.coast.cash = Company.VALLEY_PRICE
	company.open_valley()
	var line := company.valley
	if line.change_train():
		return "The observation train requires funds."
	line.cash = 5_000
	line.advance(5)
	var booked := line.booked_fares
	var progress := line.world_position()
	if not line.change_train() or line.observation_running or line.world_position() != progress:
		return "An in-service train was replaced before its station call."
	var spent := line.cash
	line.fare_policy = 2
	var restored := Company.new()
	restored.decode(company.encode())
	line = restored.valley
	line.advance(6)
	if line.last_income != booked - 30 or not line.observation_running or line.capacity() != 34:
		return "Fare or consist changed during the journey after reloading."
	if line.cash != spent + line.last_income or not line.change_train() or line.observation_running or line.capacity() != 16:
		return "Reassigning an owned railcar should be free."
	return ""

func test_opening_investments_and_hill_timing() -> String:
	var line := Model.new()
	line.buy("district",1)
	line.advance(15)
	line.claim()
	line.claim()
	if not line.buy("fleet") or line.claim() <= 0:
		return "The first arrival and market investment should fund the seat upgrade."
	if line.can_buy("extension"):
		return "The hill extension should need fare income."
	line.advance(105)
	if not line.can_buy("extension"):
		return "Following the opening orders should fund Mizuki within two minutes."
	return ""
