"""Bake a looping flame, smoke or steam flipbook from a real Mantaflow simulation.
blender -b --factory-startup --python flame.py -- <kind> <work dir> <res>
Writes <work>/<kind>_NNN.exr-like PNG frames; pack.py turns them into one sheet."""
import bpy, sys, math, os
kind, work, res = sys.argv[sys.argv.index('--') + 1:][:3]
res = int(res); work = os.path.join(work, kind); os.makedirs(work, exist_ok=True)
# a flame loops: 48 settled frames that pack.py cross-fades. A puff lives once: 32 frames from burst to wisps
FIRST, LAST = (34, 81) if kind == 'flame' else (7, 38)
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete()
sc = bpy.context.scene; sc.frame_start = 1; sc.frame_end = LAST; sc.render.fps = 24
# domain
tall = kind == 'flame'
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 1.5 if tall else 1.0)); dom = bpy.context.object
dom.scale = (2.0, 1.3, 3.0) if tall else (2.0, 2.0, 2.0); bpy.ops.object.transform_apply(location=False, scale=True)
dom.modifiers.new('f', 'FLUID').fluid_type = 'DOMAIN'; d = dom.modifiers['f'].domain_settings
d.domain_type = 'GAS'; d.resolution_max = res; d.cache_directory = os.path.join(work, 'cache'); d.cache_type = 'ALL'
d.cache_frame_start = 1; d.cache_frame_end = LAST; d.use_adaptive_domain = False; d.time_scale = 1.0
d.vorticity = 0.5 if tall else 0.9; d.alpha = 0.6 if tall else 0.25; d.beta = 2.0 if tall else 0.55; d.use_noise = False; d.cfl_condition = 3.0
d.burning_rate = 1.15; d.flame_smoke = 0.35; d.flame_vorticity = 1.0; d.flame_max_temp = 2.6; d.flame_ignition = 1.3
d.use_dissolve_smoke = True; d.dissolve_speed = 26 if tall else 46
# emitter: a rough bed so tongues break up on their own
for k in range(7 if tall else 4):
    a = k * 2.4; r = 0.16 + 0.055 * k if tall else 0.10 + 0.05 * k
    bpy.ops.mesh.primitive_ico_sphere_add(radius=0.12 + 0.03 * (k % 3), location=(math.cos(a) * r * (1.25 if tall else 1), math.sin(a) * r * 0.6, 0.16 if tall else 0.5 + 0.12 * (k % 2))); e = bpy.context.object
    e.modifiers.new('f', 'FLUID').fluid_type = 'FLOW'; f = e.modifiers['f'].flow_settings
    f.flow_type = 'FIRE' if tall else 'SMOKE'; f.flow_behavior = 'INFLOW'; f.fuel_amount = 1.35; f.temperature = 1.6; f.density = 1.0; f.surface_distance = 0.8
    f.use_initial_velocity = True; f.velocity_coord[2] = 0.5 if tall else 0.5; f.velocity_normal = 0.0 if tall else 0.9
    if not tall:                              # one short burst, then left to roll
        for fr, on in ((1, True), (6, False)): f.use_inflow = on; f.keyframe_insert('use_inflow', frame=fr)
    for fr in range(1, LAST + 8, 5):          # flicker
        f.fuel_amount = 1.0 + 0.75 * math.sin(fr * 0.9 + k * 1.7) ** 2; f.keyframe_insert('fuel_amount', frame=fr)
    e.hide_render = True
bpy.context.view_layer.objects.active = dom; bpy.ops.fluid.bake_all()
# look: r = flame core, g = flame body, b = smoke; kept as plain data so the game colours it
m = bpy.data.materials.new('v'); m.use_nodes = True; n = m.node_tree.nodes; l = m.node_tree.links; n.clear()
out = n.new('ShaderNodeOutputMaterial'); pv = n.new('ShaderNodeVolumePrincipled'); l.new(pv.outputs[0], out.inputs['Volume'])
pv.inputs['Density Attribute'].default_value = ''; pv.inputs['Density'].default_value = 0.0
at = n.new('ShaderNodeAttribute')
if tall:
    at.attribute_name = 'flame'
    ramp = n.new('ShaderNodeValToRGB'); l.new(at.outputs['Fac'], ramp.inputs[0]); c = ramp.color_ramp
    c.elements[0].position = 0.04; c.elements[0].color = (0, 0, 0, 1); c.elements[1].position = 0.85; c.elements[1].color = (1.0, 0.62, 0.20, 1)
    q = c.elements.new(0.32); q.color = (0.85, 0.16, 0.012, 1)
    l.new(ramp.outputs[0], pv.inputs['Emission Color']); pv.inputs['Emission Strength'].default_value = 5.0
    mul = n.new('ShaderNodeMath'); mul.operation = 'MULTIPLY'; mul.inputs[1].default_value = 5.0; l.new(at.outputs['Fac'], mul.inputs[0]); l.new(mul.outputs[0], pv.inputs['Density'])
    pv.inputs['Color'].default_value = (0, 0, 0, 1)
else:
    at.attribute_name = 'density'
    mul = n.new('ShaderNodeMath'); mul.operation = 'MULTIPLY'; mul.inputs[1].default_value = 7.0; l.new(at.outputs['Fac'], mul.inputs[0]); l.new(mul.outputs[0], pv.inputs['Density'])
    pv.inputs['Color'].default_value = (0.92, 0.92, 0.92, 1)
dom.data.materials.clear(); dom.data.materials.append(m)
# camera and light
cam = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', cam); sc.collection.objects.link(co); sc.camera = co
cam.type = 'ORTHO'; cam.ortho_scale = 2.9 if tall else 2.0; co.location = (0, -6, 1.5 if tall else 1.0); co.rotation_euler = (math.pi / 2, 0, 0)
if not tall:                                   # lit from above and the left, so puffs have a bright and a dark side
    s = bpy.data.lights.new('s', 'SUN'); s.energy = 4.0; so = bpy.data.objects.new('s', s); sc.collection.objects.link(so); so.rotation_euler = (0.5, -0.6, 0)
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[1].default_value = 0.0 if tall else 0.35
import addon_utils; addon_utils.enable('cycles'); p = bpy.context.preferences.addons['cycles'].preferences; p.compute_device_type = 'OPTIX'; p.get_devices()
for dv in p.devices: dv.use = dv.type == 'OPTIX'
sc.render.engine = 'CYCLES'; sc.cycles.device = 'GPU'; sc.cycles.samples = 24; sc.cycles.use_denoising = True; sc.cycles.volume_step_rate = 1.0; sc.cycles.volume_bounces = 0 if tall else 2
sc.render.film_transparent = True; sc.view_settings.view_transform = 'Raw' if tall else 'Standard'
sc.render.resolution_x = 192; sc.render.resolution_y = 384 if tall else 192; sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'; sc.render.image_settings.color_depth = '16'
cam.ortho_scale = 2.9 if tall else 2.0
sc.frame_start = FIRST; sc.render.filepath = os.path.join(work, 'f_'); bpy.ops.render.render(animation=True)
print('BAKED', kind)
