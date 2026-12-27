extends RefCounted

# Suite 5: Network protocol, WSServer/WSClient, UPnP helper, DedicatedServer,
# and MatchSession script integrity checks.

var _passed := 0
var _failed := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % msg)
	else:
		_failed += 1
		print("  [FAIL] %s" % msg)

func run() -> Dictionary:
	_passed = 0
	_failed = 0

	var net_scripts: Array[String] = [
		"res://scripts/net/protocol.gd",
		"res://scripts/net/ws_server.gd",
		"res://scripts/net/ws_client.gd",
		"res://scripts/net/upnp_helper.gd",
		"res://scripts/net/dedicated_server.gd",
		"res://scripts/net/match_session.gd",
	]

	for path in net_scripts:
		var exists := ResourceLoader.exists(path)
		_check(exists, "%s exists" % path.get_file())
		if exists:
			var s: GDScript = load(path)
			_check(s != null, "%s loads cleanly" % path.get_file())

	# Check SessionMode enum values
	_check(Contracts.SessionMode.LOCAL_AI == 0, "SessionMode.LOCAL_AI == 0")
	_check(Contracts.SessionMode.ONLINE_HOST == 1, "SessionMode.ONLINE_HOST == 1")
	_check(Contracts.SessionMode.ONLINE_JOIN == 2, "SessionMode.ONLINE_JOIN == 2")

	return {"passed": _passed, "failed": _failed}
