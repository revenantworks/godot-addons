extends GutTest
## Every feature of the guide can be tried in the demo. demo_coverage.json gives
## each feature heading of README.md ("## ...") what to try in the demo, the
## words of demo.gd that do it ("uses") and the tests that prove it ("proof"). A
## new heading with no entry, an entry whose heading is gone, a "uses" the demo
## no longer has or a proof that does not exist fails here. A feature the demo
## cannot show says why in "outside_demo" instead, and still names a proof.

## The headings of README.md that are not features: how to install, use and
## check the addon, and its reference parts.
const NOT_FEATURES: Array[String] = ["Install", "Use", "The demo", "Tokens", "API", "Limits",
		"Checking it yourself", "Licence"]
## The heading that explains the move from the addon's old name starts so.
const MOVING_FROM := "Coming from "
## The features the demo cannot show. Each needs a reason in its entry.
const OUTSIDE_DEMO: Array[String] = ["From C#"]

var _tests := (get_script() as Script).resource_path.get_base_dir()
var _addon := _tests.get_base_dir()


func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


func _entries() -> Array:
	var all: Variant = JSON.parse_string(_text(_tests + "/demo_coverage.json"))
	return all if all is Array else []


func _features() -> Array[String]:
	var out: Array[String] = []
	for m in RegEx.create_from_string("(?m)^## (.+)$").search_all(_text(_addon + "/README.md")):
		var heading := m.get_string(1).strip_edges()
		if not NOT_FEATURES.has(heading) and not heading.begins_with(MOVING_FROM):
			out.append(heading)
	return out


func test_every_feature_of_the_guide_has_a_demo_entry() -> void:
	var features := _features()
	assert_gt(features.size(), 15, "the guide's headings can be read")
	var named: Array[String] = []
	for e in _entries():
		named.append(String(e.get("feature", "")))
	for f in features:
		assert_true(named.has(f), "no demo entry for the feature '%s'" % f)
	for n in named:
		assert_true(features.has(n), "the entry '%s' names no heading of the guide" % n)
		assert_eq(named.count(n), 1, "one entry for '%s'" % n)


func test_every_entry_says_what_to_try_and_the_demo_still_does_it() -> void:
	var demo := _text(_addon + "/demo/demo.gd")
	assert_gt(demo.length(), 1000, "the demo can be read")
	for e in _entries():
		var f := String(e.get("feature", ""))
		if OUTSIDE_DEMO.has(f):
			assert_gt(String(e.get("outside_demo", "")).length(), 20, "why '%s' is not in the demo" % f)
			continue
		assert_false(e.has("outside_demo"), "'%s' is not on the list of features outside the demo" % f)
		assert_gt(String(e.get("try", "")).length(), 20, "what to try for '%s'" % f)
		var uses: Array = e.get("uses", [])
		assert_false(uses.is_empty(), "what in demo.gd shows '%s'" % f)
		for u in uses:
			assert_true(demo.contains(String(u)), "demo.gd no longer has '%s' for '%s'" % [u, f])


func test_every_entry_names_tests_that_exist_and_one_drives_the_demo() -> void:
	for e in _entries():
		var f := String(e.get("feature", ""))
		var proofs: Array = e.get("proof", [])
		assert_false(proofs.is_empty(), "no proof for '%s'" % f)
		var in_demo := false
		for p in proofs:
			var file := String(p).get_slice("::", 0)
			var name := String(p).get_slice("::", 1)
			assert_true(String(p).contains("::") and _text(_tests + "/" + file).contains("\nfunc %s() -> void:" % name),
					"%s does not exist" % p)
			in_demo = in_demo or file.begins_with("test_demo")
		if not OUTSIDE_DEMO.has(f):
			assert_true(in_demo, "no demo test proves '%s'" % f)
