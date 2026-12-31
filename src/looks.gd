class_name Looks
extends RefCounted
## Shared materials, wired once to the simulation textures.
static var surf: ShaderMaterial
static var roof: ShaderMaterial
static var sim: FireSim
static var noise: Texture2D
static var _a: Texture
static var _n: Texture


static func setup(s: FireSim) -> void:
	sim = s
	noise = load("res://textures/noise.png")
	_a = load("res://textures/surfaces.png")
	_n = load("res://textures/surfaces_n.png")
	surf = make("surface")
	roof = make("roof")


static func make(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	m.set_shader_parameter("surf_tex", sim.surf_tex)
	m.set_shader_parameter("light_tex", sim.light_tex)
	m.set_shader_parameter("vol_tex", sim.vol_tex)
	m.set_shader_parameter("flow_tex", sim.flow_tex)
	m.set_shader_parameter("noise_tex", noise)
	if shader in ["surface", "roof"]:
		m.set_shader_parameter("surf_a", _a)
		m.set_shader_parameter("mat_tex", sim.mat_tex)
		m.set_shader_parameter("surf_n", _n)
	return m


## Material for something that moves: pattern sticks to the object. ext = how much street light reaches it.
static func body(temp := 0.0, ext := 1.0) -> ShaderMaterial:
	var m := make("surface")
	m.set_shader_parameter("local_pattern", true)
	m.set_shader_parameter("body_temp", temp)
	m.set_shader_parameter("ext_k", ext)
	return m
