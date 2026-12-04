"""Renders the cute top-down scenery props with Blender (Cycles) as transparent sprites.

Usage:  python3 tools/render_props.py ASSETS_DIR [folder/name ...]
Needs:  pip install bpy pillow
"""
import bpy, bmesh, math, random, sys, os
from mathutils import Vector
from PIL import Image, ImageChops, ImageFilter

OUT = sys.argv[1]
ONLY = set(sys.argv[2:])
RES = 384

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.samples = 96
    s.cycles.use_denoising = True
    s.render.film_transparent = True
    s.render.resolution_x = s.render.resolution_y = RES
    s.render.image_settings.file_format = 'PNG'
    s.render.image_settings.color_mode = 'RGBA'
    s.view_settings.view_transform = 'Standard'
    s.view_settings.look = 'None'
    w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True
    bg = w.node_tree.nodes['Background']
    bg.inputs[0].default_value = (0.92, 0.96, 1.0, 1); bg.inputs[1].default_value = 1.15
    # soft sun from the upper left, so shadows fall to the lower right like the UI shadows
    sun = bpy.data.lights.new('sun', 'SUN'); sun.energy = 3.0; sun.angle = math.radians(18); sun.color = (1.0, 0.96, 0.88)
    so = bpy.data.objects.new('sun', sun); s.collection.objects.link(so)
    so.rotation_euler = (math.radians(24), 0, math.radians(-142))
    return s

MATS = {}
def mat(col, rough=0.62, spec=0.35, sss=0.0):
    key = (col, rough, spec, sss)
    if key in MATS: return MATS[key]
    m = bpy.data.materials.new('m'); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    c = col.lstrip('#'); rgb = [int(c[i:i+2], 16) / 255 for i in (0, 2, 4)]
    rgb = [x ** 2.2 for x in rgb]
    b.inputs['Base Color'].default_value = (*rgb, 1)
    b.inputs['Roughness'].default_value = rough
    if 'Specular IOR Level' in b.inputs: b.inputs['Specular IOR Level'].default_value = spec
    if sss and 'Subsurface Weight' in b.inputs:
        b.inputs['Subsurface Weight'].default_value = sss
        b.inputs['Subsurface Radius'].default_value = (0.3, 0.3, 0.3)
    MATS[key] = m; return m

def finish(o, m, smooth=True):
    o.data.materials.append(m)
    if smooth:
        for p in o.data.polygons: p.use_smooth = True
    return o

def sphere(loc, r, m, scale=(1, 1, 1), sub=3):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=loc)
    o = bpy.context.object; o.scale = scale; return finish(o, m)

def cyl(loc, r, h, m, rot=(0, 0, 0), verts=32, r2=None):
    if r2 is None: bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc, rotation=rot)
    else: bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=h, location=loc, rotation=rot)
    o = bpy.context.object; finish(o, m)
    bev = o.modifiers.new('b', 'BEVEL'); bev.width = min(r, h) * 0.18; bev.segments = 3
    return o

def torus(loc, R, r, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, location=loc, rotation=rot, major_segments=40, minor_segments=10)
    return finish(bpy.context.object, m)

def blob(loc, r, m, scale, seed, amount=0.18):
    """a lumpy pebble / cloud of leaves"""
    rnd = random.Random(seed)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=r, location=loc)
    o = bpy.context.object
    for v in o.data.vertices: v.co *= 1 + rnd.uniform(-amount, amount)
    o.scale = scale
    sub = o.modifiers.new('s', 'SUBSURF'); sub.levels = sub.render_levels = 2
    return finish(o, m)

def star_tier(z, R, h, m, points=8, inner=0.6, twist=0.0):
    """one tier of a fir tree: a cone whose base is a soft star"""
    bpy.ops.mesh.primitive_cone_add(vertices=points * 2, radius1=R, radius2=R * 0.08, depth=h, location=(0, 0, z), rotation=(0, 0, twist))
    o = bpy.context.object
    for v in o.data.vertices:
        if v.co.z < 0:
            a = math.atan2(v.co.y, v.co.x); k = round(a / (math.pi / points))
            if k % 2: v.co.x *= inner; v.co.y *= inner
            v.co.z -= 0.0 if k % 2 else h * 0.12
    bev = o.modifiers.new('b', 'BEVEL'); bev.width = 0.08; bev.segments = 3
    return finish(o, m)

