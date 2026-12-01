# Copyright (c) 2026 Corey Patrick Jones (github.com/Trusdan)
extends GutTest

## BustleInputs.is_valid_input() remembers each key's answer. A key's answer depends only on the key
## (the families and health names are constants), so the remembered answer is always the checked
## one: on the first call, on every later call, and after the memory fills up and starts again.

const KEYS: Array[StringName] = [
	&"need.food", &"need.sleep", &"trait.sociability", &"opinion.agent_a", &"memory.theft.recent",
	&"distance.well", &"schedule.work", &"role.smith", &"fact.has_trade_target", &"time.night",
	&"threat.near", &"health", &"health.pain", &"health.needs_care", &"mood",
	&"", &"need", &"need.", &"need..food", &"need.Food", &"need.food-2", &"needs.food", &"health.fever",
	&"health.pain.extra", &"mood.low", &"fact.has trade", &"food.need", &".need", &"trait.a.b.c_9",
]


func test_every_answer_is_the_checked_one_first_and_later() -> void:
	for round: int in 3:
		for key: StringName in KEYS:
			assert_eq(BustleInputs.is_valid_input(key), BustleInputs._check_input(key), "%s, round %d" % [key, round])


func test_the_answers_themselves() -> void:
	for round: int in 2:
		assert_true(BustleInputs.is_valid_input(&"need.food"))
		assert_true(BustleInputs.is_valid_input(&"health.needs_care"))
		assert_true(BustleInputs.is_valid_input(&"mood"))
		assert_false(BustleInputs.is_valid_input(&"need.Food"), "upper case")
		assert_false(BustleInputs.is_valid_input(&"health.fever"), "not a health name")
		assert_false(BustleInputs.is_valid_input(&"need"), "no name")


func test_the_memory_is_bounded_and_starting_again_changes_no_answer() -> void:
	var limit: int = BustleInputs._VALID_CACHE_SIZE
	var wrong := 0
	var largest := 0
	for i: int in limit + 100:
		var valid := i % 3 != 0
		var key := StringName("fact.key_%d" % i) if valid else StringName("bad key %d" % i)
		if BustleInputs.is_valid_input(key) != valid:
			wrong += 1
		largest = maxi(largest, BustleInputs._valid_cache.size())
	assert_eq(wrong, 0, "every answer right while the memory fills and starts again")
	assert_true(largest <= limit, "never more than %d keys remembered (at most %d)" % [limit, largest])
	for key: StringName in KEYS:
		assert_eq(BustleInputs.is_valid_input(key), BustleInputs._check_input(key), "after starting again: %s" % key)
