@tool
extends Node
## The finished look, as twelve switchable tricks. Every trick switched off puts its settings back
## to GodotDefaults (the "Add Sun / Add Environment" values), so with all twelve off the finished
## scene renders the same picture as the default scene: same models, textures, layout, camera.
## Two tricks add things on top of the shared world, and say so: "field" adds more copies of the
## kit's own grass models (MultiMesh), "lights" adds lights at the lanterns. No new models or
## textures anywhere: the sky's clouds and the ground's variation sample the village kit's own
## T_Noise_Terrain.png, and the ground mask is painted by tools/build.gd from the layout.
##
## Keys (play mode): 1-9, 0, -, = toggle a trick   L add the next trick (the ladder)   K all off   J all on
## In the editor every trick is on. Values live here; finished.tscn is generated from them.

const ORDER := ["sun", "sky", "tonemap", "ao", "gi", "fog", "foliage", "grass", "field", "lights", "lens", "polish"]
const LABELS := {
	"sun": "1 Sun: low warm angle, soft contact-hardening shadows, tighter shadow cascades",
	"sky": "2 Sky: sky shader (clouds, sun glow, distant hills) lighting the scene",
	"tonemap": "3 Tonemap + grade: AgX, exposure, cool shadows / warm highlights",
	"ao": "4 Ambient occlusion: SSAO + SSIL contact shadows",
	"gi": "5 Global illumination: SDFGI bounce light",
	"fog": "6 Atmosphere: distance haze, ground mist, light shafts",
	"foliage": "7 Foliage shader: wind, soft canopy normals, light through leaves",
	"grass": "8 Grass + ground shaders: wind, root shading, worn dirt",
	"field": "9 Grass field: 22k more copies of the same grass (MultiMesh)",
	"lights": "0 Practical lights: lanterns, lit windows, glow, character fill",
	"lens": "- Lens: 55 degree FOV + depth of field",
	"polish": "= Polish: MSAA 2x + TAA, vignette, grain, dust",
}
const KEYS := {KEY_1: "sun", KEY_2: "sky", KEY_3: "tonemap", KEY_4: "ao", KEY_5: "gi", KEY_6: "fog",
	KEY_7: "foliage", KEY_8: "grass", KEY_9: "field", KEY_0: "lights", KEY_MINUS: "lens", KEY_EQUAL: "polish"}

