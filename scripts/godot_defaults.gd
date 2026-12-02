@tool
class_name GodotDefaults
## What Godot 4.7 gives you when you press "Add Sun to Scene" and "Add Environment to Scene"
## in the 3D viewport's sun/environment menu, untouched. Copied value for value from
## editor/scene/3d/node_3d_editor_plugin.cpp (4.7-stable): the preview sun/environment
## constructor, _load_default_preview_settings() and _preview_settings_changed().
## Everything not listed there is the engine default, read off a fresh object (never typed in).
## The default scene is built from these, and every trick in the finished scene falls back to
## these values when it is switched off.

const SKY_COLOR := Color(0.385, 0.454, 0.55)
const GROUND_COLOR := Color(0.2, 0.169, 0.133)
const SUN_ALTITUDE_DEG := 60.0
const SUN_ROTATION_Y_DEG := 150.0  # "azimuth of 30 degrees clockwise from north"
const SUN_SHADOW_MAX_DISTANCE := 100.0
## What a tutorial reaches for when it needs a floor: a PlaneMesh with a flat green material.
const TUTORIAL_GROUND_COLOR := Color(0.33, 0.52, 0.22)
const CAMERA_FOV := 75.0  # Camera3D default


static func sun_basis() -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(-SUN_ALTITUDE_DEG), deg_to_rad(SUN_ROTATION_Y_DEG), 0.0))


## Resets every editable property of `target` to the value on a fresh instance of its class.
static func reset_to_engine_defaults(target: Object, skip: Array = []) -> void:
	var fresh: Object = ClassDB.instantiate(target.get_class())
	for p in fresh.get_property_list():
		var n: String = p.name
		if not (p.usage & PROPERTY_USAGE_STORAGE) or n in skip:
			continue
		if n in ["script", "resource_path", "resource_name", "resource_local_to_scene", "name", "owner", "transform",
				"position", "rotation", "rotation_degrees", "quaternion", "basis", "scale", "global_transform",
				"global_position", "unique_name_in_owner", "scene_file_path", "process_mode", "sky", "sky_material"]:
			continue
		target.set(n, fresh.get(n))
	if fresh is Node:
		fresh.free()


static func apply_sun(sun: DirectionalLight3D) -> void:
	reset_to_engine_defaults(sun)
	sun.transform.basis = sun_basis()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.light_energy = 1.0
	sun.light_color = Color(1, 1, 1)
	sun.directional_shadow_max_distance = SUN_SHADOW_MAX_DISTANCE


static func horizon_color() -> Color:
	var hz := SKY_COLOR.lerp(GROUND_COLOR, 0.5)
	var lum := hz.get_luminance() * 3.333
	return hz.lerp(Color(lum, lum, lum), 0.5)


static func apply_sky(sky_mat: ProceduralSkyMaterial) -> void:
	reset_to_engine_defaults(sky_mat)
	sky_mat.energy_multiplier = 1.0
	sky_mat.sky_top_color = SKY_COLOR
	sky_mat.sky_horizon_color = horizon_color()
	sky_mat.ground_bottom_color = GROUND_COLOR
	sky_mat.ground_horizon_color = horizon_color()


## Engine-default Environment with the preview's four changes: sky background, glow on,
## SSAO off, SDFGI off, Linear tonemapper.
static func apply_environment(env: Environment) -> void:
	reset_to_engine_defaults(env)
	env.background_mode = Environment.BG_SKY
	env.glow_enabled = true
	env.ssao_enabled = false
	env.sdfgi_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR


static func new_environment() -> Environment:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	apply_sky(sky_mat)
	sky.sky_material = sky_mat
	env.sky = sky
	apply_environment(env)
	return env


static func new_ground_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = TUTORIAL_GROUND_COLOR
	return m
