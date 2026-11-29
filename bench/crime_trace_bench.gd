# Copyright (c) 2026 Corey Patrick Jones (github.com/Trusdan)
extends SceneTree

## The crime trace queries alone, on the 1.1 load's town (report only; no budget, not in the gate).
## It builds the town of bench/population_1_1_bench.gd and times, for every agent in turn, the two
## calls the 1.1 load makes each time an agent thinks: [method BustleCrimeWatch.deed_of_item] on the
## agent's own goods and [method BustleCrimeWatch.stolen_goods_held_by] on the agent. It prints the
## average microseconds per agent think for each and for both. Every number is fixed by the seed:
## no rolls.
##   godot --headless --path . -s res://bench/crime_trace_bench.gd [-- --full=40 --light=40 --offscreen=200 --rounds=50 --seed=1]

const Load := preload("res://bench/population_1_1_bench.gd")

var _full := 40
var _light := 40
var _offscreen := 200
var _rounds := 50
var _seed := 1


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1).to_int()
		match arg.get_slice("=", 0):
			"--full": _full = value
			"--light": _light = value
			"--offscreen": _offscreen = value
			"--rounds": _rounds = value
			"--seed": _seed = value
	_run.call_deferred()


func _run() -> void:
	var town := Load.build(_full, _light, _offscreen, _seed)
	var result := measure(town, _rounds)
	print(summary(result, _seed, _rounds))
	quit(0)


## Times the two queries for every agent of [param town] (built by
## [method Load.build]) over [param rounds] passes, after one untimed pass:
## [code]{agents, records, calls, deed_us, held_us, total_us, found}[/code], where the times are
## averages per agent think and [code]found[/code] counts the deeds and held goods returned.
static func measure(town: Dictionary, rounds: int) -> Dictionary:
	var load: Variant = town["load"]
	var watch: BustleCrimeWatch = load.watch
	var ids: Array[StringName] = (town["society"] as BustleSociety).agent_ids()
	var found := 0
	for id: StringName in ids:
		found += int(not watch.deed_of_item(load.items[id]).is_empty()) + watch.stolen_goods_held_by(id).size()
	var deed_usec := 0
	var held_usec := 0
	for round: int in rounds:
		for id: StringName in ids:
			var item: StringName = load.items[id]
			var start := Time.get_ticks_usec()
			watch.deed_of_item(item)
			var mid := Time.get_ticks_usec()
			watch.stolen_goods_held_by(id)
			held_usec += Time.get_ticks_usec() - mid
			deed_usec += mid - start
	var calls := maxi(rounds * ids.size(), 1)
	return {"agents": ids.size(), "records": watch.records().size(), "calls": calls,
		"deed_us": float(deed_usec) / calls, "held_us": float(held_usec) / calls,
		"total_us": float(deed_usec + held_usec) / calls, "found": found}


## The one line it prints.
static func summary(result: Dictionary, world_seed: int, rounds: int) -> String:
	return "crime trace bench: %d agents, %d records, seed %d, %d rounds, Godot %s: deed_of_item %.2f µs, stolen_goods_held_by %.2f µs, both %.2f µs a think (found %d)" % [
		result["agents"], result["records"], world_seed, rounds, Engine.get_version_info()["string"],
		result["deed_us"], result["held_us"], result["total_us"], result["found"]]