## Low sun from the west (30 degrees up), a touch behind the houses: long shadows fall across
## the lane and every silhouette gets a lit edge on one side.
const SUN_DIR := Vector3(0.84, -0.52, 0.16)
const SUN := {
	"light_color": Color(1.0, 0.86, 0.7), "light_energy": 2.6, "light_angular_distance": 1.1,
	"light_volumetric_fog_energy": 1.0, "shadow_enabled": true, "shadow_bias": 0.03, "shadow_normal_bias": 0.9,
	"shadow_blur": 1.3, "directional_shadow_max_distance": 60.0, "directional_shadow_blend_splits": true,
	"directional_shadow_split_1": 0.06, "directional_shadow_split_2": 0.16, "directional_shadow_split_3": 0.42,
	"directional_shadow_fade_start": 0.9,
}
const ENV := {
	"sky": {"ambient_light_source": Environment.AMBIENT_SOURCE_SKY, "ambient_light_sky_contribution": 1.0,
		"ambient_light_energy": 0.6, "reflected_light_source": Environment.REFLECTION_SOURCE_SKY},
	"tonemap": {"tonemap_mode": Environment.TONE_MAPPER_AGX, "tonemap_exposure": 1.12, "tonemap_agx_contrast": 1.32},
	"ao": {"ssao_enabled": true, "ssao_radius": 1.4, "ssao_intensity": 2.4, "ssao_power": 1.7, "ssao_detail": 0.6,
		"ssao_horizon": 0.06, "ssao_light_affect": 0.15, "ssao_ao_channel_affect": 0.4,
		"ssil_enabled": true, "ssil_radius": 6.0, "ssil_intensity": 1.1, "ssil_sharpness": 0.98},
	"gi": {"sdfgi_enabled": true, "sdfgi_use_occlusion": true, "sdfgi_read_sky_light": true, "sdfgi_bounce_feedback": 0.55,
		"sdfgi_cascades": 4, "sdfgi_min_cell_size": 0.15, "sdfgi_energy": 1.3},
	"fog": {"fog_enabled": true, "fog_mode": Environment.FOG_MODE_EXPONENTIAL, "fog_light_color": Color(0.66, 0.72, 0.8),
		"fog_light_energy": 1.0, "fog_sun_scatter": 0.08, "fog_density": 0.0016, "fog_aerial_perspective": 0.5,
		"fog_sky_affect": 0.1, "fog_height": 0.5, "fog_height_density": 0.025,
		"volumetric_fog_enabled": true, "volumetric_fog_density": 0.002, "volumetric_fog_albedo": Color(1.0, 0.95, 0.9),
		"volumetric_fog_anisotropy": 0.6, "volumetric_fog_length": 90.0, "volumetric_fog_detail_spread": 2.0,
		"volumetric_fog_ambient_inject": 0.1, "volumetric_fog_sky_affect": 0.0, "volumetric_fog_gi_inject": 0.6},
	"lights": {"glow_enabled": true, "glow_intensity": 0.6, "glow_strength": 1.0, "glow_bloom": 0.03,
		"glow_hdr_threshold": 1.2, "glow_hdr_scale": 2.0, "glow_blend_mode": Environment.GLOW_BLEND_MODE_SOFTLIGHT},
}
const LENS_FOV := 55.0
const FIELD_SEED := 777
## Performance profiles. "early" is the first finished version measured on 20 Oct (46 to 50 fps live on
## the RTX 5080): the biggest shadow atlas, the high soft-shadow filter, MSAA 4x, 26,000 grass copies
## seen out to 75 m. "optimised" is what the finished scene ships with (75 fps, the monitor's cap).
const PERF := {
	"early": {"atlas": 8192, "soft": RenderingServer.SHADOW_QUALITY_SOFT_HIGH, "angular": 1.6, "max_dist": 70.0,
		"msaa": Viewport.MSAA_4X, "field": 26000, "range": 75.0},
	"optimised": {"atlas": 4096, "soft": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, "angular": 1.1, "max_dist": 60.0,
		"msaa": Viewport.MSAA_2X, "field": 22000, "range": 65.0},
}
const MIST_DENSITY := 0.007
const MIST_DENSITY_EARLY := 0.035  # the first version of the ground mist, five times thicker

@export var sun_path: NodePath
@export var env_path: NodePath
@export var world_path: NodePath
@export var lights_path: NodePath
@export var dust_path: NodePath
@export var post_path: NodePath
@export var mist_path: NodePath
@export var rig_path: NodePath
@export var player_path: NodePath

var on := {}
var ladder_i := 0
var _default_env: Environment
var _proc_sky: ProceduralSkyMaterial
var _shader_sky: ShaderMaterial
# Material swaps: [MeshInstance3D, surface index, replacement]
var _foliage_swaps: Array = []
var _grass_swaps: Array = []
var _cloth_swaps: Array = []
var _glass_swaps: Array = []
var _ground: MeshInstance3D
var _ground_default: Material
var _ground_mat: ShaderMaterial
var _field: Node3D
var _fill: OmniLight3D
var perf := "optimised"
var _noise: Texture2D
var _cache := {}
var _grass_mats: Array = []
var _debug := "off"


func _ready() -> void:
	for t in ORDER:
		on[t] = true
	_default_env = GodotDefaults.new_environment()
	_prepare()
	if not Engine.is_editor_hint():
		_parse_args()
	apply_all()


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--perf="):
			perf = a.trim_prefix("--perf=")
			if _field:
				_rebuild_field()
		if not a.begins_with("--tricks="):
			continue
		_parse_spec(a.trim_prefix("--tricks="))
		print("[sart3d] tricks ", on)


