extends Node
## Runs takes. Live: keys below. Renders: command-line args after `--`, e.g.
##   godot --path . --position 0,0 res://scenes/finished.tscn -- --shot=hero --still=E:/x.png
##   godot --path . --position 0,0 --write-movie x.avi --fixed-fps 60 res://scenes/default.tscn -- --shot=tour --frames=900
##   godot --path . --position 0,0 --write-movie r/f.png --fixed-fps 60 res://scenes/finished.tscn -- --scene=p1_sun
##
##   --shot=hero|follow|orbit|close|tour  camera move (tour = the ranger walks the lane, camera follows)
##   --still=PATH       save one PNG at --still-frame (default 150, lets TAA/SDFGI settle) and quit
##   --frames=N         quit after N frames (Movie Maker takes)
##   --tricks=all|none|sun,sky,...  finished scene only (see look.gd)
##   --perf=early|optimised  the finished scene's performance profile (look.gd PERF)
##   --hold=SECONDS     tour: stand still this long before walking (default 1.5)
##   --cam=x,y,z,lx,ly,lz  a fixed inspection camera at x,y,z looking at lx,ly,lz
##   --scene=NAME       a timeline from --scenes (default res://demo_scenes/scenes.json, written by
##                      tools/build_scenes.py from the edit's cut): it starts `warm` seconds before the
##                      scene's first cut second, fires each event on its cut second and quits at its end.
##                      Writes logs/NAME.json (first_cut_frame, frames, events) beside the project.
##
## Keys: C next camera, T walk the tour, R back to the start, F12 save a still to user://,
## H show/hide the help + trick list (never visible in renders unless pressed).

const START := Vector3(0.0, 0.0, 17.0)
const TOUR := [Vector3(0.3, 0, 12.0), Vector3(-0.5, 0, 6.0), Vector3(0.4, 0, 0.0), Vector3(-0.2, 0, -5.0),
	Vector3(-1.2, 0, -9.5), Vector3(-2.4, 0, -12.6)]
const TOUR_SPEED := 1.45

@export var player_path: NodePath
@export var rig_path: NodePath

var player: CharacterBody3D
var rig: Node3D
var look: Node
var args := {}
var frame := 0
var still_path := ""
var still_frame := 150
var quit_frame := -1
var hold := 1.5
var _tour_pending := false
var _help: Label
var _fps_label: Label
var _fps_t := 0.0
# timeline
var scene_name := ""
var scene_t0 := 0.0        # cut second of the first rendered frame
var events: Array = []
var ev_i := 0
var realtime := false
var _rt_start := 0
var _log_events: Array = []


func _ready() -> void:
	player = get_node(player_path)
	rig = get_node(rig_path)
	look = get_node_or_null("../../Look")
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	# Renders ignore the keyboard: the Godot window takes focus when it opens, so keys typed in
	# another window would otherwise toggle tricks or walk the ranger mid-take.
	if args.has("still") or args.has("frames") or args.has("scene"):
		Engine.set_meta("sart3d_automated", true)
	still_path = args.get("still", "")
	still_frame = int(args.get("still-frame", "150"))
	quit_frame = int(args.get("frames", "-1"))
	hold = float(args.get("hold", "1.5"))
	_reset()
	match args.get("shot", ""):
		"hero":
			rig.set_mode(rig.Mode.HERO)
			_tour_pending = true
		"follow":
			rig.set_mode(rig.Mode.FOLLOW)
		"orbit":
			rig.set_mode(rig.Mode.ORBIT)
		"close":
			rig.set_mode(rig.Mode.CLOSE)
		"tour":
			rig.set_mode(rig.Mode.FOLLOW)
			_tour_pending = true
	if args.has("cam"):
		var v: PackedFloat64Array = args.cam.split_floats(",")
		rig.hero_from = Vector3(v[0], v[1], v[2])
		rig.hero_to = rig.hero_from
		rig.hero_look = Vector3(v[3], v[4], v[5])
		rig.set_mode(rig.Mode.HERO)
	_build_help()
	if args.has("scene"):
		_load_scene(args.scene)


# ------------------------------------------------------------------ timeline

func _load_scene(name: String) -> void:
	var path: String = args.get("scenes", "res://demo_scenes/scenes.json")
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(all.has(name), "no scene " + name)
	var sc: Dictionary = all[name]
	scene_name = name
	realtime = sc.get("realtime", false)
	scene_t0 = float(sc.start) - float(sc.get("warm", 1.5))
	quit_frame = int(round((float(sc.end) - scene_t0) * 60.0))
	events = sc.get("events", [])
	events.sort_custom(func(a, b): return float(a.t) < float(b.t))
	if look and sc.has("tricks"):
		look.set_spec(sc.tricks)
	if look and sc.has("perf"):
		look.set_perf(sc.perf)
	for e in sc.get("setup", []):
		_fire(e)
	_rt_start = Time.get_ticks_usec()
	print("[sart3d] scene %s: cut %.2f-%.2f, %d frames, %d events" % [name, scene_t0, float(sc.end), quit_frame, events.size()])


func _cut_time() -> float:
	if realtime:
		return scene_t0 + (Time.get_ticks_usec() - _rt_start) / 1e6
	return scene_t0 + frame / 60.0


