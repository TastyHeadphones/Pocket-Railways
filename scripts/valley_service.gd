extends "res://scripts/railway_model.gd"

const STATIONS := ["LANTERN", "TEA", "SPRINGS"]
const ORDERS := ["VALLEY_TRIAL", "OBS_ORDER", "SPRINGS_ORDER", "INN_ORDER"]
const OBSERVATION_PRICE := 2_600
const WEIR_LEGS := [8.0, 13.0]

var owns_observation := false
var observation_running := false
var observation_selected := false

func capacity() -> int:
	return (34 if observation_running else 16) + (fleet - 1) * 7

func travel_time(from: int, to: int) -> float:
	var timetable: float = WEIR_LEGS[mini(from,to)]
	return timetable * (1.20 if observation_running else 1.0) * pow(0.91,signals - 1)

func demand_at(index: int) -> float:
	return ([1.1, 1.65, 2.0][index] + districts[index] * 0.8) * DEMAND_FACTORS[fare_policy]

func fare_at(index: int) -> int:
	return super.fare_at(index) + (6 if observation_running else 1)

func cost(kind: String, index: int = 0) -> int:
	if kind == "extension":
		return 4_800
	return super.cost(kind,index)

func change_train() -> bool:
	if not owns_observation:
		if cash < OBSERVATION_PRICE:
			return false
		cash -= OBSERVATION_PRICE
		owns_observation = true
	observation_selected = not observation_selected
	if not moving:
		observation_running = observation_selected
	return true

func _arrive() -> void:
	super._arrive()
	observation_running = observation_selected

func contract_progress() -> int:
	match contract:
		1: return int(owns_observation)
		2: return unlocked - 2
		3: return districts[2]
	return riders

func contract_target() -> int:
	if contract < ORDERS.size():
		return [40, 1, 1, 2][contract]
	return 700 * (contract - ORDERS.size() + 1)

func contract_reward() -> int:
	if contract < ORDERS.size():
		return [550, 700, 1200, 1800][contract]
	return 2500 + 400 * (contract - ORDERS.size())

func encode() -> Dictionary:
	var data := super.encode()
	data.erase("cash")
	data["owns_observation"] = owns_observation
	data["observation_running"] = observation_running
	data["observation_selected"] = observation_selected
	return data

func decode(data: Dictionary) -> void:
	owns_observation = data.get("owns_observation") == true
	observation_running = owns_observation and data.get("observation_running") == true
	observation_selected = owns_observation and data.get("observation_selected") == true
	super.decode(data)
