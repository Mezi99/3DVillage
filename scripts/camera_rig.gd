extends Node3D
## One camera, four moves. The same rig (and the same Camera3D, default 75 degree FOV) is in
## both scenes, so every comparison is shot from exactly the same place.
##   HERO   the establishing shot down the lane, a slow push in
##   FOLLOW third person behind the ranger (mouse or Q/E to swing, wheel to zoom)
##   ORBIT  a slow circle around the square
##   CLOSE  low and close on the ranger, for the leaf/grass/shadow detail
##   CAM    a set camera, or an eased move from one set camera to another (the director's timeline)

enum Mode { HERO, FOLLOW, ORBIT, CLOSE, CAM }

@export var mode := Mode.FOLLOW
@export var target_path: NodePath
@export var hero_from := Vector3(3.6, 1.9, 21.5)
@export var hero_to := Vector3(2.4, 1.75, 15.5)
@export var hero_look := Vector3(-1.2, 2.6, -8.0)
@export var hero_seconds := 14.0
@export var orbit_center := Vector3(0.0, 1.5, -2.0)
@export var orbit_radius := 17.0
@export var orbit_height := 6.5
@export var orbit_deg_per_sec := 4.0
@export var follow_distance := 4.2
@export var follow_height := 1.55
@export var follow_pitch_deg := -12.0

## Set by the finished scene's "lens" trick. Narrower FOV, and the follow camera backs off so
## the ranger stays the same size on screen (longer lens, flatter perspective).
@export var lens_fov := 75.0:
	set(v):
		lens_fov = v
		if is_node_ready():
			cam.fov = v

@onready var cam: Camera3D = $Camera3D

var target: Node3D
var yaw := PI  # behind the ranger, who starts facing -Z
var pitch := 0.0
var t := 0.0
var _follow_pos := Vector3.ZERO
var _snap := true
var _cam_a := Transform3D()
var _cam_b := Transform3D()
var _cam_t := 0.0
var _cam_dur := 0.0
var orbit_start_deg := 20.0


## Puts the camera at x,y,z looking at l (a set camera); with dur > 0 it eases there from where it is.
func cam_to(pos: Vector3, look: Vector3, dur := 0.0) -> void:
	var xf := Transform3D(Basis(), pos).looking_at(look, Vector3.UP)
	_cam_a = cam.global_transform if dur > 0.0 else xf
	_cam_b = xf
	_cam_t = 0.0
	_cam_dur = dur
	mode = Mode.CAM


func _ready() -> void:
	target = get_node_or_null(target_path) as Node3D
	pitch = deg_to_rad(follow_pitch_deg)
	cam.fov = lens_fov


func _lens_scale() -> float:
	return tan(deg_to_rad(75.0) * 0.5) / tan(deg_to_rad(lens_fov) * 0.5)


func set_mode(m: Mode) -> void:
	mode = m
	t = 0.0
	_snap = true


func _unhandled_input(e: InputEvent) -> void:
	if Engine.get_meta("sart3d_automated", false):
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.004
		pitch = clampf(pitch - e.relative.y * 0.003, -1.1, 0.35)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			follow_distance = maxf(1.6, follow_distance - 0.3)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			follow_distance = minf(12.0, follow_distance + 0.3)
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	t += delta
	if Input.is_physical_key_pressed(KEY_Q) and not Engine.get_meta("sart3d_automated", false):
		yaw += 1.6 * delta
	if Input.is_physical_key_pressed(KEY_E) and not Engine.get_meta("sart3d_automated", false):
		yaw -= 1.6 * delta
	match mode:
		Mode.HERO:
			var k := smoothstep(0.0, 1.0, clampf(t / hero_seconds, 0.0, 1.0))
			cam.global_transform = Transform3D(Basis(), hero_from.lerp(hero_to, k)).looking_at(hero_look, Vector3.UP)
		Mode.ORBIT:
			var a := deg_to_rad(orbit_start_deg + t * orbit_deg_per_sec)
			var p := orbit_center + Vector3(sin(a) * orbit_radius, orbit_height, cos(a) * orbit_radius)
			cam.global_transform = Transform3D(Basis(), p).looking_at(orbit_center + Vector3(0, 1.0, 0), Vector3.UP)
		Mode.CAM:
			_cam_t += delta
			var u := 1.0 if _cam_dur <= 0.0 else smoothstep(0.0, 1.0, clampf(_cam_t / _cam_dur, 0.0, 1.0))
			var q := _cam_a.basis.get_rotation_quaternion().slerp(_cam_b.basis.get_rotation_quaternion(), u)
			cam.global_transform = Transform3D(Basis(q), _cam_a.origin.lerp(_cam_b.origin, u))
		Mode.FOLLOW, Mode.CLOSE:
			if target == null:
				return
			var dist := (follow_distance if mode == Mode.FOLLOW else 2.1) * _lens_scale()
			var hgt := follow_height if mode == Mode.FOLLOW else 0.9
			var pt := pitch if mode == Mode.FOLLOW else deg_to_rad(-4.0)
			var focus := target.global_position + Vector3(0, hgt, 0)
			var back := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pt) * Vector3(0, 0, -dist)
			var want := focus + back
			_follow_pos = want if _snap else _follow_pos.lerp(want, 1.0 - exp(-6.0 * delta))
			_snap = false
			cam.global_transform = Transform3D(Basis(), _follow_pos).looking_at(focus + Vector3(0, 0.15, 0), Vector3.UP)
	if target and target.has_method("start_route"):
		target.cam_yaw = cam.global_transform.basis.get_euler().y
