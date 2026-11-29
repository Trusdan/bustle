# Copyright (c) 2026 Corey Patrick Jones (github.com/Trusdan)
class_name BustleAmbitionConfig
extends Resource

## The ambition library and its numbers, for [BustleAmbitions]. A starting point, not tuning: a host
## sets its own, and turns templates off with [member BustleAmbitionDef.enabled].

## The project setting a developer or a test turns ambitions off with (default on). It isn't a
## game option.
const SETTING := "bustle/simulation/ambitions"

## The templates.
@export var templates: Array[BustleAmbitionDef] = default_templates()
## After a template is completed, how long (game days) before the same agent can be given it again.
## Only after completion: an ambition that ends moot can be given again at once.
@export var cooldown_days: float = 7.0
## Goals an ambition never boosts, whatever its table says: theft stays with the crime module, and
## no aim makes anyone pick a fight.
@export var never_boost: Array[StringName] = [&"steal", &"insult", &"quarrel", &"fight", &"attack"]
## Courting: the least opinion of someone to court them.
@export var like_line: float = 60.0
## Relationship kinds that make someone family, so never courted.
@export var family_kinds: Array[StringName] = [&"family", &"kin", &"parent", &"child", &"sibling", &"spouse", &"partner"]


## The default library, with its circumstance, input and fact names:
## [br]- [code]save_money[/code]: greed 1.0, diligence 0.4, greed at least 50; done when
## [code]wallet[/code] reaches 2000 (abstract units: the host sets real amounts).
## [br]- [code]get_promoted[/code]: diligence 1.0, boldness 0.4; needs [code]has_promotion_path[/code]
## (a career with a next rank; the next rank's skill minimum isn't needed yet); done on each
## [code]promotion_granted[/code]; moot on [code]role_lost[/code] or [code]no_promotion_path[/code]
## (the top rank, or the career lost). [BustleCareers] fills all three career facts.
## [br]- [code]court_someone[/code]: sociability 1.0, boldness 0.3; needs
## [code]has_court_target[/code]; done when [code]court_opinion[/code] reaches 75 and
## [code]court_friend[/code] holds; moot on [code]court_target_gone[/code].
## [br]- [code]settle_feud[/code]: honesty 1.0, sociability 0.4; needs [code]has_rival[/code];
## done when [code]rival_opinion[/code] reaches 50 and [code]rival_cleared[/code] holds, or on
## [code]feud_settled[/code]; moot on [code]rival_gone[/code].
## [br]- [code]leave_settlement[/code]: curiosity 0.8, boldness 0.6, greed −0.3; done on
## [code]left_settlement[/code]; moot on [code]cannot_leave[/code].
## [br]- [code]learn_trade[/code] (off by default, [code]enabled[/code] false; experimental): curiosity
## 1.0, diligence 0.4, curiosity at least 50; needs [code]has_trade_target[/code]; done when
## [code]skill_level[/code] reaches 5 (of a skill's default top level, 20), or on
## [code]trade_learned[/code]; moot on [code]trade_skill_gone[/code] or [code]trade_unlearnable[/code];
## the skill is kept from [code]trade_skill[/code] ([member BustleAmbitionDef.subject_input]).
## [BustleTradeTargets] fills these from the installed skills.
## [br]- [code]open_business[/code] (off by default, [code]enabled[/code] false; experimental): greed
## 1.0, boldness 0.4, greed at least 50; needs [code]can_open_business[/code]; done on
## [code]business_opened[/code]; moot on [code]cannot_open_business[/code]. All three are the host's
## facts: Bustle opens no business, takes no money and assigns no property.
## [br]Boosts: saving and promotion ×1.5 to [code]work[/code] (saving ×1.3 to [code]trade[/code],
## promotion ×2 to [code]train[/code], toward any option);
## courting ×2 to [code]visit[/code], [code]converse[/code] and [code]gift[/code] toward the one
## courted ([code]court_target[/code]); settling ×2 to [code]help[/code], [code]gift[/code] and
## [code]converse[/code] toward the rival ([code]rival[/code]); leaving ×1.5 to [code]explore[/code];
## learning a trade ×1.5 to [code]work[/code] and ×2 to [code]train[/code], toward any option;
## opening a business ×1.5 to [code]work[/code] and ×1.3 to [code]trade[/code], toward any option.
static func default_templates() -> Array[BustleAmbitionDef]:
	var save := BustleAmbitionDef.make(&"save_money", {&"greed": 1.0, &"diligence": 0.4}, [], &"wallet", 2000.0)
	save.min_sliders = {&"greed": 50.0}
	save.boosts = {&"work": 1.5, &"trade": 1.3}
	var promote := BustleAmbitionDef.make(&"get_promoted", {&"diligence": 1.0, &"boldness": 0.4}, [&"has_promotion_path"])
	promote.done_fact = &"promotion_granted"
	promote.moot_facts = [&"role_lost", &"no_promotion_path"]
	promote.boosts = {&"work": 1.5, &"train": 2.0}
	var court := BustleAmbitionDef.make(&"court_someone", {&"sociability": 1.0, &"boldness": 0.3}, [&"has_court_target"],
		&"court_opinion", 75.0)
	court.done_facts = [&"court_friend"]
	court.moot_facts = [&"court_target_gone"]
	court.boosts = {&"visit": 2.0, &"converse": 2.0, &"gift": 2.0}
	court.target_input = &"court_target"
	var feud := BustleAmbitionDef.make(&"settle_feud", {&"honesty": 1.0, &"sociability": 0.4}, [&"has_rival"],
		&"rival_opinion", 50.0)
	feud.done_facts = [&"rival_cleared"]
	feud.done_fact = &"feud_settled"
	feud.moot_facts = [&"rival_gone"]
	feud.boosts = {&"help": 2.0, &"gift": 2.0, &"converse": 2.0}
	feud.target_input = &"rival"
	var leave := BustleAmbitionDef.make(&"leave_settlement", {&"curiosity": 0.8, &"boldness": 0.6, &"greed": -0.3})
	leave.done_fact = &"left_settlement"
	leave.moot_facts = [&"cannot_leave"]
	leave.boosts = {&"explore": 1.5}
	var learn := BustleAmbitionDef.make(&"learn_trade", {&"curiosity": 1.0, &"diligence": 0.4}, [&"has_trade_target"],
		&"skill_level", 5.0)
	learn.enabled = false
	learn.min_sliders = {&"curiosity": 50.0}
	learn.done_fact = &"trade_learned"
	learn.moot_facts = [&"trade_skill_gone", &"trade_unlearnable"]
	learn.boosts = {&"work": 1.5, &"train": 2.0}
	learn.subject_input = &"trade_skill"
	var business := BustleAmbitionDef.make(&"open_business", {&"greed": 1.0, &"boldness": 0.4}, [&"can_open_business"])
	business.enabled = false
	business.min_sliders = {&"greed": 50.0}
	business.done_fact = &"business_opened"
	business.moot_facts = [&"cannot_open_business"]
	business.boosts = {&"work": 1.5, &"trade": 1.3}
	return [save, promote, court, feud, leave, learn, business]


## True unless a developer or a test turned [constant SETTING] off.
static func allowed() -> bool:
	return bool(ProjectSettings.get_setting(SETTING, true))


## The template with [param id], or null.
func find(id: StringName) -> BustleAmbitionDef:
	for def: BustleAmbitionDef in templates:
		if def.id == id:
			return def
	return null
