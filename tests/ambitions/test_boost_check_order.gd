# Copyright (c) 2026 Corey Patrick Jones (github.com/Trusdan)
extends GutTest

## BustleAmbitions.boost() reads the ambitions project setting last instead of in the middle. Every
## check it moved past only reads, so the boost must be the old one for every goal and option: with
## no ambition, a targeted and an untargeted one, locked by the agent or by the host's callable,
## switched off, a goal that's never boosted, a template switched off, the setting switched off, and
## after a save and load. The host's lock callable is still asked exactly when it was. The old
## boost is kept below as the reference.

const GOALS: Array[StringName] = [&"work", &"train", &"trade", &"visit", &"converse", &"steal", &"eat", &""]
const OPTIONS: Array[StringName] = [&"", &"agent_b", &"agent_c"]

var _config: BustleAmbitionConfig
var _ambitions: BustleAmbitions
var _setting: Variant


func before_each() -> void:
	_setting = ProjectSettings.get_setting(BustleAmbitionConfig.SETTING, true)
	_config = BustleAmbitionConfig.new()
	_config.find(&"learn_trade").enabled = true
	_ambitions = BustleAmbitions.new(&"agent_a", _config)


func after_each() -> void:
	ProjectSettings.set_setting(BustleAmbitionConfig.SETTING, _setting)


# The old boost, with the setting read before the template.
func _old_boost(ambitions: BustleAmbitions, goal_id: StringName, option_id: StringName) -> float:
	var active := ambitions.active()
	if active.is_empty() or ambitions._locked or (ambitions.is_locked.is_valid() and bool(ambitions.is_locked.call(ambitions.agent_id))) \
			or not ambitions.enabled or not BustleAmbitionConfig.allowed() or ambitions.config.never_boost.has(goal_id):
		return 1.0
	var def := ambitions.config.find(StringName(active["id"]))
	if def == null or not def.enabled or not def.boosts.has(goal_id):
		return 1.0
	var target := str(active.get("target", ""))
	if def.target_input != &"" and (target == "" or String(option_id) != target):
		return 1.0
	var mult := def.boosts[goal_id]
	return mult if is_finite(mult) and mult >= 0.0 else 1.0


func _set_active(id: String, target: String = "") -> void:
	assert_true(_ambitions.import_state({"active": {"id": id, "since": 0, "progress": 0.0, "target": target,
		"last_target": ""}, "completed": {}}), "%s set" % id)


func _all_match(what: String) -> void:
	for setting: bool in [true, false]:
		ProjectSettings.set_setting(BustleAmbitionConfig.SETTING, setting)
		for goal: StringName in GOALS:
			for option: StringName in OPTIONS:
				var old := _old_boost(_ambitions, goal, option)
				assert_eq(_ambitions.boost(goal, option), old, "%s, setting %s: %s / %s" % [what, setting, goal, option])
	ProjectSettings.set_setting(BustleAmbitionConfig.SETTING, _setting)


func test_no_ambition() -> void:
	_all_match("no ambition")


func test_each_kind_of_ambition() -> void:
	for spec: Array in [["get_promoted", ""], ["learn_trade", "crafts"], ["court_someone", "agent_b"],
			["court_someone", ""], ["settle_feud", "agent_c"], ["leave_settlement", ""], ["open_business", ""], ["save_money", ""]]:
		_set_active(spec[0], spec[1])
		_all_match("%s %s" % spec)


func test_switched_off_never_boosted_and_template_off() -> void:
	_set_active("get_promoted")
	_ambitions.enabled = false
	_all_match("ambitions switched off")
	_ambitions.enabled = true
	_config.never_boost.append(&"work")
	_all_match("work never boosted")
	_config.find(&"get_promoted").enabled = false
	_all_match("the template switched off")


func test_locked_by_the_host_and_its_callable_asked_as_before() -> void:
	_set_active("learn_trade", "crafts")
	var asked := [0]
	var locked := [false]
	_ambitions.is_locked = func(_agent: StringName) -> bool:
		asked[0] += 1
		return locked[0]
	for state: bool in [false, true]:
		locked[0] = state
		for goal: StringName in GOALS:
			asked[0] = 0
			var boost := _ambitions.boost(goal, &"")
			var times: int = asked[0]
			var old := _old_boost(_ambitions, goal, &"")
			assert_eq(boost, old, "locked %s: %s" % [state, goal])
			assert_eq(times, 1, "the callable asked once, as before: %s" % goal)


func test_the_same_after_a_save_and_load() -> void:
	_set_active("court_someone", "agent_b")
	var loaded := BustleAmbitions.new(&"agent_a", _config)
	assert_true(loaded.import_state(_ambitions.export_state().duplicate(true)), "loaded")
	_ambitions = loaded
	_all_match("after save and load")