## Sets on[] from a spec: "all", "none", N (the first N in ladder order), names, "-name".
func _parse_spec(spec: String) -> void:
		for t in ORDER:
			on[t] = false
		for tok in spec.split(","):
			if tok == "all":
				for t in ORDER:
					on[t] = true
			elif tok == "none":
				for t in ORDER:
					on[t] = false
			elif tok.is_valid_int():
				for i in ORDER.size():
					on[ORDER[i]] = i < int(tok)
			elif tok.begins_with("-") and tok.substr(1) in ORDER:
				on[tok.substr(1)] = false
			elif tok in ORDER:
				on[tok] = true


## Switches to the tricks a spec names, applying only the ones that change.
func set_spec(spec: String) -> void:
	var before := on.duplicate()
	_parse_spec(spec)
	for t in ORDER:
		if before.get(t) != on[t]:
			call("_apply_" + t, on[t])


func apply_all() -> void:
	for t in ORDER:
		call("_apply_" + t, on[t])


func set_trick(t: String, value: bool) -> void:
	on[t] = value
	call("_apply_" + t, value)


func status_text() -> String:
	var s := ""
	for t in ORDER:
		s += ("[x] " if on[t] else "[ ] ") + LABELS[t] + "\n"
	return s + "L next trick   K all off   J all on"


func _unhandled_input(e: InputEvent) -> void:
	if Engine.is_editor_hint() or Engine.get_meta("sart3d_automated", false) or not (e is InputEventKey and e.pressed and not e.echo):
		return
	var k: int = e.physical_keycode
	if KEYS.has(k):
		set_trick(KEYS[k], not on[KEYS[k]])
	elif k == KEY_K:
		for t in ORDER:
			set_trick(t, false)
		ladder_i = 0
	elif k == KEY_J:
		for t in ORDER:
			set_trick(t, true)
		ladder_i = ORDER.size()
	elif k == KEY_L:
		if ladder_i >= ORDER.size():
			for t in ORDER:
				set_trick(t, false)
			ladder_i = 0
		else:
			set_trick(ORDER[ladder_i], true)
			ladder_i += 1


var _director: Node


func _process(_d: float) -> void:
	if Engine.is_editor_hint():
		return
	if _director == null:
		_director = get_node_or_null("../Actors/Director")
	if _director and _director.get("_help") and _director._help.visible:
		_director.help_text(status_text())


# ------------------------------------------------------------------ helpers

func _env() -> Environment:
	return (get_node(env_path) as WorldEnvironment).environment


func _env_set(trick: String, value: bool) -> void:
	var env := _env()
	for k in ENV[trick]:
		env.set(k, ENV[trick][k] if value else _default_env.get(k))


func _swap(list: Array, value: bool) -> void:
	for s in list:
		(s[0] as MeshInstance3D).set_surface_override_material(s[1], s[2] if value else null)


func _post_param(p: String, value: float) -> void:
	var post := get_node_or_null(post_path) as CanvasLayer
	if post == null:
		return
	var rect := post.get_child(0) as ColorRect
	(rect.material as ShaderMaterial).set_shader_parameter(p, value)
	post.visible = on.get("tonemap", false) or on.get("polish", false)


# ------------------------------------------------------------------ the tricks

func _apply_sun(v: bool) -> void:
	var sun := get_node(sun_path) as DirectionalLight3D
	GodotDefaults.apply_sun(sun)
	if v:
		sun.transform.basis = Basis.looking_at(SUN_DIR.normalized(), Vector3.UP)
		for k in SUN:
			sun.set(k, SUN[k])
		sun.light_angular_distance = PERF[perf].angular
		sun.directional_shadow_max_distance = PERF[perf].max_dist
	if not Engine.is_editor_hint():
		var q := int(PERF[perf].soft) if v else int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality"))
		RenderingServer.directional_soft_shadow_filter_set_quality(q)
		RenderingServer.directional_shadow_atlas_set_size(int(PERF[perf].atlas) if v else 4096, true)


func _apply_sky(v: bool) -> void:
	_env().sky.sky_material = _shader_sky if v else _proc_sky
	_env_set("sky", v)


