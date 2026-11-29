# Copyright (c) 2026 Corey Patrick Jones (github.com/Trusdan)
extends GutTest

## Moving the Wyrd bridge to another Wyrd release changes BustleWyrdBridge.WYRD_VERSION. The public
## API check reports a new x.y.z value of it as a note, the same rule as BustleInfo.VERSION. A changed
## name or type, or a value that isn't x.y.z, still breaks. Fixtures: tests/api/fixtures/.

const ApiDiff := preload("res://tools/public_api/api_diff.gd")
const FIXTURES := "res://tests/api/fixtures/"


static func _base() -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURES + "manifest_base.json"))
	var manifest: Dictionary = data if data is Dictionary else {}
	manifest["addons"] = ["bustle", "bustle_wyrd"]
	manifest["frozen"]["BustleWyrdBridge"] = {"addon": "bustle_wyrd",
		"path": "addons/bustle_wyrd/bustle_wyrd_bridge.gd", "kind": "class", "extends": "RefCounted",
		"purpose": "The Wyrd bridge.", "methods": {}, "properties": {}, "hooks": {}, "signals": {}, "save": {},
		"constants": {"WYRD_VERSION": "const WYRD_VERSION = \"1.0.1\"", "OTHER": "const OTHER = \"1.0.1\""}}
	return manifest


## The base manifest with the bridge's constant [param name] set to [param line].
static func _with(name: String, line: String) -> Dictionary:
	var current := _base()
	current["frozen"]["BustleWyrdBridge"]["constants"][name] = line
	return current


func test_a_new_wyrd_pin_is_a_note() -> void:
	var result := ApiDiff.compare(_base(), _with("WYRD_VERSION", "const WYRD_VERSION = \"1.0.2\""), null)
	assert_true(ApiDiff.passes(result))
	assert_eq(result["breaking"], [])
	assert_eq(result["notes"], ["BustleWyrdBridge.WYRD_VERSION: Wyrd bridge pin changed (1.0.1 -> 1.0.2)"])


func test_any_new_x_y_z_wyrd_pin_is_a_note() -> void:
	for value: String in ["1.0.0", "1.1.0", "2.0.0", "10.20.30"]:
		var result := ApiDiff.compare(_base(), _with("WYRD_VERSION", "const WYRD_VERSION = \"%s\"" % value), null)
		assert_true(ApiDiff.passes(result), value)
		assert_eq(result["notes"], ["BustleWyrdBridge.WYRD_VERSION: Wyrd bridge pin changed (1.0.1 -> %s)" % value])


func test_a_wyrd_pin_that_isnt_x_y_z_still_breaks() -> void:
	for value: String in ["1.0", "one", "1.0.2-rc1", "v1.0.2", ""]:
		var line: String = "const WYRD_VERSION = \"%s\"" % value
		var result := ApiDiff.compare(_base(), _with("WYRD_VERSION", line), null)
		assert_false(ApiDiff.passes(result), line)
		assert_eq(result["notes"], [], line)


func test_a_wyrd_pin_of_another_type_still_breaks() -> void:
	for line: String in ["const WYRD_VERSION = 102", "const WYRD_VERSION = &\"1.0.2\"", "const WYRD_VERSION = \"1.0.2\" # x"]:
		var result := ApiDiff.compare(_base(), _with("WYRD_VERSION", line), null)
		assert_false(ApiDiff.passes(result), line)
		assert_eq(result["notes"], [], line)
		assert_eq((result["breaking"] as Array).size(), 1, line)


func test_a_renamed_wyrd_pin_still_breaks() -> void:
	var current := _base()
	var constants: Dictionary = current["frozen"]["BustleWyrdBridge"]["constants"]
	constants.erase("WYRD_VERSION")
	constants["WYRD_RELEASE"] = "const WYRD_RELEASE = \"1.0.2\""
	var result := ApiDiff.compare(_base(), current, null)
	assert_false(ApiDiff.passes(result))
	assert_string_starts_with(str(result["breaking"][0]), "BustleWyrdBridge.WYRD_VERSION: removed")


func test_another_constant_of_the_bridge_still_breaks() -> void:
	var result := ApiDiff.compare(_base(), _with("OTHER", "const OTHER = \"1.0.2\""), null)
	assert_false(ApiDiff.passes(result))
	assert_eq(result["notes"], [])
	assert_eq(result["breaking"], ["BustleWyrdBridge.OTHER: signature changed\n    was: const OTHER = \"1.0.1\"\n    now: const OTHER = \"1.0.2\""])
