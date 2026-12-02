@tool
extends Node3D
## A villager going about their business: an outfit, a head and hair (CharacterRig), one looping
## job clip from the Universal Animation Libraries, an optional prop in a hand, and an optional
## route they walk round and round. Placed by tools/layout.gd, so the default and the finished
## scene have the same villagers doing the same thing on the same frame.

@export var outfit := "res://assets/characters/Male_Peasant.gltf"
@export var head := "res://assets/characters/Ranger_Head.gltf"
@export var hair: Array = []
@export var clip := "Idle"
@export var clip_offset := 0.0  # seconds into the clip at frame 0, so neighbours aren't in step
@export var clip_speed := 1.0
@export var prop := ""
@export var prop_bone := "hand_r"
@export var prop_xform := Transform3D.IDENTITY
## If set, the prop is placed here in the character's own space (+Z forward) on the clip's first
## pose, then follows the bone from there. Easier than working in a bone's local axes.
@export var prop_model_xform := Transform3D()
@export var use_model_xform := false
@export var route: PackedVector3Array = []
@export var walk_clip := "Walk"
@export var walk_speed := 1.2
@export var pause_clip := ""  # played for pause_time at each end of the route
@export var pause_time := 0.0
@export var repeat_gap := 0.6  # one-shot clips (watering, harvesting) start again after this
## Optional alternate base colour for the outfit (the pack ships colour variants).
@export var outfit_texture := ""

var anim: AnimationPlayer
var _model: Node3D
var _i := 1
var _pause := 0.0


func _ready() -> void:
	_model = Node3D.new()
	_model.name = "Model"
	add_child(_model)
	anim = CharacterRig.assemble(_model, outfit, head, hair)
	if outfit_texture != "":
		var tex: Texture2D = load(outfit_texture)
		for mi in _model.get_node("Body").find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
				if m and (m.resource_name == "MI_Peasant" or m.resource_name == "MI_Ranger"):
					var v := m.duplicate() as StandardMaterial3D
					v.albedo_texture = tex
					mi.set_surface_override_material(i, v)
	anim.animation_finished.connect(_on_finished)
	if prop != "":
		var skel := _model.get_node("Body/Armature/Skeleton3D") as Skeleton3D
		var att := BoneAttachment3D.new()
		att.bone_name = prop_bone
		skel.add_child(att)
		var p: Node3D = (load(prop) as PackedScene).instantiate()
		p.transform = prop_xform
		att.add_child(p)
	if route.size() > 1:
		global_position = route[0]
		_play(walk_clip, walk_speed / 1.45)
	else:
		_play(clip, clip_speed)
	anim.seek(clip_offset, true)
	if prop != "" and use_model_xform:
		var skel := _model.get_node("Body/Armature/Skeleton3D") as Skeleton3D
		var att := skel.get_child(skel.get_child_count() - 1) as BoneAttachment3D
		var bone_global := skel.global_transform * skel.get_bone_global_pose(skel.find_bone(prop_bone))
		(att.get_child(0) as Node3D).transform = bone_global.affine_inverse() * (_model.global_transform * prop_model_xform)


func _on_finished(_name: StringName) -> void:
	if route.size() < 2:
		get_tree().create_timer(repeat_gap, false, true).timeout.connect(func(): anim.play(clip, 0.2); anim.seek(0.0, true))


func _play(c: String, speed: float) -> void:
	if anim.current_animation != c:
		anim.play(c, 0.3)
	anim.speed_scale = speed


func _physics_process(delta: float) -> void:
	if route.size() < 2 or Engine.is_editor_hint():
		return
	if _pause > 0.0:
		_pause -= delta
		if _pause <= 0.0:
			_play(walk_clip, walk_speed / 1.45)
		return
	var target := route[_i]
	var to := target - global_position
	to.y = 0.0
	var step := walk_speed * delta
	if to.length() <= step:
		global_position = target
		_i = (_i + 1) % route.size()
		if pause_time > 0.0 and (_i == 0 or _i == 1 or _i == route.size() - 1):
			if pause_clip != "":
				_pause = pause_time
				_play(pause_clip, 1.0)
		return
	global_position += to.normalized() * step
	var want := atan2(to.x, to.z)
	_model.rotation.y = lerp_angle(_model.rotation.y, want - rotation.y, 1.0 - exp(-8.0 * delta))
