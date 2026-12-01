# Copyright (c) 2026 Corey Patrick Jones (github.com/Trusdan)
extends GutTest

## BustleUtilityScorer.sort() leaves a list alone when it is already in strict order, and otherwise
## sorts it as before. Either way the result must be exactly what sorting with the old comparator
## gives, object for object: lists in order, reversed, shuffled, with ties, with a NaN score, and
## longer than the 16 elements a short sort handles alone. The lists are built by formula: no rolls.


# The comparator sort() used before, kept here as the reference.
static func _old_sort(candidates: Array[BustleCandidate]) -> void:
	candidates.sort_custom(func(a: BustleCandidate, b: BustleCandidate) -> bool:
		if a.band != b.band:
			return a.band > b.band
		if a.selection_score != b.selection_score:
			return a.selection_score > b.selection_score
		if a.goal_id != b.goal_id:
			return String(a.goal_id) < String(b.goal_id)
		return String(a.option_id) < String(b.option_id))


static func _candidate(goal: String, option: String, band: int, score: float) -> BustleCandidate:
	var out := BustleCandidate.new()
	out.goal_id = StringName(goal)
	out.option_id = StringName(option)
	out.band = band
	out.selection_score = score
	out.raw_score = score
	return out


# [param count] candidates: bands, scores and ids from fixed formulas over [param salt]. With
# [param ties], every third repeats the one before it (same band, score, goal and option).
static func _list(count: int, salt: int, ties: bool = false) -> Array[BustleCandidate]:
	var out: Array[BustleCandidate] = []
	for i: int in count:
		if ties and i % 3 == 2:
			var twin: BustleCandidate = out[i - 1]
			out.append(_candidate(String(twin.goal_id), String(twin.option_id), twin.band, twin.selection_score))
			continue
		var k := (i * 7 + salt * 13) % 29
		out.append(_candidate("goal_%02d" % (k % 11), "opt_%d" % (k % 4), (k % 3) * 10, float(k % 5) * 0.25))
	return out


func _same_order(list: Array[BustleCandidate], what: String) -> void:
	var by_old := list.duplicate()
	var by_new := list.duplicate()
	_old_sort(by_old)
	BustleUtilityScorer.sort(by_new)
	var same := by_old.size() == by_new.size()
	for i: int in mini(by_old.size(), by_new.size()):
		same = same and is_same(by_old[i], by_new[i])
	assert_true(same, what)


func test_every_shape_of_list_sorts_as_before() -> void:
	for count: int in [0, 1, 2, 3, 9, 16, 17, 40]:
		for salt: int in 4:
			var list := _list(count, salt)
			_same_order(list, "shuffled, %d, salt %d" % [count, salt])
			var sorted := list.duplicate()
			_old_sort(sorted)
			_same_order(sorted, "in order, %d, salt %d" % [count, salt])
			var reversed := sorted.duplicate()
			reversed.reverse()
			_same_order(reversed, "reversed, %d, salt %d" % [count, salt])
			_same_order(_list(count, salt, true), "with ties, %d, salt %d" % [count, salt])


func test_a_list_with_a_nan_score_sorts_as_before() -> void:
	for count: int in [3, 9, 20]:
		var list := _list(count, 1)
		list[count / 2].selection_score = NAN
		_same_order(list, "NaN in the middle, %d" % count)
		list = _list(count, 2)
		_old_sort(list)
		list[0].selection_score = NAN
		_same_order(list, "NaN first in an ordered list, %d" % count)


func test_a_list_in_strict_order_is_left_alone() -> void:
	var list := _list(12, 3)
	_old_sort(list)
	var before := list.duplicate()
	BustleUtilityScorer.sort(list)
	for i: int in list.size():
		assert_true(is_same(list[i], before[i]), "position %d" % i)


func test_what_evaluate_returns_is_unchanged() -> void:
	var library := preload("res://bench/population_bench.gd").library()
	var context := BustleScoreContext.new()
	for food: float in [0.0, 0.3, 0.7, 1.0]:
		context.inputs = {&"need.food": food, &"need.sleep": 1.0 - food, &"need.company": 0.5}
		var candidates := BustleUtilityScorer.new().evaluate(library, context, BustleScoringConfig.new())
		var copy := candidates.duplicate()
		_old_sort(copy)
		var ids: Array = candidates.map(func(c: BustleCandidate) -> StringName: return c.goal_id)
		assert_eq(ids, copy.map(func(c: BustleCandidate) -> StringName: return c.goal_id), "food %s" % food)
