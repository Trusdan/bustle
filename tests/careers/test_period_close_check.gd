# Copyright (c) 2026 Corey Patrick Jones (github.com/Trusdan)
extends GutTest

## BustleCareers.update_in_period() stops before reading the next day's schedule while that day
## can't have closed yet (before its midnight). A day closes at its midnight or at the end of its
## last work block, whichever is later, so this never skips a day that has closed. Two identical
## worlds check it: one asked every 15 minutes, which mostly takes the early stop; one asked only
## once each day has surely closed, which never does. They must give the same reviews and the same
## saved state, with a day shift and with a night shift that ends after midnight, across periods,
## and after one world is saved and loaded mid-day. Fixed moods and attendance: no rolls.

const DAY := 1440
const DAYS := 12


func _rank(id: StringName) -> BustleCareerRank:
	var rank := BustleCareerRank.new()
	rank.id = id
	rank.wage = 10
	rank.review_days = 3
	var busy := BustleCareerPeriod.new()
	busy.review_days = 2
	busy.promote_if = 0.9
	rank.periods = {&"busy": busy}
	return rank


func _routine(start: int, end: int) -> BustleScheduleDef:
	var block := BustleScheduleBlock.new()
	block.activity = &"work"
	block.start_minute = start
	block.end_minute = end
	var day := BustleScheduleDay.new()
	day.blocks.append(block)
	var routine := BustleScheduleDef.new()
	routine.day = day
	return routine


# A world with one agent on a career whose shift runs [param start] to [param end]:
# {roster, careers}.
func _world(start: int, end: int) -> Dictionary:
	var table := BustleRoleTable.new()
	table.holders = {&"clerk": &"agent_a"}
	var jobs := BustleRoleSchedules.new()
	jobs.schedules = {&"clerk": _routine(start, end)}
	jobs.employers = {&"clerk": &"firm"}
	var roster := BustleScheduleRoster.new(BustleRolesPort.new(table), jobs)
	roster.add_agent(&"agent_a")
	var crafts := BustleSkillDef.new()
	crafts.id = &"crafts"
	var skills := BustleSkills.new([crafts] as Array[BustleSkillDef])
	skills.set_level(&"agent_a", &"crafts", 6.0)
	var ports := BustlePorts.new()
	ports.skills = skills
	var def := BustleCareerDef.new()
	def.id = &"office"
	def.role = &"clerk"
	def.skill = &"crafts"
	def.activity = &"work"
	def.ranks = [_rank(&"junior"), _rank(&"senior"), _rank(&"chief")]
	var careers := BustleCareers.new([def] as Array[BustleCareerDef], roster, ports)
	assert_true(careers.assign(&"agent_a", &"office", &"junior", 0))
	return {"roster": roster, "careers": careers, "def": def, "ports": ports}


static func _mood(day: int) -> BustleMood:
	var mood := BustleMood.new()
	mood.mood = float((day * 37) % 100)
	return mood


static func _period(day: int) -> StringName:
	return &"busy" if (day / 4) % 2 == 1 else &""


# Runs both worlds through [constant DAYS] days of the shift [param start]..[param end] and compares
# them; with [param reload], the every-15-minutes world is saved and loaded at noon on day 5. Each
# world is told the mood and period of the day of the minute it asks at.
func _compare_worlds(start: int, end: int, reload: bool) -> void:
	var often := _world(start, end)
	var once := _world(start, end)
	var by_often: Array[Dictionary] = []
	var by_once: Array[Dictionary] = []
	var length := end - start if end > start else end - start + DAY
	for day: int in DAYS:
		for world: Dictionary in [often, once]:
			if day % 5 != 3:
				(world["roster"] as BustleScheduleRoster).schedule_of(&"agent_a").attend(day * DAY + start + day % 3 * 20, &"work")
		for minute: int in range(day * DAY, (day + 1) * DAY, 15):
			var careers: BustleCareers = often["careers"]
			by_often.append_array(careers.update_in_period(&"agent_a", minute, _period(minute / DAY), _mood(minute / DAY)))
			if reload and day == 5 and minute == day * DAY + 720:
				var loaded := BustleCareers.new([often["def"]] as Array[BustleCareerDef], often["roster"], often["ports"])
				assert_true(loaded.import_state(JSON.parse_string(JSON.stringify(careers.export_state()))), "loaded")
				often["careers"] = loaded
		# A minute after the day has surely closed: its midnight, or the end of a shift past it.
		var late := maxi((day + 1) * DAY, day * DAY + start + length) + 1
		by_once.append_array((once["careers"] as BustleCareers).update_in_period(&"agent_a", late, _period(late / DAY), _mood(late / DAY)))
	var finish := (DAYS + 2) * DAY
	by_often.append_array((often["careers"] as BustleCareers).update_in_period(&"agent_a", finish, _period(DAYS), _mood(DAYS)))
	by_once.append_array((once["careers"] as BustleCareers).update_in_period(&"agent_a", finish, _period(DAYS), _mood(DAYS)))
	assert_eq(by_often, by_once, "the same reviews, at the same minutes")
	assert_gt(by_once.size(), 2, "enough reviews to mean something")
	assert_eq((often["careers"] as BustleCareers).export_state(), (once["careers"] as BustleCareers).export_state(),
		"the same saved state")


func test_a_day_shift_asked_every_15_minutes_or_once_a_day() -> void:
	_compare_worlds(480, 960, false)


func test_a_night_shift_that_ends_after_midnight() -> void:
	_compare_worlds(1320, 120, false)


func test_the_same_after_a_save_and_load_mid_day() -> void:
	_compare_worlds(480, 960, true)
	_compare_worlds(1320, 120, true)


func test_a_night_shift_day_closes_only_after_the_shift() -> void:
	var world := _world(1320, 120)
	var careers: BustleCareers = world["careers"]
	for day: int in 3:
		(world["roster"] as BustleScheduleRoster).schedule_of(&"agent_a").attend(day * DAY + 1320, &"work")
	assert_eq(careers.update_in_period(&"agent_a", 3 * DAY + 119, &"", _mood(1)), [] as Array[Dictionary],
		"day 2's shift runs to 02:00 on day 3: not closed yet")
	var reviews := careers.update_in_period(&"agent_a", 3 * DAY + 120, &"", _mood(1))
	assert_eq(reviews.size(), 1, "closed at 02:00: three days, one review")
	assert_eq(int(reviews[0]["at"]), 3 * DAY)
