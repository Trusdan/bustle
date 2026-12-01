# Copyright (c) 2026 Corey Patrick Jones (github.com/Trusdan)
extends GutTest

## BustleTradeTargets.fill() reads the installed skills and the line once per call, and reuses the
## level it has just read when picking a target. It must write exactly the inputs the old fill
## wrote, for every agent: with and without passions (assigned and from personality), with a learn
## a trade ambition whose skill is or isn't installed, with a skill named in the inputs, after
## levels and the line change, and after the skills are saved and loaded. The old fill is kept
## below as the reference. Every level comes from a formula: no rolls.

const AGENTS := 12

var _skills: BustleSkills
var _config: BustleAmbitionConfig
var _trade: BustleTradeTargets
var _people: Array[BustlePersonality] = []


func before_each() -> void:
	var defs: Array[BustleSkillDef] = []
	for id: StringName in [&"crafts", &"farming", &"cooking", &"fishing"]:
		var def := BustleSkillDef.new()
		def.id = id
		defs.append(def)
	var passions: Array[BustlePassionDef] = []
	for spec: Array in [[&"crafts", &"diligence"], [&"cooking", &"curiosity"]]:
		var passion := BustlePassionDef.new()
		passion.skill = spec[0]
		passion.sliders = {spec[1]: 1.0}
		passions.append(passion)
	_skills = BustleSkills.new(defs, passions)
	_config = BustleAmbitionConfig.new()
	_config.find(&"learn_trade").enabled = true
	_trade = BustleTradeTargets.new(_skills, _config)
	_people = []
	for i: int in AGENTS:
		var person := BustlePersonality.new()
		person.set_slider(&"diligence", float((i * 37) % 101))
		person.set_slider(&"curiosity", float((i * 53 + 20) % 101))
		_people.append(person)
		for skill: StringName in _skills.skill_ids():
			_skills.set_level(_agent(i), skill, float((i * 3 + String(skill).length()) % 9))
		if i % 4 == 1:
			_skills.assign_passion(_agent(i), &"fishing")


static func _agent(i: int) -> StringName:
	return StringName("agent_%d" % i)


# --- The old fill, as it was: every check read the installed skills and the line again. ---

func _old_fill(agent: StringName, active: Dictionary, inputs: Dictionary, personality: BustlePersonality) -> void:
	var current := StringName(str(active.get("target", ""))) if active.get("id", "") == String(BustleTradeTargets.TEMPLATE) else &""
	var skill := StringName(str(inputs.get("trade_skill", "")))
	if skill == &"":
		skill = current if current != &"" else _old_target_for(agent, personality)
	inputs["has_trade_target"] = _old_qualifies(agent, skill)
	inputs["trade_skill_gone"] = current != &"" and not _trade.installed().has(current)
	if skill != &"":
		inputs["trade_skill"] = String(skill)
		inputs["skill_level"] = _trade.skills.level(agent, skill)


func _old_target_for(agent: StringName, personality: BustlePersonality) -> StringName:
	if _trade.skills is BustleSkills:
		for passion: StringName in (_trade.skills as BustleSkills).passions_of(agent, personality):
			if _old_qualifies(agent, passion):
				return passion
	var best := &""
	var best_level := 0.0
	for skill: StringName in _trade.installed():
		var level := _trade.skills.level(agent, skill)
		if _old_qualifies(agent, skill) and (best == &"" or level < best_level):
			best = skill
			best_level = level
	return best


func _old_qualifies(agent: StringName, skill: StringName) -> bool:
	return skill != &"" and _trade.installed().has(skill) and _trade.skills.level(agent, skill) < _trade.line()


# Both fills for every agent, with each kind of ambition and preset inputs.
func _all_match(what: String) -> void:
	var actives: Array[Dictionary] = [{}, {"id": "learn_trade", "target": "farming"},
		{"id": "learn_trade", "target": "sailing"}, {"id": "save_money", "target": ""}]
	var presets: Array[Dictionary] = [{}, {"trade_skill": "cooking"}, {"trade_skill": "unknown"}, {"can_open_business": true}]
	for i: int in AGENTS:
		for active: Dictionary in actives:
			for preset: Dictionary in presets:
				for personality: Variant in [_people[i], null]:
					var by_old := preset.duplicate()
					var by_new := preset.duplicate()
					_old_fill(_agent(i), active, by_old, personality)
					_trade.fill(_agent(i), active, by_new, personality)
					assert_eq(by_new, by_old, "%s: %s, %s, %s, %s" % [what, _agent(i), active, preset, personality != null])
	for i: int in AGENTS:
		assert_eq(_trade.target_for(_agent(i), _people[i]), _old_target_for(_agent(i), _people[i]), "%s: target_for %s" % [what, _agent(i)])
		for skill: StringName in [&"crafts", &"fishing", &"sailing", &""]:
			assert_eq(_trade.qualifies(_agent(i), skill), _old_qualifies(_agent(i), skill), "%s: qualifies %s %s" % [what, _agent(i), skill])


func test_the_same_inputs_as_the_old_fill() -> void:
	_all_match("as set up")


func test_the_same_after_levels_and_the_line_change() -> void:
	for i: int in AGENTS:
		_skills.set_level(_agent(i), &"crafts", float((i * 5) % 10))
	_all_match("levels changed")
	_config.find(&"learn_trade").target = 3.0
	_all_match("a lower line")
	_config.find(&"learn_trade").target = 0.0
	_all_match("a line nothing is under")
	_skills.add_def(_def(&"sailing"))
	_all_match("a skill installed")


func test_the_same_with_no_learn_trade_template() -> void:
	var kept: Array[BustleAmbitionDef] = []
	for def: BustleAmbitionDef in _config.templates:
		if def.id != &"learn_trade":
			kept.append(def)
	_config.templates = kept
	_all_match("no template: nothing qualifies")


func test_the_same_after_the_skills_save_and_load() -> void:
	var saved := _skills.export_state()
	var loaded := BustleSkills.new(_skills_defs(), _passion_defs())
	assert_true(loaded.import_state(JSON.parse_string(JSON.stringify(saved))))
	_skills = loaded
	_trade.skills = loaded
	_all_match("after save and load")


func _def(id: StringName) -> BustleSkillDef:
	var def := BustleSkillDef.new()
	def.id = id
	return def


func _skills_defs() -> Array[BustleSkillDef]:
	var out: Array[BustleSkillDef] = []
	for id: StringName in _skills.skill_ids():
		out.append(_skills.def_of(id))
	return out


func _passion_defs() -> Array[BustlePassionDef]:
	var out: Array[BustlePassionDef] = []
	for id: StringName in [&"crafts", &"cooking"]:
		out.append(_skills.passion_def_of(id))
	return out