def face(z, k=1.0, y=0.0):
    """tiny sleepy-happy face lying flat, looking up at the camera"""
    ink = mat('#4a3628', 0.4)
    for sx in (-1, 1): sphere((sx * 0.2 * k, y + 0.06 * k, z), 0.055 * k, ink, (1, 1, 0.5))
    for sx in (-1, 1): cyl((sx * 0.36 * k, y - 0.06 * k, z - 0.01), 0.1 * k, 0.012, mat('#ff8fa3', 0.8), verts=20)
    t = torus((0, y - 0.03 * k, z), 0.1 * k, 0.022 * k, ink)
    bm = bmesh.new(); bm.from_mesh(t.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y > -0.02 * k], context='VERTS'); bm.to_mesh(t.data); bm.free()

G1, G2, G3, G4 = '#3f9a52', '#57b35f', '#74c96f', '#97dc84'

def tree(seed=1, fruit=None):
    rnd = random.Random(seed)
    cyl((0, 0, 0.6), 0.28, 1.2, mat('#8a5a3c'))
    sphere((0, 0, 2.0), 1.35, mat(G2), (1, 1, 0.8))
    for i in range(7):
        a = i * 2 * math.pi / 7 + rnd.uniform(-.2, .2)
        sphere((math.cos(a) * 1.15, math.sin(a) * 1.15, 1.75 + rnd.uniform(-.15, .2)), rnd.uniform(.72, .9), mat(G1 if i % 2 else G2), (1, 1, .85))
    for i in range(5):
        a = i * 2 * math.pi / 5 + 0.5
        sphere((math.cos(a) * 0.6, math.sin(a) * 0.6, 2.75), rnd.uniform(.55, .68), mat(G3), (1, 1, .8))
    sphere((-0.1, 0.1, 3.2), 0.5, mat(G4), (1, 1, .7))
    for i in range(16):
        a = rnd.uniform(0, 6.28); d = rnd.uniform(.3, 1.9)
        sphere((math.cos(a) * d, math.sin(a) * d, 3.05 - d * d * .4), rnd.uniform(.2, .32), mat(rnd.choice([G2, G3, G4])), (1, 1, .6))
    if fruit:
        for i in range(8):
            a = rnd.uniform(0, 6.28); d = rnd.uniform(.5, 1.7)
            sphere((math.cos(a) * d, math.sin(a) * d, 3.25 - d * d * .42), 0.15, mat(fruit, 0.3, 0.6))
    return 6.2

def pine(seed=1):
    cyl((0, 0, 0.4), 0.22, 0.8, mat('#7a4e2c'))
    for i, (z, R, c) in enumerate([(1.0, 2.05, '#2a7a4c'), (1.75, 1.62, '#35905a'), (2.45, 1.2, '#48a66b'), (3.05, 0.8, '#66bb82'), (3.5, 0.42, '#93d8a6')]):
        star_tier(z, R, 1.25, mat(c, 0.7), twist=i * math.pi / 8 + seed)
    return 5.6

def mushroom(cap='#f2584f'):
    cyl((0, 0, 0.3), 0.24, 0.6, mat('#fff3df'), r2=0.19)
    sphere((0, 0, 0.62), 0.78, mat(cap, 0.35, 0.6), (1, 1, 0.55), sub=4)
    rnd = random.Random(len(cap) + ord(cap[1]))
    for i, (a, d, r) in enumerate([(0.4, .42, .13), (1.7, .5, .1), (2.9, .4, .12), (4.1, .52, .1), (5.2, .44, .13), (0, 0, .11), (3.5, .2, .07)]):
        x, y = math.cos(a) * d, math.sin(a) * d
        z = 0.62 + 0.43 * math.sqrt(max(0, 1 - (d / 0.78) ** 2))
        sphere((x, y, z), r, mat('#ffffff', 0.5), (1, 1, 0.4))
    return 2.6

