# Copyright (c) 2026 Corey Patrick Jones (github.com/Trusdan)
extends GutTest
## deed_of_item() and stolen_goods_held_by() read the crime watch's records through an index by
## item. They must give exactly what a scan of every record by id gives: the same records, in the
## same order, after thefts, goods passed on, used up and registered again, deeds found and
## recovered, pruning, and save and load. The reference scan below is the lookups as they were
## before the index. A fixed script of steps drives it: nothing is random.

const AGENTS := 6
const ITEMS := 8
const STEPS := 72

var _society: BustleSociety
var _crime: BustleCrime
var _watch: BustleCrimeWatch
var _checks := 0
var _hits := 0


func before_each() -> void:
	_society = BustleSociety.new(3)
	_society.register_archetype(&"villager", BustleGoalLibrary.new())
	for i: int in AGENTS:
		_society.add_agent(_agent(i), &"villager").area = &"far"
	_crime = BustleCrime.new(_society)
	_watch = _new_watch()
	for i: int in ITEMS:
		assert_true(_society.ports.property.register(_item(i), _agent(i % AGENTS), _place(i)))
	_checks = 0
	_hits = 0


func _new_watch() -> BustleCrimeWatch:
	var watch := BustleCrimeWatch.new(_crime)
	# Thefts at the first place are seen by the last agent, unless it's the thief: those are
	# witnessed thefts, not deeds.
	watch.perceives = func(agent: StringName, thief: StringName, place: StringName) -> bool:
		return place == _place(0) and agent == _agent(AGENTS - 1) and thief != agent
	return watch


static func _agent(i: int) -> StringName:
	return StringName("agent_%d" % i)


static func _item(i: int) -> StringName:
	return StringName("item_%d" % i)


static func _place(i: int) -> StringName:
	return StringName("place_%d" % (i % 3))


# The reference: the earliest open deed of [param item], scanning every record by id.
func _deed_by_scan(watch: BustleCrimeWatch, item: StringName) -> Dictionary:
	if item == &"":
		return {}
	for row: Dictionary in watch.records():
		if StringName(row["item"]) == item and bool(row["deed"]) and int(row["found_at"]) < 0 \
				and not row.has("recovered_at"):
			return row
	return {}


