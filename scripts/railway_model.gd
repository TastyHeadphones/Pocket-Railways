extends RefCounted

const STARTING_CASH := 1_000
const MAX_OFFLINE := 8 * 60 * 60
const DAY_SECONDS := 360.0
const MAX_UPGRADE := 12

const STATION_KEYS := ["HARBOR", "MARKET", "HILL"]
const CONTRACT_KEYS := ["FIRST_SERVICE", "MARKET_LEASE", "MORE_SEATS", "REACH_HILL", "HILL_LEASE", "FULL_HOUSE"]
const CONTRACT_TARGETS := [12, 1, 2, 1, 2, 500]
const CONTRACT_REWARDS := [230, 220, 360, 850, 1600, 3000]
const LEG_SECONDS := [12.0, 9.0]
const DWELL_SECONDS := 3.0
const FARE_LEVELS := [13, 9, 18]
const DEMAND_FACTORS := [1.0, 1.52, 0.65]

class Treasury:
	var balance := STARTING_CASH

var treasury := Treasury.new()
var cash: int:
	get: return treasury.balance
	set(amount): treasury.balance = amount
var riders := 0
var lifetime_net := 0
var trips := 0
var fleet := 1
var signals := 1
var unlocked := 2
var districts: Array[int] = [0, 0, 0]
var queues: Array[float] = [10.0, 14.0, 0.0]
var contract := 0
var livery := 0
var fare_policy := 0
var seconds := DAY_SECONDS * 8.0 / 24.0

var station := 0
var direction := 1
var phase := 0.0
var moving := false
var onboard := 0
var booked_fares := 0
var last_income := 0

func capacity() -> int:
	return 18 + (fleet - 1) * 8

func demand_at(index: int) -> float:
	return ([1.33, 1.56, 1.85][index] + districts[index] * 0.90) * DEMAND_FACTORS[fare_policy]

func travel_time(from: int, to: int) -> float:
	return LEG_SECONDS[mini(from, to)] * pow(0.91, signals - 1)

func dwell_time() -> float:
	return maxf(1.2, DWELL_SECONDS - (signals - 1) * 0.20)

func fare_at(index: int) -> int:
	return FARE_LEVELS[fare_policy] + districts[index] * 2

func cost(kind: String, index: int = 0) -> int:
	match kind:
		"district":
			return roundi([440, 450, 890][index] * pow(1.56, districts[index]))
		"fleet":
			return roundi(740 * pow(1.72, fleet - 1))
		"signals":
			return roundi(1100 * pow(1.6, signals - 1))
		"extension":
			return 2_200
	return 0

func can_buy(kind: String, index: int = 0) -> bool:
	match kind:
		"district":
			return index >= 0 and index < unlocked and districts[index] < MAX_UPGRADE and cash >= cost(kind, index)
		"fleet":
			return fleet < MAX_UPGRADE and cash >= cost(kind)
		"signals":
			return signals < MAX_UPGRADE and cash >= cost(kind)
		"extension":
			return unlocked == 2 and cash >= cost(kind)
	return false

func buy(kind: String, index: int = 0) -> bool:
	if not can_buy(kind, index):
		return false
	cash -= cost(kind, index)
	match kind:
		"district": districts[index] += 1
		"fleet": fleet += 1
		"signals":
			var old_duration := travel_time(station, station + direction) if moving else dwell_time()
			signals += 1
			var new_duration := travel_time(station, station + direction) if moving else dwell_time()
			phase *= new_duration / old_duration
		"extension":
			unlocked = 3
			queues[2] = 12.0
	return true

func contract_progress() -> int:
	match contract:
		0: return riders
		1: return districts[1]
		2: return fleet
		3: return unlocked - 2
		4: return districts[2]
		_: return riders

func contract_target() -> int:
	if contract < CONTRACT_TARGETS.size():
		return CONTRACT_TARGETS[contract]
	var rank := contract - CONTRACT_KEYS.size() + 1
	return 500 + 700 * rank

func contract_reward() -> int:
	if contract < CONTRACT_REWARDS.size():
		return CONTRACT_REWARDS[contract]
	return 5_000 + 500 * (contract - CONTRACT_KEYS.size())

func claim() -> int:
	if contract_progress() < contract_target():
		return 0
	var reward := contract_reward()
	cash += reward
	contract += 1
	return reward

func world_position() -> float:
	if not moving:
		return float(station)
	var progress := clampf(phase / travel_time(station, station + direction), 0.0, 1.0)
	return station + direction * smoothstep(0.0, 1.0, progress)

