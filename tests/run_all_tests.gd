extends SceneTree

# Master headless test runner for GHOSTBAND (V3 - 10 suites).
# Usage:
#   godot --headless --path . --script res://tests/run_all_tests.gd

const SUITE_PATHS: Array[String] = [
	"res://tests/test_geometry_and_move.gd",
	"res://tests/test_units_and_cards.gd",
	"res://tests/test_pipeline_and_intel.gd",
	"res://tests/test_fog_security_and_antiprobe.gd",
	"res://tests/test_network_e2e.gd",
	"res://tests/test_puzzles_replay_and_sim.gd",
	"res://tests/test_asset_integrity.gd",
	"res://tests/test_ui_chinese_and_modes.gd",
	"res://tests/test_playable_flow_2d_e2e.gd",
	"res://tests/test_vfx_cutin_and_cam2d.gd",
]

func _init() -> void:
	var total_passed := 0
	var total_failed := 0
	var suite_results: Array[Dictionary] = []

	print("=== GHOSTBAND HEADLESS TEST RUNNER ===")

	for path in SUITE_PATHS:
		if not ResourceLoader.exists(path):
			print("[FAIL] Suite missing: %s" % path)
			total_failed += 1
			suite_results.append({"path": path, "passed": 0, "failed": 1})
			continue

		var script: GDScript = load(path)
		if script == null:
			print("[FAIL] Suite failed to load: %s" % path)
			total_failed += 1
			suite_results.append({"path": path, "passed": 0, "failed": 1})
			continue

		var suite: Variant = script.new()
		if suite == null or not suite.has_method("run"):
			print("[FAIL] Suite missing run() method: %s" % path)
			total_failed += 1
			suite_results.append({"path": path, "passed": 0, "failed": 1})
			continue

		print("\n--- Running %s ---" % path.get_file())
		var result: Dictionary = suite.run()
		var p: int = int(result.get("passed", 0))
		var f: int = int(result.get("failed", 0))
		total_passed += p
		total_failed += f
		suite_results.append({"path": path, "passed": p, "failed": f})
		var tag := "PASS" if f == 0 else "FAIL"
		print("[%s] %s -> passed=%d failed=%d" % [tag, path.get_file(), p, f])

	print("\n=== SUMMARY ===")
	for sr in suite_results:
		var tag := "PASS" if int(sr["failed"]) == 0 else "FAIL"
		print("[%s] %s (%d passed, %d failed)" % [tag, String(sr["path"]).get_file(), int(sr["passed"]), int(sr["failed"])])
	print("TOTAL: %d passed, %d failed" % [total_passed, total_failed])

	quit(0 if total_failed == 0 else 1)
