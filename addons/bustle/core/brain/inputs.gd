# Copyright (c) 2026 Corey Patrick Jones (github.com/Trusdan)
class_name BustleInputs
extends RefCounted

## The fixed vocabulary of scorer inputs. An input key is a family and a name, such as
## [code]need.food[/code] or [code]trait.sociability[/code]; the families are fixed here, and the
## names within them are data. Adding a family is a reviewed code change; using one is data.
## Input values reach the scorer already normalised by whoever supplies them.

## Every family, by its prefix. [code]health[/code] stands alone or takes one of
## [constant HEALTH_NAMES]; the others take a name.
const FAMILIES: PackedStringArray = [
	"need", "trait", "opinion", "memory", "distance", "schedule", "role", "fact", "time", "health", "threat",
]
## The names [code]health[/code] takes: [code]health.pain[/code] and [code]health.needs_care[/code]
## (0 to 1, see [BustleHealthBehaviour]). Any other [code]health.[/code] key is malformed.
const HEALTH_NAMES: PackedStringArray = ["pain", "needs_care"]
## The input [code]mood[/code] the scorer's mood curves read (0 to 100). Not a family.
const MOOD := &"mood"

# How many keys [method is_valid_input] remembers before it starts again.
const _VALID_CACHE_SIZE := 4096
# Key → whether it's a well-formed input, as [method _check_input] answered.
static var _valid_cache: Dictionary[StringName, bool] = {}


## True when [param key] is a well-formed input: [code]health[/code] (alone or with one of
## [constant HEALTH_NAMES]), [code]mood[/code], or a family followed by one or more dot-separated
## names of lower-case letters, digits and underscores.
static func is_valid_input(key: StringName) -> bool:
	# The answer depends only on the key (the families and names are constants), so each key's is
	# remembered. The memory is bounded: past [constant _VALID_CACHE_SIZE] keys it starts again.
	var known: Variant = _valid_cache.get(key)
	if known != null:
		return known
	if _valid_cache.size() >= _VALID_CACHE_SIZE:
		_valid_cache.clear()
	var valid := _check_input(key)
	_valid_cache[key] = valid
	return valid


# The check [method is_valid_input] remembers the answer of.
static func _check_input(key: StringName) -> bool:
	var text := String(key)
	if text == "health" or key == MOOD:
		return true
	var parts := text.split(".")
	if parts[0] == "health":
		return parts.size() == 2 and HEALTH_NAMES.has(parts[1])
	if parts.size() < 2 or not FAMILIES.has(parts[0]):
		return false
	for part: String in parts.slice(1):
		if part.is_empty() or not _is_name(part):
			return false
	return true


static func _is_name(part: String) -> bool:
	for i in part.length():
		var c := part.unicode_at(i)
		if not ((c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c == 95):
			return false
	return true