func _apply_tonemap(v: bool) -> void:
	_env_set("tonemap", v)
	_post_param("grade_amount", 1.0 if v else 0.0)


func _apply_ao(v: bool) -> void:
	_env_set("ao", v)


func _apply_gi(v: bool) -> void:
	_env_set("gi", v)


func _apply_fog(v: bool) -> void:
	_env_set("fog", v)
	var mist := get_node_or_null(mist_path) as Node3D
	if mist:
		mist.visible = v


func _apply_foliage(v: bool) -> void:
	_swap(_foliage_swaps, v)
	_swap(_cloth_swaps, v)


func _apply_grass(v: bool) -> void:
	_swap(_grass_swaps, v)
	if _ground:
		_ground.material_override = _ground_mat if v else _ground_default


func _apply_field(v: bool) -> void:
	if _field:
		_field.visible = v


func _apply_lights(v: bool) -> void:
	_env_set("lights", v)
	var lights := get_node_or_null(lights_path) as Node3D
	if lights:
		lights.visible = v
	if _fill:
		_fill.visible = v
	_swap(_glass_swaps, v)


func _apply_lens(v: bool) -> void:
	var we := get_node(env_path) as WorldEnvironment
	var ca := we.camera_attributes as CameraAttributesPractical
	if ca:
		ca.dof_blur_far_enabled = v
	var rig := get_node_or_null(rig_path)
	if rig:
		rig.set("lens_fov", LENS_FOV if v else GodotDefaults.CAMERA_FOV)


func _apply_polish(v: bool) -> void:
	var dust := get_node_or_null(dust_path) as Node3D
	if dust:
		dust.visible = v
	_post_param("finish_amount", 1.0 if v else 0.0)
	if not Engine.is_editor_hint():
		var vp := get_viewport()
		vp.msaa_3d = int(PERF[perf].msaa) if v else Viewport.MSAA_DISABLED
		vp.use_taa = v
		vp.use_debanding = v


# ------------------------------------------------------------------ set-up

