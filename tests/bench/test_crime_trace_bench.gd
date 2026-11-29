# Copyright (c) 2026 Corey Patrick Jones (github.com/Trusdan)
extends GutTest

## The crime trace bench (bench/crime_trace_bench.gd) on a small 1.1 load town: it times the two
## lookups for every agent, finds the same deeds and held goods each run, and changes nothing. It
## is report only: no budget, not in the performance gate, and the default bench is untouched.

const Bench := preload("res://bench/crime_trace_bench.gd")
const Load := preload("res://bench/population_1_1_bench.gd")


func test_it_times_both_lookups_for_every_agent() -> void:
	var town := Load.build(4, 4, 20, 1)
	var result := Bench.measure(town, 3)
	assert_eq(result["agents"], 28)
	assert_eq(result["records"], 4, "every seventh agent's goods were stolen and sold on")
	assert_eq(result["calls"], 3 * 28)
	assert_eq(result["found"], 8, "each of the four deeds, and each of those goods held by the buyer")
	for key: String in ["deed_us", "held_us", "total_us"]:
		assert_true(result[key] is float and is_finite(result[key]) and result[key] >= 0.0, key)
	assert_almost_eq(result["total_us"], result["deed_us"] + result["held_us"], 1e-6)


func test_the_same_town_finds_the_same_and_reading_changes_nothing() -> void:
	var town := Load.build(4, 4, 20, 1)
	var watch: BustleCrimeWatch = town["load"].watch
	var before := watch.export_state()
	var first := Bench.measure(town, 2)
	assert_eq(watch.export_state(), before, "the lookups only read")
	assert_eq(Bench.measure(Load.build(4, 4, 20, 1), 2)["found"], first["found"])


func test_the_summary_line() -> void:
	var line := Bench.summary({"agents": 28, "records": 4, "calls": 84, "deed_us": 1.5, "held_us": 20.25,
		"total_us": 21.75, "found": 8}, 1, 3)
	assert_string_starts_with(line, "crime trace bench: 28 agents, 4 records, seed 1, 3 rounds, Godot ")
	assert_string_ends_with(line, "deed_of_item 1.50 µs, stolen_goods_held_by 20.25 µs, both 21.75 µs a think (found 8)")
