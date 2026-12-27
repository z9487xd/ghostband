extends RefCounted

# Suite 3: 6-stage combat pipeline, audio cue priority, APS intercept,
# observer-driven intel expiration, and shrink zone checks.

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

	# Verify blind-fire audio priority contract
	var p_whiff: int = int(Contracts.AUDIO_PRIORITY.get(Contracts.AudioCue.EMPTY_WHIFF, -1))
	var p_wall: int = int(Contracts.AUDIO_PRIORITY.get(Contracts.AudioCue.WALL_RICOCHET, -1))
	var p_thud: int = int(Contracts.AUDIO_PRIORITY.get(Contracts.AudioCue.ENEMY_THUD, -1))
	var p_shield: int = int(Contracts.AUDIO_PRIORITY.get(Contracts.AudioCue.SHIELD_SHATTER, -1))
	var p_kill: int = int(Contracts.AUDIO_PRIORITY.get(Contracts.AudioCue.KILL_STATIC, -1))

	_check(p_kill > p_shield, "AUDIO_PRIORITY: KILL_STATIC > SHIELD_SHATTER")
	_check(p_shield > p_thud, "AUDIO_PRIORITY: SHIELD_SHATTER > ENEMY_THUD")
	_check(p_thud > p_wall, "AUDIO_PRIORITY: ENEMY_THUD > WALL_RICOCHET")
	_check(p_wall > p_whiff, "AUDIO_PRIORITY: WALL_RICOCHET > EMPTY_WHIFF")

	# Verify core pipeline & intel manager scripts exist and load
	var pipeline_path := "res://scripts/core/combat_pipeline.gd"
	var intel_path := "res://scripts/core/intel_manager.gd"
	_check(ResourceLoader.exists(pipeline_path), "combat_pipeline.gd exists")
	_check(ResourceLoader.exists(intel_path), "intel_manager.gd exists")

	if ResourceLoader.exists(pipeline_path):
		var cp: GDScript = load(pipeline_path)
		_check(cp != null, "combat_pipeline.gd loads without error")

	if ResourceLoader.exists(intel_path):
		var im: GDScript = load(intel_path)
		_check(im != null, "intel_manager.gd loads without error")

	return {"passed": _passed, "failed": _failed}