func _fire(e: Dictionary) -> void:
	var v = e.get("v")
	match e.get("do", ""):
		"tricks":
			look.set_spec(v)
		"trick":
			look.set_trick(e.name, v)
		"perf":
			look.set_perf(v)
		"debug":
			look.set_debug(v)
		"sun_angle":
			look.sun_angle(float(v))
		"sun_warm":
			look.sun_warm(float(v))
		"fill":
			look.set_fill(v)
		"mist_early":
			look.set_mist_early(v)
		"cam":
			rig.cam_to(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]), float(e.get("ease", 0.0)))
		"follow":
			rig.follow_distance = float(e.get("distance", 4.2))
			rig.follow_height = float(e.get("height", 1.55))
			rig.pitch = deg_to_rad(float(e.get("pitch", -12.0)))
			rig.yaw = deg_to_rad(float(e.get("yaw", 180.0)))
			rig.set_mode(rig.Mode.FOLLOW)
		"orbit":
			rig.orbit_center = Vector3(v[0], v[1], v[2])
			rig.orbit_radius = float(e.get("radius", 17.0))
			rig.orbit_height = float(e.get("height", 6.5))
			rig.orbit_deg_per_sec = float(e.get("speed", 4.0))
			rig.orbit_start_deg = float(e.get("start", 20.0))
			rig.set_mode(rig.Mode.ORBIT)
		"place":
			player.route = PackedVector3Array()
			player.velocity = Vector3.ZERO
			player.global_position = Vector3(v[0], 0.0, v[1])
			player.model.rotation.y = deg_to_rad(float(v[2]))
		"walk":
			var pts := PackedVector3Array()
			for p in v:
				pts.append(Vector3(p[0], 0.0, p[1]))
			player.start_route(pts, float(e.get("speed", TOUR_SPEED)))
		"tour":
			_start_tour()
		"ranger":
			player.visible = v
		"fps":
			_fps_label.visible = v
	_log_events.append({"t": e.get("t", scene_t0), "frame": frame, "do": e.get("do", "")})


func _physics_process(_delta: float) -> void:
	if _tour_pending and frame >= int(hold * Engine.physics_ticks_per_second):
		_tour_pending = false
		player.start_route(PackedVector3Array(TOUR), TOUR_SPEED)


func _reset() -> void:
	player.global_position = START
	player.velocity = Vector3.ZERO
	player.route = PackedVector3Array()
	player.model.rotation.y = PI
	rig.yaw = PI
	rig._snap = true


func _start_tour() -> void:
	_reset()
	player.start_route(PackedVector3Array(TOUR), TOUR_SPEED)


func _process(delta: float) -> void:
	if scene_name != "":
		var ct := _cut_time()
		while ev_i < events.size() and float(events[ev_i].t) <= ct:
			_fire(events[ev_i])
			ev_i += 1
	frame += 1
	if _fps_label and _fps_label.visible:
		_fps_t += delta
		if _fps_t >= 0.25:
			_fps_t = 0.0
			var fps := Engine.get_frames_per_second()
			_fps_label.text = "%d FPS   %.1f ms" % [fps, 1000.0 / maxf(fps, 1.0)]
	if still_path != "" and frame == still_frame:
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(still_path)
		print("[sart3d] still ", still_path)
		get_tree().quit()
	var done := quit_frame > 0 and frame >= quit_frame
	if realtime and scene_name != "":
		done = _cut_time() >= scene_t0 + quit_frame / 60.0
	if done:
		if scene_name != "":
			var dir := ProjectSettings.globalize_path("res://").path_join("../logs")
			DirAccess.make_dir_recursive_absolute(dir)
			var f := FileAccess.open(dir.path_join(scene_name + ".json"), FileAccess.WRITE)
			f.store_string(JSON.stringify({"scene": scene_name, "first_cut_frame": int(round(scene_t0 * 60.0)),
				"frames": frame, "realtime": realtime, "events": _log_events}, " "))
			f.close()
		print("[sart3d] frames %d, %d fps now, %.1f ms process" % [frame, Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
		get_tree().quit()


func _unhandled_input(e: InputEvent) -> void:
	if Engine.get_meta("sart3d_automated", false) or not (e is InputEventKey and e.pressed and not e.echo):
		return
	match e.physical_keycode:
		KEY_C:
			rig.set_mode((rig.mode + 1) % 4)
		KEY_T:
			_start_tour()
		KEY_R:
			_reset()
		KEY_H:
			_help.visible = not _help.visible
		KEY_F:
			_fps_label.visible = not _fps_label.visible
		KEY_F12:
			var p := "user://still_%d.png" % Time.get_ticks_msec()
			get_viewport().get_texture().get_image().save_png(p)
			print("[sart3d] saved ", ProjectSettings.globalize_path(p))


func _build_help() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_help = Label.new()
	_help.position = Vector2(24, 20)
	_help.add_theme_font_size_override("font_size", 20)
	_help.add_theme_color_override("font_outline_color", Color.BLACK)
	_help.add_theme_constant_override("outline_size", 6)
	_help.visible = false
	layer.add_child(_help)
	# The live frame-rate readout (F, or the "fps" event): Godot's own Engine.get_frames_per_second().
	_fps_label = Label.new()
	_fps_label.position = Vector2(1380, 24)
	_fps_label.add_theme_font_size_override("font_size", 46)
	_fps_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_fps_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_fps_label.add_theme_constant_override("outline_size", 12)
	_fps_label.visible = false
	layer.add_child(_fps_label)


func help_text(extra: String) -> void:
	if _help:
		_help.text = ("%s\nWASD walk  Shift jog  RMB mouse look  Q/E swing  wheel zoom\n" +
			"C camera (%s)  T tour  R reset  F fps  F12 still  H hide\n%s") % [
			get_tree().current_scene.name, ["hero", "follow", "orbit", "close", "cam"][rig.mode], extra]