func _prepare() -> void:
	var world := get_node_or_null(world_path) as Node3D
	if world == null:
		return
	var noise: Texture2D = load("res://textures/T_Noise_Terrain.png")
	_noise = noise
	_proc_sky = ProceduralSkyMaterial.new()
	GodotDefaults.apply_sky(_proc_sky)
	_shader_sky = ShaderMaterial.new()
	_shader_sky.shader = load("res://shaders/sky.gdshader")
	_shader_sky.set_shader_parameter("cloud_noise", noise)
	var foliage_shader: Shader = load("res://shaders/foliage.gdshader")
	var cloth_shader: Shader = load("res://shaders/cloth.gdshader")
	var cache := _cache
	var canopy := {}
	var seed := 0
	for n in world.get_tree().get_nodes_in_group("trees") + world.get_tree().get_nodes_in_group("bushes"):
		if not world.is_ancestor_of(n):
			continue
		seed += 1
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = mi.mesh
			for i in mesh.get_surface_count():
				var m := mesh.surface_get_material(i) as StandardMaterial3D
				if m == null or not (m.resource_name.contains("Leaves") or m.resource_name == "Flowers"):
					continue
				var key := "fol:" + str(m.get_instance_id())
				if not cache.has(key):
					var sm := ShaderMaterial.new()
					sm.shader = foliage_shader
					sm.set_shader_parameter("albedo_tex", m.albedo_texture)
					if m.resource_name.contains("Pine"):
						sm.set_shader_parameter("normal_soften", 0.6)
					cache[key] = sm
				_foliage_swaps.append([mi, i, cache[key]])
			if not canopy.has(mesh):
				canopy[mesh] = _canopy_of(mesh)
			var c: Array = canopy[mesh]
			mi.set_instance_shader_parameter("canopy_center", c[0])
			mi.set_instance_shader_parameter("canopy_radius", c[1])
			mi.set_instance_shader_parameter("canopy_base", c[2])
			mi.set_instance_shader_parameter("hue_seed", float(seed) * 0.618)
	for n in world.get_tree().get_nodes_in_group("grass"):
		if not world.is_ancestor_of(n):
			continue
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = mi.mesh
			for i in mesh.get_surface_count():
				var sm := _grass_material(mesh, i, noise, cache)
				if sm:
					_grass_swaps.append([mi, i, sm])
	for mi in world.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i) as StandardMaterial3D
			if m == null:
				continue
			if m.resource_name == "MI_WindowGlass":
				var key := "glass:" + str(m.get_instance_id())
				if not cache.has(key):
					var g := m.duplicate() as StandardMaterial3D
					g.emission_enabled = true
					g.emission = Color(1.0, 0.58, 0.26)
					g.emission_energy_multiplier = 0.55
					g.albedo_color = Color(0.55, 0.4, 0.28, 0.9)
					cache[key] = g
				_glass_swaps.append([mi, i, cache[key]])
			elif m.resource_name == "MI_Banner" and mi.get_parent().name.begins_with("Banner"):
				var key := "cloth:" + str(m.get_instance_id())
				if not cache.has(key):
					var sm := ShaderMaterial.new()
					sm.shader = cloth_shader
					sm.set_shader_parameter("albedo_tex", m.albedo_texture)
					sm.set_shader_parameter("albedo_color", m.albedo_color)
					sm.set_shader_parameter("normal_tex", m.normal_texture)
					sm.set_shader_parameter("has_normal", m.normal_texture != null)
					sm.set_shader_parameter("orm_tex", m.roughness_texture)
					sm.set_shader_parameter("has_orm", m.roughness_texture != null)
					sm.set_shader_parameter("pole_axis", Vector3(1, 0, 0))
					sm.set_shader_parameter("pole_point", Vector3(0, 0, 0))
					sm.set_shader_parameter("flap_dir", Vector3(0, 0, 1))
					cache[key] = sm
				_cloth_swaps.append([mi, i, cache[key]])
	_ground = world.get_node_or_null("Ground") as MeshInstance3D
	if _ground:
		_ground_default = _ground.material_override
		_ground_mat = ShaderMaterial.new()
		_ground_mat.shader = load("res://shaders/ground.gdshader")
		_ground_mat.set_shader_parameter("mask_tex", load("res://textures/ground_mask.png"))
		_ground_mat.set_shader_parameter("noise_tex", noise)
	_build_field(world, noise, cache)
	_build_fill()


func _grass_material(mesh: Mesh, i: int, noise: Texture2D, cache: Dictionary) -> ShaderMaterial:
	var m := mesh.surface_get_material(i) as StandardMaterial3D
	if m == null:
		return null
	var has_col: bool = mesh is ArrayMesh and ((mesh as ArrayMesh).surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR) != 0
	var key := "grass:%d:%s:%d" % [m.get_instance_id(), has_col, int(mesh.get_aabb().size.y * 10)]
	if not cache.has(key):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/grass.gdshader")
		sm.set_shader_parameter("albedo_tex", m.albedo_texture)
		sm.set_shader_parameter("noise_tex", noise)
		sm.set_shader_parameter("use_alpha", m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)
		sm.set_shader_parameter("tip_from_vertex_color", has_col)
		sm.set_shader_parameter("plant_height", mesh.get_aabb().end.y)
		cache[key] = sm
		_grass_mats.append(sm)
	return cache[key]


