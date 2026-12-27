extends RefCounted

# Suite 6: Puzzles metadata, ReplayRecorder, and AI / BatchSimulator checks.

var _passed := 0
var _failed := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % msg)
	else:
		_failed += 1
		print("  [FAIL] %s" % msg)

func _load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var text := f.get_as_text()
	f.close()
	return JSON.parse_string(text)

func run() -> Dictionary:
	_passed = 0
	_failed = 0

	# Check puzzles.json has 5 puzzles
	var puz_data: Variant = _load_json("res://data/puzzles.json")
	_check(puz_data != null, "data/puzzles.json exists and parses as JSON")
	if puz_data is Dictionary:
		var count: int = puz_data.size()
		if puz_data.has("puzzles") and puz_data["puzzles"] is Array:
			count = puz_data["puzzles"].size()
		elif puz_data.has("puzzles") and puz_data["puzzles"] is Dictionary:
			count = puz_data["puzzles"].size()
		_check(count == 5, "puzzles.json contains 5 puzzles (got %d)" % count)
	elif puz_data is Array:
		_check(puz_data.size() == 5, "puzzles.json array contains 5 puzzles (got %d)" % puz_data.size())

	# Check core replay & AI scripts exist and load
	var scripts: Array[String] = [
		"res://scripts/core/replay_recorder.gd",
		"res://scripts/ai/belief_map.gd",
		"res://scripts/ai/tactical_ai.gd",
		"res://scripts/ai/batch_simulator.gd",
	]
	for path in scripts:
		var exists := ResourceLoader.exists(path)
		_check(exists, "%s exists" % path.get_file())
		if exists:
			var s: GDScript = load(path)
			_check(s != null, "%s loads cleanly" % path.get_file())

	var sim_script: GDScript = load("res://scripts/ai/batch_simulator.gd")
	if sim_script != null:
		var sim: Variant = sim_script.new()
		if sim != null and sim.has_method("run_batch"):
			var rep: Dictionary = sim.call("run_batch", 10, 2026, Contracts.AIDifficulty.HARD)
			_check(int(rep.get("crash_count", -1)) == 0, "BatchSimulator 10-match crash_count == 0 (got %d)" % int(rep.get("crash_count", -1)))
			_check(int(rep.get("matches", 0)) == 10, "BatchSimulator completed 10 matches")
			_check(float(rep.get("avg_rounds", 0.0)) > 0.0, "BatchSimulator avg_rounds > 0.0 (got %.2f)" % float(rep.get("avg_rounds", 0.0)))

	return {"passed": _passed, "failed": _failed}
