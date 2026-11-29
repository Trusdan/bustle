# Copyright (c) 2026 Corey Patrick Jones (github.com/Trusdan)
extends GutTest

## The get_promoted ambition template with the careers module filling its facts: assigned only with a
## career that has a next rank (the next rank's skill minimum isn't needed yet); completed on each
## granted promotion; moot at the top rank or once the career or the role is lost; taken again for the
## next rank after the cooldown; untargeted work and train boosts. Nothing is random.

const DAY := 1440
const START := 480
const END := 960

var _roles: BustleRolesPort
var _roster: BustleScheduleRoster
var _skills: BustleSkills
var _careers: BustleCareers
var _ambitions: BustleAmbitions
var _diligent: BustlePersonality
var _events: Array = []


func _rank(id: StringName, wage: int, min_skill: float = 0.0) -> BustleCareerRank:
	var rank := BustleCareerRank.new()
	rank.id = id
	rank.wage = wage
	rank.min_skill = min_skill
	rank.review_days = 3
	return rank


func _routine() -> BustleScheduleDef:
	var block := BustleScheduleBlock.new()
	block.activity = &"work"
	block.start_minute = START
	block.end_minute = END
	var day := BustleScheduleDay.new()
	day.blocks.append(block)
	var routine := BustleScheduleDef.new()
	routine.day = day
	return routine


func _mood(value: float) -> BustleMood:
	var mood := BustleMood.new()
	mood.mood = value
	return mood


# A library of only get_promoted, as shipped.
func _only_get_promoted() -> BustleAmbitionConfig:
	var config := BustleAmbitionConfig.new()
	config.templates = [config.find(&"get_promoted")] as Array[BustleAmbitionDef]
	return config


func before_each() -> void:
	var table := BustleRoleTable.new()
	table.holders = {&"clerk": &"agent_a", &"porter": &"agent_b"}
	_roles = BustleRolesPort.new(table)
	var jobs := BustleRoleSchedules.new()
	jobs.schedules = {&"clerk": _routine(), &"porter": _routine()}
	jobs.employers = {&"clerk": &"firm", &"porter": &"firm"}
	_roster = BustleScheduleRoster.new(_roles, jobs)
	_roster.add_agent(&"agent_a")
	_roster.add_agent(&"agent_b")
	var crafts := BustleSkillDef.new()
	crafts.id = &"crafts"
	_skills = BustleSkills.new([crafts] as Array[BustleSkillDef])
	var ports := BustlePorts.new()
	ports.skills = _skills
	var track := BustleCareerDef.new()
	track.id = &"office"
	track.role = &"clerk"
	track.skill = &"crafts"
	track.activity = &"work"
	track.ranks = [_rank(&"junior", 8), _rank(&"senior", 15), _rank(&"chief", 25, 8.0)]
	_careers = BustleCareers.new([track] as Array[BustleCareerDef], _roster, ports)
	_diligent = BustlePersonality.new()
	_diligent.set_slider(&"diligence", 90.0)
	_ambitions = BustleAmbitions.new(&"agent_a", _only_get_promoted())
	_events = []
	_ambitions.ambition_started.connect(func(_a: StringName, id: StringName, _i: Dictionary) -> void: _events.append([id, "started"]))
	_ambitions.ambition_completed.connect(func(_a: StringName, id: StringName, _i: Dictionary) -> void: _events.append([id, "completed"]))
	_ambitions.ended_moot.connect(func(_a: StringName, id: StringName, fact: StringName) -> void: _events.append([id, fact]))


# Puts agent_a on the office track at [param rank] with crafts at [param skill].
func _start(rank: StringName, skill: float) -> void:
	_skills.set_level(&"agent_a", &"crafts", skill)
	assert_true(_careers.assign(&"agent_a", &"office", rank, 0))


# Works agent_a's days [param from] to [param from] + [param count] − 1 at [param mood].
func _days(from: int, count: int, mood: float) -> void:
	for day: int in range(from, from + count):
		_roster.schedule_of(&"agent_a").attend(day * DAY + START, &"work")
		_careers.update(&"agent_a", (day + 1) * DAY, _mood(mood))


