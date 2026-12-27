extends RefCounted

# Headless smoke test for main/battle scenes, MatchSession modes, and DedicatedServer.

func run() -> Dictionary:
	var passed := 0
	var failed := 0

	var main_packed: PackedScene = load("res://scenes/main.tscn")
	if main_packed != null:
		print("  [PASS] res://scenes/main.tscn loads cleanly")
		passed += 1
		var main_inst := main_packed.instantiate()
		if main_inst != null:
			print("  [PASS] main.tscn instantiates cleanly")
			passed += 1
			main_inst.free()
		else:
			print("  [FAIL] main.tscn instantiate() returned null")
			failed += 1
	else:
		print("  [FAIL] res://scenes/main.tscn failed to load")
		failed += 1

	var battle_packed: PackedScene = load("res://scenes/battle_3d.tscn")
	if battle_packed != null:
		print("  [PASS] res://scenes/battle_3d.tscn loads cleanly")
		passed += 1
		var battle_inst := battle_packed.instantiate()
		if battle_inst != null:
			print("  [PASS] battle_3d.tscn instantiates cleanly")
			passed += 1
			battle_inst.free()
		else:
			print("  [FAIL] battle_3d.tscn instantiate() returned null")
			failed += 1
	else:
		print("  [FAIL] res://scenes/battle_3d.tscn failed to load")
		failed += 1

	var session_script: GDScript = load("res://scripts/net/match_session.gd")
	if session_script != null:
		print("  [PASS] match_session.gd loads cleanly")
		passed += 1
	else:
		print("  [FAIL] match_session.gd failed to load")
		failed += 1

	var ds_script: GDScript = load("res://scripts/net/dedicated_server.gd")
	if ds_script != null:
		print("  [PASS] dedicated_server.gd loads cleanly")
		passed += 1
	else:
		print("  [FAIL] dedicated_server.gd failed to load")
		failed += 1

	return {"passed": passed, "failed": failed}