func net_per_minute() -> int:
	var cycle_time := dwell_time() * (unlocked - 1) * 2
	var leg_net := 0.0
	for index in unlocked - 1:
		cycle_time += travel_time(index, index + 1) * 2.0
	for index in unlocked:
		var visits := 1 if index == 0 or index == unlocked - 1 else 2
		var boardings := minf(capacity() * visits, demand_at(index) * cycle_time)
		leg_net += boardings * fare_at(index) - (27 + fleet * 3) * visits
		leg_net += districts[index] * 18 * visits
	return maxi(0, roundi(leg_net * 60.0 / cycle_time))

func advance(elapsed: float) -> void:
	if elapsed <= 0.0 or not is_finite(elapsed):
		return
	var remaining := minf(elapsed, MAX_OFFLINE)
	while remaining > 0.00001:
		var duration := travel_time(station, station + direction) if moving else dwell_time()
		var step := minf(remaining, maxf(0.0, duration - phase))
		for index in unlocked:
			queues[index] = minf(queues[index] + demand_at(index) * step, capacity() * 4.0)
		phase += step
		seconds += step
		remaining -= step
		if phase + 0.00001 >= duration:
			phase = 0.0
			if moving:
				_arrive()
			else:
				_depart()

func _depart() -> void:
	if station == 0:
		direction = 1
	elif station == unlocked - 1:
		direction = -1
	onboard = mini(floori(queues[station]), capacity())
	queues[station] -= onboard
	booked_fares = onboard * fare_at(station)
	moving = true

func _arrive() -> void:
	var operating_cost := 27 + fleet * 3
	var leases := districts[station] * 18
	last_income = booked_fares + leases - operating_cost
	cash = maxi(0, cash + last_income)
	lifetime_net += last_income
	riders += onboard
	trips += 1
	station += direction
	moving = false
	onboard = 0
	booked_fares = 0

func encode() -> Dictionary:
	return {
		"cash": cash, "riders": riders, "net": lifetime_net, "trips": trips,
		"fleet": fleet, "signals": signals, "unlocked": unlocked, "districts": districts.duplicate(),
		"queues": queues.duplicate(), "contract": contract, "livery": livery, "fare_policy": fare_policy,
		"seconds": seconds, "station": station, "direction": direction,
		"phase": phase, "moving": moving, "onboard": onboard, "booked_fares": booked_fares, "last_income": last_income,
	}

func decode(data: Dictionary) -> void:
	cash = _integer(data, "cash", STARTING_CASH, 0, 9_000_000_000_000)
	riders = _integer(data, "riders", 0, 0, 9_000_000_000_000)
	lifetime_net = _integer(data, "net", 0, -9_000_000_000_000, 9_000_000_000_000)
	trips = _integer(data, "trips", 0, 0, 9_000_000_000_000)
	fleet = _integer(data, "fleet", 1, 1, MAX_UPGRADE)
	signals = _integer(data, "signals", 1, 1, MAX_UPGRADE)
	unlocked = _integer(data, "unlocked", 2, 2, 3)
	contract = _integer(data, "contract", 0, 0, 9_000_000_000_000)
	fare_policy = _integer(data, "fare_policy", 0, 0, FARE_LEVELS.size()-1)
	livery = _integer(data, "livery", 0, 0, 2)
	station = _integer(data, "station", 0, 0, unlocked - 1)
	direction = -1 if _integer(data, "direction", 1, -1, 1) == -1 else 1
	var moving_value: Variant = data.get("moving", false)
	moving = moving_value is bool and moving_value and station + direction >= 0 and station + direction < unlocked
	seconds = clampf(_number(data.get("seconds"), DAY_SECONDS / 3.0), 0.0, 1.0e12)
	phase = clampf(_number(data.get("phase"), 0.0), 0.0, travel_time(station, station + direction) if moving else dwell_time())
	onboard = _integer(data, "onboard", 0, 0, capacity()) if moving else 0
	last_income = _integer(data, "last_income", 0, -1000, 10000)
	var saved_districts: Variant = data.get("districts")
	var saved_queues: Variant = data.get("queues")
	for index in unlocked:
		if saved_districts is Array and index < saved_districts.size():
			districts[index] = clampi(int(_number(saved_districts[index], 0)), 0, MAX_UPGRADE)
		if saved_queues is Array and index < saved_queues.size():
			queues[index] = clampf(_number(saved_queues[index], queues[index]), 0.0, capacity() * 4.0)

	booked_fares = _integer(data, "booked_fares", onboard * fare_at(station), 0, 100_000) if moving else 0

static func _number(value: Variant, fallback: float) -> float:
	if (value is float or value is int) and is_finite(float(value)):
		return float(value)
	return fallback

static func _integer(data: Dictionary, key: String, fallback: int, low: int, high: int) -> int:
	return int(clampf(_number(data.get(key), fallback), low, high))