# The ambitions update at [param now], with the facts the careers module fills for [param id].
func _tick(now: int, ambitions: BustleAmbitions = _ambitions, id: StringName = &"agent_a") -> Dictionary:
	var facts := {}
	_careers.fill_inputs(id, facts)
	return ambitions.update(now, _diligent, facts)


func test_the_shipped_template() -> void:
	var def := BustleAmbitionConfig.new().find(&"get_promoted")
	assert_true(def.enabled, "in the default library, switched on")
	assert_eq(def.requires, [&"has_promotion_path"] as Array[StringName])
	assert_eq(def.done_fact, &"promotion_granted")
	assert_eq(def.moot_facts, [&"role_lost", &"no_promotion_path"] as Array[StringName])
	assert_eq(def.boosts, {&"work": 1.5, &"train": 2.0} as Dictionary[StringName, float])
	assert_eq(def.progress_input, &"", "no progress input")
	assert_eq(def.target_input, &"", "untargeted")
	assert_eq(def.weights, {&"diligence": 1.0, &"boldness": 0.4} as Dictionary[StringName, float], "weights unchanged")


func test_the_path_facts_follow_the_career() -> void:
	var facts := {}
	_careers.fill_inputs(&"agent_b", facts)
	assert_eq(facts, {&"has_promotion_path": false, &"no_promotion_path": true}, "a job with no career has no path")
	_start(&"junior", 5.0)
	assert_true(_careers.has_promotion_path(&"agent_a"))
	_careers.fill_inputs(&"agent_a", facts)
	assert_eq(facts, {&"has_promotion_path": true, &"no_promotion_path": false}, "a reused dictionary is overwritten")
	assert_true(_careers.assign(&"agent_a", &"office", &"senior", 0))
	assert_true(_careers.has_promotion_path(&"agent_a"), "chief's skill minimum doesn't count for the path")
	_skills.set_level(&"agent_a", &"crafts", 9.0)
	assert_true(_careers.assign(&"agent_a", &"office", &"chief", 0))
	assert_false(_careers.has_promotion_path(&"agent_a"), "the top rank")
	assert_false(_careers.has_promotion_path(&"nobody"))


func test_assigned_with_a_career_that_has_a_next_rank() -> void:
	_start(&"junior", 5.0)
	assert_eq(_tick(0).get("id"), "get_promoted")
	assert_eq(_events, [[&"get_promoted", "started"]])


func test_a_job_with_no_career_is_not_eligible() -> void:
	var porter := BustleAmbitions.new(&"agent_b", _only_get_promoted())
	assert_eq(_roster.job_of(&"agent_b"), &"porter", "agent_b has a job")
	assert_eq(_tick(0, porter, &"agent_b"), {}, "but no career, so no promotion to aim for")
	var facts := {"has_role": true}
	assert_eq(porter.update(0, _diligent, facts), {}, "a host's has_role alone isn't enough")


func test_the_next_ranks_skill_minimum_isnt_needed_to_be_assigned_but_stalls_the_grant() -> void:
	_start(&"senior", 5.0)
	assert_eq(_tick(0).get("id"), "get_promoted", "chief needs skill 8; the agent has 5")
	_days(0, 3, 90.0)
	assert_eq(_careers.rank_of(&"agent_a"), &"senior", "the review was good, but the grant still needs the skill")
	assert_eq(_tick(3 * DAY).get("id"), "get_promoted", "still active: stalled, not moot")
	_skills.set_level(&"agent_a", &"crafts", 8.0)
	_days(3, 3, 90.0)
	assert_eq(_careers.rank_of(&"agent_a"), &"chief")
	_tick(6 * DAY)
	assert_eq(_events, [[&"get_promoted", "started"], [&"get_promoted", "completed"]])


func test_completed_on_a_granted_promotion() -> void:
	_start(&"junior", 5.0)
	_tick(0)
	_days(0, 3, 90.0)
	assert_eq(_careers.rank_of(&"agent_a"), &"senior")
	assert_eq(_tick(3 * DAY), {}, "completed; in its cooldown, nothing else in this library")
	assert_eq(_events, [[&"get_promoted", "started"], [&"get_promoted", "completed"]])
	assert_eq(_ambitions.export_state()["completed"], {"get_promoted": 3 * DAY})


