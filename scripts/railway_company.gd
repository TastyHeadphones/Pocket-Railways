extends RefCounted

const Coast := preload("res://scripts/railway_model.gd")
const Valley := preload("res://scripts/valley_service.gd")
const VALLEY_PRICE := 3_200

var coast := Coast.new()
var valley: Valley
var viewing_valley := false

func active_line() -> Coast:
	return valley if viewing_valley and valley != null else coast

func open_valley() -> bool:
	if valley != null or coast.unlocked != 3 or coast.cash < VALLEY_PRICE:
		return false
	coast.cash -= VALLEY_PRICE
	valley = Valley.new()
	valley.treasury = coast.treasury
	valley.seconds = coast.seconds
	viewing_valley = true
	return true

func advance(elapsed: float) -> void:
	coast.advance(elapsed)
	if valley != null:
		valley.advance(elapsed)

func riders() -> int:
	return coast.riders + (valley.riders if valley != null else 0)

func net_per_minute() -> int:
	return coast.net_per_minute() + (valley.net_per_minute() if valley != null else 0)

func encode() -> Dictionary:
	var data := {"coast": coast.encode(), "viewing_valley": viewing_valley}
	if valley != null:
		data["valley"] = valley.encode()
	return data

func decode(data: Dictionary) -> void:
	coast = Coast.new()
	var coast_data: Variant = data.get("coast",data)
	if coast_data is Dictionary:
		coast.decode(coast_data)
	valley = null
	if data.get("valley") is Dictionary and coast.unlocked == 3:
		valley = Valley.new()
		valley.decode(data.valley)
		valley.treasury = coast.treasury
	viewing_valley = valley != null and data.get("viewing_valley") == true