def mushrooms():
    for (x, y, k, c) in [(-0.5, 0.2, 1.0, '#f2584f'), (0.6, -0.35, 0.68, '#ffab3d'), (0.45, 0.65, 0.5, '#f2584f')]:
        before = set(bpy.data.objects); mushroom(c)
        for o in set(bpy.data.objects) - before:
            o.location = Vector((x, y, 0)) + o.location * k; o.scale = o.scale * k
    return 3.4

def stump():
    cyl((0, 0, 0.3), 0.78, 0.6, mat('#8a5a3c'), r2=0.7)
    for i in range(6):
        a = i * math.pi / 3 + .3
        sphere((math.cos(a) * 0.74, math.sin(a) * 0.74, 0.08), 0.2, mat('#7a4e2c'), (1, 1, 0.6))
    cyl((0, 0, 0.61), 0.6, 0.03, mat('#f0cf9f'))
    for R in (0.44, 0.27): torus((0, 0, 0.625), R, 0.014, mat('#d9ab73'))
    face(0.64, 0.95)
    sphere((0.52, 0.5, 0.6), 0.2, mat(G3), (1, 0.55, 0.25)); sphere((0.38, 0.66, 0.6), 0.16, mat(G4), (0.55, 1, 0.25))
    return 2.9

def log():
    r = (0, math.pi / 2, 0)
    cyl((0, 0, 0.42), 0.42, 2.5, mat('#9a6845'), rot=r)
    for sx in (-1, 1):
        cyl((sx * 1.25, 0, 0.42), 0.35, 0.03, mat('#f0cf9f'), rot=r)
        torus((sx * 1.262, 0, 0.42), 0.2, 0.014, mat('#d9ab73'), rot=r)
    for (x, y, s) in [(-0.6, 0.2, .3), (-0.3, 0.3, .22), (0.5, -0.25, .26), (0.1, 0.1, .18)]:
        sphere((x, y, 0.78), s, mat(G3, 0.9), (1, 1, 0.45))
    for (x, y, k, c) in [(0.75, 0.2, .28, '#f2584f'), (0.95, -0.05, .2, '#f2584f')]:
        cyl((x, y, 0.85), 0.05, 0.2, mat('#fff3df')); sphere((x, y, 0.97), k * .6, mat(c, 0.35), (1, 1, 0.6))
    cyl((-0.2, -0.75, 0.12), 0.12, 0.7, mat('#9a6845'), rot=(math.pi / 2 - .3, 0, 0.5))
    return 3.6

def bush(berry='#ff5f7e'):
    rnd = random.Random(7)
    for i in range(7):
        a = i * 2 * math.pi / 7
        sphere((math.cos(a) * 0.62, math.sin(a) * 0.62, 0.45), rnd.uniform(.5, .62), mat(G1 if i % 2 else G2), (1, 1, .8))
    sphere((0, 0, 0.75), 0.72, mat(G3), (1, 1, .75)); sphere((-0.15, 0.15, 1.15), 0.4, mat(G4), (1, 1, .6))
    if berry:
        for i in range(12):
            a = rnd.uniform(0, 6.28); d = rnd.uniform(.25, 1.05)
            sphere((math.cos(a) * d, math.sin(a) * d, 1.22 - d * d * .55), 0.09, mat(berry, 0.3, 0.7))
    return 3.3

def rock():
    blob((0, 0, 0.3), 0.75, mat('#9ea4b0', 0.8, 0.2), (1.15, 0.9, 0.55), 3)
    blob((0.85, -0.5, 0.15), 0.32, mat('#8e94a1', 0.8, 0.2), (1.1, 0.9, 0.6), 5)
    sphere((-0.3, 0.35, 0.62), 0.22, mat(G3, 0.9), (1.2, 1, 0.3))
    return 3.0

def fern():
    for i in range(10):
        a = i * 2 * math.pi / 10; L = 0.95 if i % 2 else 1.2
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1, location=(math.cos(a) * L * .55, math.sin(a) * L * .55, 0.22 + (i % 2) * .08))
        o = bpy.context.object; o.scale = (L * .55, 0.17, 0.04); o.rotation_euler = (0, -0.32, a)
        finish(o, mat('#4fae6a' if i % 2 else '#3d9a5a', 0.55))
    sphere((0, 0, 0.2), 0.14, mat('#8fd0a0'))
    return 3.0