## The grass field: many more copies of the kit's own grass and flower models, drawn as
## MultiMesh chunks (one draw call per chunk and model), kept off the lane, the houses and props.
func _build_field(world: Node3D, noise: Texture2D, cache: Dictionary) -> void:
	var path := "res://scenes/layout_data.json"
	if not FileAccess.file_exists(path):
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var keep: Array[Rect2] = []
	for r in data.get("keep_out", []):
		keep.append(Rect2(r[0], r[1], r[2], r[3]).grow(0.15))
	var kinds := [["Grass_Common_Short", 0.34], ["Grass_Common_Tall", 0.2], ["Grass_Wispy_Short", 0.24],
		["Grass_Wispy_Tall", 0.12], ["Flower_3_Single", 0.03], ["Flower_4_Single", 0.03], ["Clover_1", 0.04]]
	var meshes := []
	for k in kinds:
		var n: Node = (load("res://assets/nature/%s.gltf" % k[0]) as PackedScene).instantiate()
		var mi := n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		# A copy of the kit's mesh carrying the grass shader on every surface (a MultiMesh has
		# no per-surface overrides).
		var mesh := mi.mesh.duplicate() as Mesh
		for si in mesh.get_surface_count():
			var sm := _grass_material(mi.mesh, si, noise, cache)
			if sm:
				mesh.surface_set_material(si, sm)
		meshes.append(mesh)
		n.free()
	var rng := RandomNumberGenerator.new()
	rng.seed = FIELD_SEED
	var chunk := 16.0
	var buckets := {}  # Vector3i(cx, cz, kind) -> Array[Transform3D]
	var placed := 0
	var tries := 0
	var count: int = PERF[perf].field
	while placed < count and tries < count * 4:
		tries += 1
		var p := Vector2(rng.randf_range(-48.0, 48.0), rng.randf_range(-56.0, 40.0))
		var d := p.distance_to(Vector2(0, -2))
		if d > 26.0 and rng.randf() > remap(d, 26.0, 56.0, 1.0, 0.15):
			continue
		var ok := true
		for r in keep:
			if r.has_point(p):
				ok = false
				break
		if not ok:
			continue
		var roll := rng.randf()
		var ki := 0
		var acc := 0.0
		for j in kinds.size():
			acc += kinds[j][1]
			if roll <= acc:
				ki = j
				break
		var s := rng.randf_range(0.28, 0.48) if ki < 4 else rng.randf_range(0.24, 0.34)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.85, 1.2), s)), Vector3(p.x, 0, p.y))
		var key := Vector3i(floori(p.x / chunk), floori(p.y / chunk), ki)
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(xf)
		placed += 1
	_field = Node3D.new()
	_field.name = "GrassField"
	world.add_child(_field)
	for key in buckets:
		var list: Array = buckets[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[key.z]
		mm.instance_count = list.size()
		for j in list.size():
			mm.set_instance_transform(j, list[j])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = PERF[perf].range
		mmi.set_meta("kind", key.z)
		mmi.visibility_range_end_margin = 10.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		_field.add_child(mmi)
	print("[look] grass field: %d instances in %d chunks" % [placed, buckets.size()])


## A soft fill that only reaches the ranger (render layer 2): keeps the character readable
## against a busy background, the way third-person games light their hero.
func _build_fill() -> void:
	var player := get_node_or_null(player_path) as Node3D
	var rig := get_node_or_null(rig_path) as Node3D
	if player == null or rig == null:
		return
	for gi in player.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).layers |= 2
	_fill = OmniLight3D.new()
	_fill.name = "CharacterFill"
	_fill.light_cull_mask = 2
	_fill.light_color = Color(1.0, 0.92, 0.84)
	_fill.light_energy = 0.7
	_fill.light_specular = 0.2
	_fill.omni_range = 9.0
	_fill.shadow_enabled = false
	_fill.position = Vector3(0.6, 0.6, 0.4)
	rig.get_node("Camera3D").add_child(_fill)


## [centre, radius, base] of a mesh's leaf surfaces, in object space.
func _canopy_of(mesh: Mesh) -> Array:
	var box := AABB()
	var first := true
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i)
		if m == null or not (m.resource_name.contains("Leaves") or m.resource_name == "Flowers"):
			continue
		var verts: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for p in verts:
			if first:
				box = AABB(p, Vector3.ZERO)
				first = false
			else:
				box = box.expand(p)
	var r := maxf(box.size.x, box.size.z) * 0.5
	return [box.get_center(), maxf(r, 0.3), box.position.y]


# ------------------------------------------------------------------ demo controls (the director's timeline)