func test_after_the_cooldown_it_is_taken_again_for_the_next_rank() -> void:
	_start(&"junior", 5.0)
	_tick(0)
	_days(0, 3, 90.0)
	_tick(3 * DAY)
	_days(3, 7, 50.0)
	assert_eq(_careers.rank_of(&"agent_a"), &"senior", "steady reviews since")
	assert_eq(_tick(10 * DAY - 1), {}, "a minute short of the cooldown")
	assert_eq(_tick(10 * DAY).get("id"), "get_promoted", "again, now toward chief")
	assert_eq(_events.count([&"get_promoted", "started"]), 2)


func test_a_promotion_to_the_top_rank_completes_it_and_it_isnt_taken_again() -> void:
	_start(&"senior", 9.0)
	_tick(0)
	_days(0, 3, 90.0)
	assert_eq(_careers.rank_of(&"agent_a"), &"chief")
	_tick(3 * DAY)
	assert_eq(_events, [[&"get_promoted", "started"], [&"get_promoted", "completed"]], "done is checked before moot")
	_days(3, 9, 50.0)
	assert_eq(_tick(12 * DAY), {}, "past the cooldown, but there is no rank above chief")


func test_moot_at_the_top_rank() -> void:
	_start(&"senior", 9.0)
	_tick(0)
	assert_true(_careers.assign(&"agent_a", &"office", &"chief", DAY), "the host moves it to the top")
	assert_eq(_tick(DAY), {})
	assert_eq(_events, [[&"get_promoted", "started"], [&"get_promoted", &"no_promotion_path"]])
	assert_eq(_ambitions.export_state()["completed"], {}, "moot isn't completion: no cooldown")


func test_moot_when_the_career_ends() -> void:
	_start(&"junior", 5.0)
	_tick(0)
	assert_true(_careers.end(&"agent_a"))
	assert_eq(_tick(DAY), {})
	assert_eq(_events, [[&"get_promoted", "started"], [&"get_promoted", &"no_promotion_path"]])


func test_moot_when_the_role_is_lost() -> void:
	_start(&"junior", 5.0)
	_tick(0)
	_roles.set_holder(&"clerk", &"")
	assert_eq(_careers.career_of(&"agent_a"), &"", "the career goes with the role")
	assert_eq(_tick(DAY), {})
	assert_eq(_events, [[&"get_promoted", "started"], [&"get_promoted", &"no_promotion_path"]])


func test_a_hosts_role_lost_still_ends_it() -> void:
	_start(&"junior", 5.0)
	_tick(0)
	var facts := {}
	_careers.fill_inputs(&"agent_a", facts)
	facts[&"role_lost"] = true
	_ambitions.update(DAY, _diligent, facts)
	assert_eq(_events, [[&"get_promoted", "started"], [&"get_promoted", &"role_lost"]])


func test_an_already_assigned_ambition_that_no_longer_fits_ends_moot() -> void:
	var saved := {"active": {"id": "get_promoted", "since": 0, "progress": 0.0, "target": "", "last_target": ""},
		"completed": {}}
	assert_true(_ambitions.import_state(saved), "an ambition assigned under the old rule, with no career")
	assert_eq(_tick(DAY), {})
	assert_eq(_events, [[&"get_promoted", &"no_promotion_path"]])


func test_work_and_train_are_boosted_toward_any_option() -> void:
	_start(&"junior", 5.0)
	_tick(0)
	assert_eq(_ambitions.boost(&"work"), 1.5)
	assert_eq(_ambitions.boost(&"train"), 2.0)
	assert_eq(_ambitions.boost(&"train", &"any_trainer"), 2.0, "untargeted")
	assert_eq(_ambitions.boost(&"trade"), 1.0)


func test_the_same_run_twice() -> void:
	_start(&"junior", 5.0)
	var first: Array = []
	for day in 14:
		_days(day, 1, 90.0 if day < 3 else 50.0)
		first.append(_tick((day + 1) * DAY))
	before_each()
	_start(&"junior", 5.0)
	var second: Array = []
	for day in 14:
		_days(day, 1, 90.0 if day < 3 else 50.0)
		second.append(_tick((day + 1) * DAY))
	assert_eq(second, first)