# The reference: every record of goods [param agent] holds and wasn't stolen from, by id.
func _held_by_scan(watch: BustleCrimeWatch, agent: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if agent == &"":
		return out
	for row: Dictionary in watch.records():
		if StringName(row["owner_id"]) != agent and not row.has("recovered_at") \
				and _society.ports.property.owner_of(StringName(row["item"])) == agent:
			out.append(row)
	return out


# Both lookups against the scan, for every agent and item, the empty id and an unknown one.
func _match_scan(watch: BustleCrimeWatch, step: String) -> void:
	var agents: Array[StringName] = [&"", &"nobody"]
	var items: Array[StringName] = [&"", &"unknown"]
	for i: int in AGENTS:
		agents.append(_agent(i))
	for i: int in ITEMS:
		items.append(_item(i))
	for agent: StringName in agents:
		var expected := _held_by_scan(watch, agent)
		assert_eq(watch.stolen_goods_held_by(agent), expected, "%s: held by %s" % [step, agent])
		_hits += expected.size()
		_checks += 1
	for item: StringName in items:
		var expected := _deed_by_scan(watch, item)
		assert_eq(watch.deed_of_item(item), expected, "%s: deed of %s" % [step, item])
		_hits += int(not expected.is_empty())
		_checks += 1


# The agent number of [param id].
static func _index(id: StringName) -> int:
	return String(id).trim_prefix("agent_").to_int()


# One step of the fixed script.
func _step(k: int) -> String:
	var property := _society.ports.property
	var item := _item(k % ITEMS)
	var owner := property.owner_of(item)
	match k % 6:
		0, 3:
			if owner == &"":
				property.register(item, _agent(k % AGENTS), _place(k))
				owner = property.owner_of(item)
			var thief := _agent((_index(owner) + 1 + k % 4) % AGENTS)
			assert_true(_crime.record_theft(thief, owner, item, {"place": _place(k + k / 6), "at": k * 60}))
			property.transfer(item, owner, thief)
			return "theft %d" % k
		1:
			if owner != &"":
				property.transfer(item, owner, _agent((_index(owner) + 2) % AGENTS))
			return "passed on %d" % k
		2:
			var rows := _watch.records()
			if not rows.is_empty():
				var row: Dictionary = rows[k % rows.size()]
				var back := StringName(row["item"])
				if k % 4 == 2 and property.owner_of(back) != &"":
					property.transfer(back, property.owner_of(back), StringName(row["owner_id"]))
				_watch.notice_losses(StringName(row["owner_id"]), StringName(row["place"]), k * 60)
			return "losses noticed %d" % k
		4:
			if k % 12 == 4:
				property.remove(item)
				return "used up %d" % k
			if owner != &"":
				property.transfer(item, owner, _agent((_index(owner) + 3) % AGENTS))
			return "passed on %d" % k
		_:
			if k % 18 == 5:
				_watch.prune(k * 60 - 600)
				return "pruned %d" % k
			_reload()
			return "saved and loaded %d" % k


# Saves the watch and loads it into a new one, which takes over.
func _reload() -> void:
	var saved := _watch.export_state()
	var loaded := _new_watch()
	assert_true(loaded.import_state(saved.duplicate(true)))
	_match_scan(loaded, "loaded, before the old watch stops")
	_crime.theft.disconnect(_watch._on_theft)
	_watch = loaded


func test_the_indexed_lookups_match_the_scan_at_every_step() -> void:
	_match_scan(_watch, "no records")
	for k: int in STEPS:
		var step := _step(k)
		_match_scan(_watch, step)
	assert_gt(_watch.records().size(), 10, "enough records to mean something")
	assert_gt(_hits, 50, "the lookups found deeds and held goods, not only empty answers")
	gut.p("%d comparisons, %d records, %d found" % [_checks, _watch.records().size(), _hits])


func test_the_same_script_twice_gives_the_same_answers() -> void:
	for k: int in STEPS:
		_step(k)
	var first := _answers()
	before_each()
	for k: int in STEPS:
		_step(k)
	assert_eq(_answers(), first)


func test_a_save_with_its_records_out_of_order_loads_the_same() -> void:
	for k: int in 30:
		_step(k)
	var saved := _watch.export_state()
	var shuffled: Dictionary = saved.duplicate(true)
	var rows: Array = shuffled["records"]
	rows.reverse()
	var loaded := _new_watch()
	assert_true(loaded.import_state(shuffled))
	assert_eq(loaded.export_state(), saved, "saved in id order again")
	_match_scan(loaded, "loaded from reversed records")
	for i: int in AGENTS:
		assert_eq(loaded.stolen_goods_held_by(_agent(i)), _watch.stolen_goods_held_by(_agent(i)))
	for i: int in ITEMS:
		assert_eq(loaded.deed_of_item(_item(i)), _watch.deed_of_item(_item(i)))


func test_a_refused_load_keeps_the_index() -> void:
	for k: int in 12:
		_step(k)
	var before := _answers()
	assert_false(_watch.import_state({"next_id": 1, "records": [{"id": 5}]}), "malformed")
	assert_eq(_answers(), before, "nothing changed")
	_match_scan(_watch, "after a refused load")


func test_an_item_whose_records_are_all_pruned_leaves_the_index() -> void:
	assert_true(_crime.record_theft(_agent(1), _agent(0), _item(0), {"place": _place(1), "at": 0}), "a deed")
	assert_eq(_watch.notice_losses(_agent(0), _place(1), 10), [] as Array[int], "the goods never left: recovered")
	assert_eq(_watch.deed_of_item(_item(0)), {}, "a recovered deed isn't open")
	assert_eq(_watch.prune(1000).size(), 1)
	assert_false(_watch._by_item.has(_item(0)), "the item has no records left, so it leaves the index")
	assert_true(_crime.record_theft(_agent(2), _agent(0), _item(0), {"place": _place(1), "at": 2000}))
	assert_true(_society.ports.property.transfer(_item(0), _agent(0), _agent(2)))
	assert_eq(int(_watch.deed_of_item(_item(0))["id"]), 2, "a later theft of the same item is traced")
	assert_eq(_watch.stolen_goods_held_by(_agent(2)).size(), 1)
	_match_scan(_watch, "after pruning and a new theft")


# Every answer of both lookups, for every agent and item.
func _answers() -> Array:
	var out: Array = []
	for i: int in AGENTS:
		out.append(_watch.stolen_goods_held_by(_agent(i)))
	for i: int in ITEMS:
		out.append(_watch.deed_of_item(_item(i)))
	return out