func set_perf(name: String) -> void:
	perf = name
	_rebuild_field()
	_apply_sun(on.sun)
	_apply_polish(on.polish)


func _rebuild_field() -> void:
	var world := get_node_or_null(world_path) as Node3D
	if _field:
		_field.free()
		_field = null
	_build_field(world, _noise, _cache)
	_apply_field(on.field)
	if _debug != "off":
		set_debug(_debug)


## Debug views for the explanations: Godot's own wireframe and normal-buffer views, the grass models'
## vertex colours, the field's MultiMesh chunks in flat colours, and the "whole clump slides" mistake.
func set_debug(mode: String) -> void:
	_debug = mode
	var vp := get_viewport()
	vp.debug_draw = Viewport.DEBUG_DRAW_DISABLED
	for m in _grass_mats:
		(m as ShaderMaterial).set_shader_parameter("slide_all", 0.0)
	_apply_grass(on.grass)
	if _field:
		for mmi in _field.get_children():
			mmi.material_override = null
			mmi.visible = true
	match mode:
		"wireframe":
			vp.debug_draw = Viewport.DEBUG_DRAW_WIREFRAME
		"normal":
			vp.debug_draw = Viewport.DEBUG_DRAW_NORMAL_BUFFER
		"slide":
			for m in _grass_mats:
				(m as ShaderMaterial).set_shader_parameter("slide_all", 1.0)
		"vcol":
			var sh: Shader = load("res://shaders/debug_vcol.gdshader")
			var world := get_node(world_path)
			for n in world.get_tree().get_nodes_in_group("grass"):
				if not world.is_ancestor_of(n):
					continue
				for mi in n.find_children("*", "MeshInstance3D", true, false):
					for i in mi.mesh.get_surface_count():
						var src := mi.mesh.surface_get_material(i) as StandardMaterial3D
						var dm := ShaderMaterial.new()
						dm.shader = sh
						dm.set_shader_parameter("albedo_tex", src.albedo_texture if src else null)
						dm.set_shader_parameter("use_alpha", src != null and src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)
						mi.set_surface_override_material(i, dm)
			if _field:
				var plain := ShaderMaterial.new()
				plain.shader = sh
				for mmi in _field.get_children():
					if int(mmi.get_meta("kind", 0)) < 4:
						mmi.material_override = plain
					else:
						mmi.visible = false
		"chunks":
			if _field:
				for mmi in _field.get_children():
					var m := StandardMaterial3D.new()
					m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					var o: Vector3 = mmi.multimesh.get_instance_transform(0).origin
					var cx := floori(o.x / 16.0)
					var cz := floori(o.z / 16.0)
					m.albedo_color = Color.from_hsv(fposmod(cx * 0.27 + cz * 0.61, 1.0), 0.75, 0.95)
					mmi.material_override = m


## The sun trick on, but turned from Godot's default angle to ours over `dur` seconds (white light,
## energy rising). sun_warm() then warms the colour.
func sun_angle(dur: float) -> void:
	set_trick("sun", true)
	var sun := get_node(sun_path) as DirectionalLight3D
	var to_q := Basis.looking_at(SUN_DIR.normalized(), Vector3.UP).get_rotation_quaternion()
	sun.quaternion = GodotDefaults.sun_basis().get_rotation_quaternion()
	sun.light_color = Color(1, 1, 1)
	sun.light_energy = 1.0
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_parallel()
	tw.tween_property(sun, "quaternion", to_q, dur)
	tw.tween_property(sun, "light_energy", SUN.light_energy, dur)


func sun_warm(dur: float) -> void:
	var sun := get_node(sun_path) as DirectionalLight3D
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(sun, "light_color", SUN.light_color, dur)


## The character fill light on its own (the lights trick also switches it).
func set_fill(v: bool) -> void:
	if _fill:
		_fill.visible = v


func set_mist_early(v: bool) -> void:
	var mist := get_node_or_null(mist_path) as FogVolume
	if mist and mist.material:
		(mist.material as FogMaterial).density = MIST_DENSITY_EARLY if v else MIST_DENSITY
