class_name UnitAnim3D
extends Node

var _target: Node3D
var _def_id: String = ""
var _base_pos: Vector3 = Vector3.ZERO
var _time: float = 0.0
var _is_dead: bool = false

func setup(target: Node3D, def_id: String) -> void:
	_target = target
	_def_id = def_id
	if _target != null:
		_base_pos = _target.position

func _process(delta: float) -> void:
	if _target == null or _is_dead:
		return
	_time += delta
	# Subtle alive motion for drone / radar units
	if _def_id == "SUP-02":
		_target.position.y = _base_pos.y + sin(_time * 2.8) * 0.035
	elif _def_id == "RCN-01" or _def_id == "DEF-03" or _def_id == "DEF-02":
		_target.rotation.y = sin(_time * 0.9) * 0.14

func play_move_hop(to_pos: Vector3, duration: float = 0.24) -> void:
	if _target == null:
		return
	var start: Vector3 = _target.position
	_base_pos = to_pos
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		if _target == null:
			return
		var p: Vector3 = start.lerp(to_pos, t)
		p.y += sin(t * PI) * 0.28
		_target.position = p
	, 0.0, 1.0, duration)

func play_recoil(dir: Vector3 = Vector3.BACK) -> void:
	if _target == null:
		return
	var orig: Vector3 = _target.position
	var kick: Vector3 = orig + dir.normalized() * 0.12
	var tw := create_tween()
	tw.tween_property(_target, "position", kick, 0.06)
	tw.tween_property(_target, "position", orig, 0.14)

func play_stagger() -> void:
	if _target == null:
		return
	var orig: Vector3 = _target.position
	var tw := create_tween()
	tw.tween_property(_target, "position", orig + Vector3(0.08, 0.0, 0.0), 0.05)
	tw.tween_property(_target, "position", orig + Vector3(-0.08, 0.0, 0.0), 0.05)
	tw.tween_property(_target, "position", orig, 0.08)

func play_death_collapse() -> void:
	if _target == null or _is_dead:
		return
	_is_dead = true
	var tw := create_tween()
	tw.tween_property(_target, "rotation_degrees:z", 82.0, 0.28)
	tw.parallel().tween_property(_target, "scale", Vector3(0.85, 0.25, 0.85), 0.28)
