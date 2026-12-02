extends CharacterBody3D
## The ranger: Quaternius Male_Ranger outfit + the base character's head (tools/make_head.py),
## animated with both Universal Animation Libraries (CharacterRig). WASD walks relative to the
## camera, Shift jogs, Alt sprints, Space jumps.
## The director can drive it along a fixed route instead (the "tour"), which is what renders use,
## so the default and finished takes get identical movement frame for frame.

@export var walk_speed := 1.45
@export var jog_speed := 3.4
@export var sprint_speed := 5.6
@export var jump_velocity := 4.2
@export var gravity := 12.0
@export var turn_rate := 9.0
## Natural ground speed of each clip (m/s at speed_scale 1), so feet don't skate.
@export var walk_clip_speed := 1.45
@export var jog_clip_speed := 3.4
@export var sprint_clip_speed := 5.6

@onready var model: Node3D = $Model
@onready var anim: AnimationPlayer = $Model/Anim

var cam_yaw := 0.0  # set by the camera rig, for camera-relative input
var route: PackedVector3Array = []
var route_i := 0
var route_speed := 0.0
var _current := ""
var _vy := 0.0
var _air := false

signal route_finished


func _ready() -> void:
	CharacterRig.bind_to($Model/Ranger/Armature/Skeleton3D, $Model/Head)
	CharacterRig.add_libraries(anim)
	_play("Idle", 0.0)


func start_route(points: PackedVector3Array, speed: float) -> void:
	route = points
	route_i = 0
	route_speed = speed


func _physics_process(delta: float) -> void:
	var dir := Vector3.ZERO
	var speed := 0.0
	if route_i < route.size():
		var to := route[route_i] - global_position
		to.y = 0.0
		if to.length() < 0.25:
			route_i += 1
			if route_i >= route.size():
				route_finished.emit()
		else:
			dir = to.normalized()
			speed = route_speed
	elif not Engine.get_meta("sart3d_automated", false):
		var inp := Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
		if inp.length() > 0.0:
			dir = (Basis(Vector3.UP, cam_yaw) * Vector3(inp.x, 0, inp.y)).normalized()
			speed = walk_speed
			if Input.is_physical_key_pressed(KEY_SHIFT):
				speed = jog_speed
			if Input.is_physical_key_pressed(KEY_ALT):
				speed = sprint_speed
		if Input.is_physical_key_pressed(KEY_SPACE) and not _air:
			_air = true
			_vy = jump_velocity
			_play("Jump_Start", 0.1)
	var target_v := dir * speed
	velocity.x = move_toward(velocity.x, target_v.x, 12.0 * delta)
	velocity.z = move_toward(velocity.z, target_v.z, 12.0 * delta)
	velocity.y = 0.0
	move_and_slide()
	if _air:
		_vy -= gravity * delta
		global_position.y += _vy * delta
		if global_position.y <= 0.0 and _vy < 0.0:
			_air = false
			_vy = 0.0
			_current = ""
	if not _air:
		global_position.y = 0.0
	var flat := Vector2(velocity.x, velocity.z)
	if flat.length() > 0.05:
		var want := atan2(velocity.x, velocity.z)
		model.rotation.y = lerp_angle(model.rotation.y, want, 1.0 - exp(-turn_rate * delta))
	var v := flat.length()
	if _air:
		if _vy < 1.5:
			_play("Jump", 0.2)
		anim.speed_scale = 1.0
	elif v > (jog_speed + sprint_speed) * 0.5:
		_play("Sprint", 0.25)
		anim.speed_scale = v / sprint_clip_speed
	elif v > (walk_speed + jog_speed) * 0.5:
		_play("Jog_Fwd", 0.25)
		anim.speed_scale = v / jog_clip_speed
	elif v > 0.15:
		_play("Walk", 0.25)
		anim.speed_scale = clampf(v / walk_clip_speed, 0.5, 1.4)
	else:
		_play("Idle", 0.3)
		anim.speed_scale = 1.0


func _play(clip: String, blend: float) -> void:
	if _current != clip:
		_current = clip
		anim.play(clip, blend)
