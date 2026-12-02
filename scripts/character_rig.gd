@tool
class_name CharacterRig
## Puts a Quaternius character together: a Fantasy Outfits body (its own Skeleton3D), a head made by
## tools/make_head.py, any hairstyles, all bound to the outfit's skeleton by bone name. Then one
## AnimationPlayer with both Universal Animation Libraries:
##   ""     UAL1 (Idle, Walk, Jog_Fwd, Sprint, Jump..., Sitting_Idle, Idle_Talking, Interact, ...)
##   "ual2" UAL2 (TreeChopping, Farm_Watering, Farm_Harvest, Walk_Carry, Idle_FoldArms, Yes, ...)
## Every UAL clip targets Armature/Skeleton3D:<bone>, the same path as the outfits, so no retargeting.

const UAL1 := "res://assets/characters/UAL1_Standard.glb"
const UAL2 := "res://assets/characters/UAL2_Standard.glb"

static var _libs := {}


static func library(path: String) -> AnimationLibrary:
	if not _libs.has(path):
		var n: Node = (load(path) as PackedScene).instantiate()
		_libs[path] = (n.get_node("AnimationPlayer") as AnimationPlayer).get_animation_library("")
		n.free()
	return _libs[path]


## Moves every mesh of `extra` (an instanced head or hair scene) onto `skel` and hides the rest.
static func bind_to(skel: Skeleton3D, extra: Node3D) -> void:
	for mi in extra.find_children("*", "MeshInstance3D", true, false):
		mi.reparent(skel, false)
		mi.skeleton = NodePath("..")
	extra.visible = false


static func add_libraries(anim: AnimationPlayer) -> void:
	if not anim.has_animation_library(""):
		anim.add_animation_library("", library(UAL1))
	if not anim.has_animation_library("ual2"):
		anim.add_animation_library("ual2", library(UAL2))


## Builds the whole character under `model` (nodes not owned, so never saved into a scene).
static func assemble(model: Node3D, outfit: String, head: String, hair: Array) -> AnimationPlayer:
	var body: Node3D = (load(outfit) as PackedScene).instantiate()
	body.name = "Body"
	model.add_child(body)
	var skel := body.get_node("Armature/Skeleton3D") as Skeleton3D
	for p in [head] + hair:
		if p == "":
			continue
		var extra: Node3D = (load(p) as PackedScene).instantiate()
		model.add_child(extra)
		bind_to(skel, extra)
	var anim := AnimationPlayer.new()
	anim.name = "Anim"
	model.add_child(anim)
	anim.root_node = NodePath("../Body")
	add_libraries(anim)
	return anim
