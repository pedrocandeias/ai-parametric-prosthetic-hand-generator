"""Render a model-card thumbnail of a HandFab model in Blender.

Usage (see render.sh, which also exports the model):
    blender -b --factory-startup -P scripts/render-thumbnails/render.py -- <in.3mf> <out.webp> '<view json>' [preview]

<in.3mf> is the model assembled at its defaults, exported by OpenSCAD with its colours.
<view json> (from views.json): rotate [x,y,z] degrees applied to the model, optional azimuth
and elevation of the camera in degrees (default 60 / 32, the same for every model), lens (mm)
and margin (fraction of the frame).
The background is transparent with a soft contact shadow, so the card's own background
shows through. `preview` renders small and fast to check the framing.
"""
import bpy, json, math, sys, zipfile
import xml.etree.ElementTree as ET
from mathutils import Euler, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
src, out, view = argv[0], argv[1], json.loads(argv[2])
preview = len(argv) > 3 and argv[3] == "preview"
SCALE = 0.01  # millimetres to scene units

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# ---- read the 3MF: one mesh, a colour per triangle ---------------------------------------
NS = {"c": "http://schemas.microsoft.com/3dmanufacturing/core/2015/02"}
root = ET.fromstring(zipfile.ZipFile(src).read("3D/3dmodel.model"))
colours = {}
for bm in root.iter("{%s}basematerials" % NS["c"]):
    colours[bm.get("id")] = [b.get("displaycolor") for b in bm.findall("c:base", NS)]
verts, faces, fmat = [], [], []
keys = []  # (pid, index) -> material slot
for obj in root.iter("{%s}object" % NS["c"]):
    mesh = obj.find("c:mesh", NS)
    if mesh is None:
        continue
    base = len(verts)
    for v in mesh.find("c:vertices", NS):
        verts.append((float(v.get("x")) * SCALE, float(v.get("y")) * SCALE, float(v.get("z")) * SCALE))
    opid, oidx = obj.get("pid"), obj.get("pindex", "0")
    for t in mesh.find("c:triangles", NS):
        faces.append((base + int(t.get("v1")), base + int(t.get("v2")), base + int(t.get("v3"))))
        key = (t.get("pid", opid), t.get("p1", oidx))
        if key not in keys:
            keys.append(key)
        fmat.append(keys.index(key))

me = bpy.data.meshes.new("model")
me.from_pydata(verts, [], faces)
me.update()
ob = bpy.data.objects.new("model", me)
scene.collection.objects.link(ob)

def srgb(h):
    return [pow(int(h[i:i + 2], 16) / 255, 2.2) for i in (1, 3, 5)]

for pid, idx in keys:
    hexc = (colours.get(pid) or ["#D9DCE1"])[int(idx)] if pid in colours else "#D9DCE1"
    if hexc.upper().startswith("#F9D72C"):  # OpenSCAD's default yellow = no colour set
        hexc = "#D9DCE1"
    m = bpy.data.materials.new(hexc)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*srgb(hexc), 1)
    b.inputs["Roughness"].default_value = 0.42          # matte printed plastic
    b.inputs["Coat Weight"].default_value = 0.15
    b.inputs["Coat Roughness"].default_value = 0.3
    me.materials.append(m)
me.polygons.foreach_set("material_index", fmat)

# orientation, then sit on the floor centred on the origin
ob.rotation_euler = Euler([math.radians(a) for a in view.get("rotate", [0, 0, 0])])
bpy.context.view_layer.update()
ws = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
lo = Vector([min(p[i] for p in ws) for i in range(3)])
hi = Vector([max(p[i] for p in ws) for i in range(3)])
ob.location -= Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
bpy.context.view_layer.update()
size = hi - lo

bpy.context.view_layer.objects.active = ob
ob.select_set(True)
bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))

# ---- floor that only catches the shadow ---------------------------------------------------
bpy.ops.mesh.primitive_plane_add(size=60)
floor = bpy.context.active_object
floor.is_shadow_catcher = True

# ---- lights: large soft key, fill, rim -----------------------------------------------------
def area(name, loc, power, sz, colour=(1, 1, 1)):
    d = bpy.data.lights.new(name, "AREA")
    d.energy, d.size, d.color = power, sz, colour
    o = bpy.data.objects.new(name, d)
    o.location = loc
    scene.collection.objects.link(o)
    o.rotation_euler = (Vector((0, 0, size.z / 2)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

r = max(size.length, 1e-3)
area("key", (-1.2 * r, -1.6 * r, 2.2 * r), 160 * r * r, 1.4 * r, (1.0, 0.97, 0.93))
area("fill", (1.8 * r, -0.8 * r, 0.9 * r), 45 * r * r, 2.0 * r, (0.92, 0.96, 1.0))
area("rim", (0.6 * r, 2.0 * r, 1.6 * r), 90 * r * r, 1.0 * r)

world = bpy.data.worlds.new("world")
scene.world = world
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.9, 0.92, 0.95, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.25

# ---- camera framing the model's bounding sphere -------------------------------------------
cam_d = bpy.data.cameras.new("cam")
cam_d.lens = view.get("lens", 70)
cam = bpy.data.objects.new("cam", cam_d)
scene.collection.objects.link(cam)
scene.camera = cam
az, el = math.radians(view.get("azimuth", 60)), math.radians(view.get("elevation", 32))
target = Vector((0, 0, size.z / 2))
radius = size.length / 2
fov = 2 * math.atan(cam_d.sensor_width / (2 * cam_d.lens))
dist = radius / math.sin(fov / 2) * (1 - view.get("margin", 0.04))
direction = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))
cam.location = target + direction * dist
cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()

# Fit: centre the model's projected outline in the frame and size it to the margin.
from bpy_extras.object_utils import world_to_camera_view
scene.render.resolution_x = scene.render.resolution_y = 1000  # square, for the projection
step = max(1, len(me.vertices) // 20000)
pts = [ob.matrix_world @ me.vertices[i].co for i in range(0, len(me.vertices), step)]
margin = view.get("margin", 0.07)
for _ in range(6):
    bpy.context.view_layer.update()
    uv = [world_to_camera_view(scene, cam, p) for p in pts]
    u0, u1 = min(p.x for p in uv), max(p.x for p in uv)
    v0, v1 = min(p.y for p in uv), max(p.y for p in uv)
    m = cam.matrix_world.to_3x3()
    span = max(u1 - u0, v1 - v0)
    # move sideways/up by the outline's offset from the centre (in frame units at this distance)
    width = 2 * dist * math.tan(fov / 2)
    cam.location += m @ Vector((((u0 + u1) / 2 - 0.5) * width, ((v0 + v1) / 2 - 0.5) * width, 0))
    # move along the view axis so the outline fills (1 - 2*margin) of the frame
    new = dist * span / (1 - 2 * margin)
    cam.location += m @ Vector((0, 0, new - dist))
    dist = new

# ---- render settings -----------------------------------------------------------------------
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 24 if preview else 256
scene.cycles.use_denoising = True
scene.render.film_transparent = True
scene.render.resolution_x = scene.render.resolution_y = 400 if preview else 1024
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Medium High Contrast"
scene.render.image_settings.file_format = "PNG" if preview else "WEBP"
scene.render.image_settings.color_mode = "RGBA"
if not preview:
    scene.render.image_settings.quality = 88
scene.render.filepath = out
bpy.ops.render.render(write_still=True)
print("wrote", out)