def daisy(petal='#ffffff'):
    for i in range(9):
        a = i * 2 * math.pi / 9
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1, location=(math.cos(a) * 0.42, math.sin(a) * 0.42, 0.2))
        o = bpy.context.object; o.scale = (0.3, 0.17, 0.05); o.rotation_euler = (0, -0.2, a); finish(o, mat(petal, 0.5))
    sphere((0, 0, 0.24), 0.26, mat('#ffcf3f', 0.5), (1, 1, 0.6)); face(0.4, 0.5)
    for a in (0.8, 3.6):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1, location=(math.cos(a) * 0.7, math.sin(a) * 0.7, 0.05))
        o = bpy.context.object; o.scale = (0.3, 0.14, 0.03); o.rotation_euler = (0, 0, a); finish(o, mat(G2))
    return 2.1

# ---------- water ----------
def pad_mesh(r=1.0, notch=0.22):
    n = 56; verts = [(0, 0, 0)] + [(math.cos(a) * r, math.sin(a) * r, 0.05) for a in [notch + i * (2 * math.pi - 2 * notch) / n for i in range(n + 1)]]
    faces = [(0, i, i + 1) for i in range(1, n + 1)]
    me = bpy.data.meshes.new('pad'); me.from_pydata(verts, [], faces); me.update()
    o = bpy.data.objects.new('pad', me); bpy.context.scene.collection.objects.link(o)
    so = o.modifiers.new('s', 'SOLIDIFY'); so.thickness = 0.07
    bv = o.modifiers.new('b', 'BEVEL'); bv.width = 0.03; bv.segments = 3
    return o

def lilypad(flower=None, frog=False):
    finish(pad_mesh(), mat('#58b85c', 0.35, 0.6))
    for i in range(7):  # veins
        a = 0.6 + i * (2 * math.pi - 1.2) / 6
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1, location=(math.cos(a) * .5, math.sin(a) * .5, 0.085))
        o = bpy.context.object; o.scale = (0.46, 0.022, 0.012); o.rotation_euler = (0, 0, a); finish(o, mat('#3f9a4c', 0.5))
    sphere((-0.3, 0.3, 0.085), 0.3, mat('#8fd98a', 0.3), (1, 0.7, 0.03))
    for (x, y, r) in [(0.45, -0.5, .07), (-0.55, -0.3, .05), (0.2, 0.62, .06)]: sphere((x, y, 0.1), r, mat('#dff6ff', 0.05, 1.0), (1, 1, 0.45))  # dew drops
    if flower:
        lite = '#ffe3ee'
        for ring, (n, L, tilt, z, c) in enumerate([(8, .46, -0.35, .16, flower), (7, .36, -0.7, .24, lite), (5, .24, -1.0, .3, '#fff5f8')]):
            for i in range(n):
                a = i * 2 * math.pi / n + ring * .4
                bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1, location=(-.1 + math.cos(a) * L * .55, -.05 + math.sin(a) * L * .55, z))
                o = bpy.context.object; o.scale = (L * .62, L * .3, 0.05); o.rotation_euler = (0, tilt, a); finish(o, mat(c, 0.45, 0.4, 0.2))
        sphere((-.1, -.05, 0.36), 0.12, mat('#ffcf3f', 0.5))
    if frog:
        g, d = mat('#7fcf63', 0.4, 0.6), mat('#5fb14a', 0.4, 0.6)
        for sx in (-1, 1):
            sphere((sx * 0.42, -0.02, 0.2), 0.2, d, (0.8, 1.25, 0.6)); sphere((sx * 0.3, -0.42, 0.16), 0.11, d, (1, 1.3, 0.5))
        sphere((0, 0.02, 0.32), 0.42, g, (1, 1.1, 0.7))
        for sx in (-1, 1):
            sphere((sx * 0.2, -0.28, 0.56), 0.15, g); sphere((sx * 0.2, -0.3, 0.68), 0.075, mat('#2f2630', 0.2, 0.8), (1, 1, 0.6))
            cyl((sx * 0.36, -0.12, 0.5), 0.07, 0.01, mat('#ff8fa3', 0.8), verts=16)
    return 2.5

def reeds():
    rnd = random.Random(4)
    for i in range(9):
        a = i * 2 * math.pi / 9 + rnd.uniform(-.2, .2); L = rnd.uniform(.9, 1.35)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1, location=(math.cos(a) * L * .5, math.sin(a) * L * .5, 0.25 + L * .12))
        o = bpy.context.object; o.scale = (L * .55, 0.09, 0.03); o.rotation_euler = (0, -0.42, a); finish(o, mat('#4fae5a' if i % 2 else '#3a9550', 0.5))
    for (a, d) in [(0.9, .42), (3.3, .5), (5.0, .34)]:
        x, y = math.cos(a) * d, math.sin(a) * d
        cyl((x * .5, y * .5, 0.5), 0.03, 1.0, mat('#3a9550'), rot=(0, 0.5, a))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=1, location=(x, y, 0.95)); o = bpy.context.object; o.scale = (0.3, 0.1, 0.1); o.rotation_euler = (0, 0.5, a); finish(o, mat('#7a4a2a', 0.8))
    return 3.2

def duck(body='#ffffff', k=1.0):
    b = mat(body, 0.5, 0.4, 0.15)
    sphere((0, 0.1, 0.3), 0.55, b, (0.82, 1.15, 0.6)); sphere((0, 0.72, 0.34), 0.2, b, (0.7, 1.3, 0.5))            # body + tail (heading down)
    for sx in (-1, 1): sphere((sx * 0.36, 0.14, 0.42), 0.3, mat(mix_hex(body, '#d9d2c0', .25), 0.6), (0.5, 1.25, 0.45))  # wings
    sphere((0, -0.46, 0.62), 0.34, b); sphere((0, -0.82, 0.56), 0.16, mat('#ffa63d', 0.4), (1, 1.25, 0.5))            # head + bill
    for sx in (-1, 1): sphere((sx * 0.16, -0.6, 0.9), 0.05, mat('#2f2630', 0.2, 0.8)); 
    for sx in (-1, 1): cyl((sx * 0.27, -0.5, 0.78), 0.06, 0.01, mat('#ff8fa3', 0.8), verts=16)
    return 2.3

def koi(body='#ff8f4a', spot='#ffffff'):
    b = mat(body, 0.3, 0.7)
    sphere((0, 0, 0.2), 0.5, b, (0.6, 1.5, 0.45))
    sphere((0.02, 0.1, 0.34), 0.26, mat(spot, 0.3, 0.7), (0.8, 1.2, 0.3)); sphere((-0.05, -0.38, 0.3), 0.14, mat(spot, 0.3, 0.7), (1, 1.2, 0.3))
    for sx in (-1, 1):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1, location=(sx * 0.2, 0.95, 0.2)); o = bpy.context.object
        o.scale = (0.12, 0.34, 0.03); o.rotation_euler = (0, 0, sx * 0.5); finish(o, mat(mix_hex(body, '#ffffff', .35), 0.4))
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1, location=(sx * 0.32, -0.15, 0.16)); o = bpy.context.object
        o.scale = (0.2, 0.1, 0.02); o.rotation_euler = (0, 0, -sx * 0.6); finish(o, mat(mix_hex(body, '#ffffff', .35), 0.4))
        sphere((sx * 0.16, -0.52, 0.34), 0.045, mat('#2f2630', 0.2, 0.8))
    return 2.6

def wetrock():
    blob((0, 0, 0.2), 0.75, mat('#8e96a6', 0.25, 0.8), (1.1, 0.9, 0.5), 9)
    sphere((-0.25, 0.2, 0.52), 0.24, mat('#7fcf73', 0.8), (1.3, 1, 0.25))
    blob((0.8, -0.45, 0.1), 0.26, mat('#a2a9b6', 0.25, 0.8), (1.1, 0.9, 0.6), 2)
    return 2.8

def mix_hex(a, b, t):
    a, b = a.lstrip('#'), b.lstrip('#')
    return '#' + ''.join('%02x' % round(int(a[i:i+2], 16) * (1 - t) + int(b[i:i+2], 16) * t) for i in (0, 2, 4))

# props on water: bluish shadow, or none for pads and swimmers, which get rotated in the game (it draws their shadow itself)
SHADOW = { 'water/pad': None, 'water/pad_pink': None, 'water/pad_white': None, 'water/frogpad': None, 'water/reeds': (16, 70, 120), 'water/rock': (16, 70, 120),
           'water/duck': None, 'water/duckling': None, 'water/koi_orange': None, 'water/koi_white': None, 'water/koi_gold': None }

PROPS = {
    'water/pad': lambda: lilypad(), 'water/pad_pink': lambda: lilypad('#ff9fc4'), 'water/pad_white': lambda: lilypad('#ffffff'), 'water/frogpad': lambda: lilypad(None, True),
    'water/reeds': reeds, 'water/rock': wetrock, 'water/duck': lambda: duck('#ffffff'), 'water/duckling': lambda: duck('#ffe066'),
    'water/koi_orange': lambda: koi('#ff8f4a', '#ffffff'), 'water/koi_white': lambda: koi('#ffffff', '#ff6f5a'), 'water/koi_gold': lambda: koi('#ffd34a', '#ff8f4a'),
    'forest/tree': lambda: tree(1), 'forest/tree2': lambda: tree(5), 'forest/appletree': lambda: tree(3, '#ff5f5f'), 'forest/pine': lambda: pine(0), 'forest/pine2': lambda: pine(0.4),
    'forest/mushrooms': mushrooms, 'forest/shroom_red': lambda: mushroom('#f2584f'), 'forest/shroom_orange': lambda: mushroom('#ffab3d'), 'forest/shroom_purple': lambda: mushroom('#b99cf0'),
    'forest/stump': stump, 'forest/log': log, 'forest/bush_berry': lambda: bush('#ff5f7e'), 'forest/bush_blue': lambda: bush('#6f86f0'), 'forest/bush': lambda: bush(None),
    'forest/rock': rock, 'forest/fern': fern, 'forest/daisy': lambda: daisy('#ffffff'), 'forest/daisy_pink': lambda: daisy('#ffc1d6'),
}

for name, build in PROPS.items():
    if ONLY and name not in ONLY: continue
    MATS.clear(); s = reset(); size = build()
    objs = [o for o in bpy.data.objects if o.type == 'MESH']
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0)); floor = bpy.context.object; floor.is_shadow_catcher = True
    cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = size
    tint = SHADOW.get(name, (24, 62, 40)); off = 0 if tint is None else size
    co = bpy.data.objects.new('c', cam); s.collection.objects.link(co); co.location = (off * 0.04, -off * 0.05, 30); s.camera = co
    tmp = os.path.join(OUT, '_tmp'); dst = os.path.join(OUT, name + '.webp'); os.makedirs(os.path.dirname(dst), exist_ok=True)
    # pass 1: the prop alone; pass 2: only the shadow it casts. Combined below, so no light haze ends up around the sprite.
    floor.hide_render = True
    s.render.filepath = tmp + '_obj.png'; bpy.ops.render.render(write_still=True)
    obj = Image.open(tmp + '_obj.png').convert('RGBA')
    if tint is not None:
        floor.hide_render = False
        for o in objs: o.visible_camera = False
        s.cycles.samples = 48
        s.render.filepath = tmp + '_sh.png'; bpy.ops.render.render(write_still=True)
        shd = Image.open(tmp + '_sh.png').convert('RGBA'); os.remove(tmp + '_sh.png')
        r, g, b, al = shd.split(); lum = ImageChops.lighter(ImageChops.lighter(r, g), b)
        # cut the faint ambient haze, keep the real shadow
        alpha = ImageChops.multiply(al, ImageChops.invert(lum)).point(lambda v: max(0, min(150, int((v - 34) * 1.5)))).filter(ImageFilter.GaussianBlur(1.2))
        shadow = Image.new('RGBA', obj.size, (*tint, 0)); shadow.putalpha(alpha); obj = Image.alpha_composite(shadow, obj)
    obj.save(dst, quality=88, method=6); os.remove(tmp + '_obj.png')
    print('rendered', name, flush=True)
