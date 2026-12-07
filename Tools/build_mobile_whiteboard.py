"""Build a freestanding mobile whiteboard from the user reference 02-85.jpg.

blender --background --factory-startup --python-exit-code 1 --python Tools/build_mobile_whiteboard.py
Metres, Blender Z up / -Y front; GLB converts to Godot Y up / +Z front.
Only this asset is exported. Existing kitchen models and scenes are untouched.
"""
import json
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "Assets" / "Props"
PREVIEWS = ROOT / "Temp" / "mobile-whiteboard"
ASSETS.mkdir(parents=True, exist_ok=True)
PREVIEWS.mkdir(parents=True, exist_ok=True)

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
for group in list(bpy.data.collections):
    bpy.data.collections.remove(group)
scene = bpy.context.scene
scene.unit_settings.system = "METRIC"
scene.unit_settings.scale_length = 1.0
bpy.context.preferences.filepaths.save_version = 0


def collection(name):
    group = bpy.data.collections.new(name)
    scene.collection.children.link(group)
    return group


asset = collection("01_Mobile_Whiteboard_Asset")
studio = collection("90_Preview_Studio")


def material(name, color, roughness, metallic=0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_backface_culling = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Specular IOR Level"].default_value = .25 if metallic < .2 else .5
    return mat


enamel = material("Whiteboard_White_Enamel", (.84, .86, .87), .29)
aluminum = material("Whiteboard_Satin_Aluminum", (.66, .69, .71), .29, .85)
steel = material("Whiteboard_Black_Powdercoat", (.007, .009, .010), .48)
rubber = material("Whiteboard_Rubber", (.004, .005, .006), .78)
caps = material("Whiteboard_Corner_Plastic", (.035, .040, .040), .60)
nickel = material("Whiteboard_Axle_Metal", (.42, .46, .48), .23, .92)


def empty(name, location=(0, 0, 0), parent=None):
    obj = bpy.data.objects.new(name, None)
    asset.objects.link(obj)
    obj.parent = parent
    obj.location = location
    obj.empty_display_type = "PLAIN_AXES"
    obj.empty_display_size = .05
    return obj


root = empty("Mobile_Whiteboard")
root["reference"] = "User-supplied 02-85.jpg; dimensions estimated from proportions"
root["front_axis"] = "Blender -Y / Godot +Z"
root["board_outer_size_m"] = [1.2, .72]
root["scope"] = "Independent prop; no kitchen replacement, gameplay or collision"
stand = empty("Stand_Assembly", parent=root)
pivot = empty("Board_Pivot", (0, 0, 1.115), root)
pivot["rotation_axis"] = "Local X, through both side knobs"


def adopt(obj, name, mat, parent):
    obj.name = name
    for group in list(obj.users_collection):
        group.objects.unlink(obj)
    asset.objects.link(obj)
    obj.parent = parent
    obj.data.materials.append(mat)
    return obj


def finish(obj, bevel=0, segments=3):
    bpy.context.view_layer.objects.active = obj
    if bevel:
        mod = obj.modifiers.new("Edge_Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = segments
        bpy.ops.object.modifier_apply(modifier=mod.name)
    for face in obj.data.polygons:
        face.use_smooth = True
    mod = obj.modifiers.new("Face_Weighted_Normals", "WEIGHTED_NORMAL")
    mod.keep_sharp = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return obj


def box(name, location, size, mat, parent=stand, bevel=.0015):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    obj = bpy.context.object
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(adopt(obj, name, mat, parent), bevel)


def cylinder(name, location, radius, depth, mat, parent=stand, axis="Z", vertices=32):
    rotation = {"X": (0, math.pi / 2, 0), "Y": (math.pi / 2, 0, 0), "Z": (0, 0, 0)}[axis]
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth,
                                      location=location, rotation=rotation)
    obj = adopt(bpy.context.object, name, mat, parent)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return finish(obj, min(.0008, depth / 5))


def beam(name, start, end, width, depth, mat, parent=stand):
    direction = Vector(end) - Vector(start)
    obj = box(name, (Vector(start) + Vector(end)) / 2, (width, depth, direction.length), mat, parent)
    obj.rotation_euler = direction.to_track_quat("Z", "Y").to_euler()
    return obj


def join(name, parts):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    parts[0].name = name
    return parts[0]


# The narrow silver extrusion surrounds an inset white sandwich panel.
box("Board_Core", (0, 0, 0), (1.176, .014, .696), enamel, pivot, .001)
rails = []
for sign in (-1, 1):
    rails.append(box("Rail_Horizontal", (0, 0, sign * .353), (1.20, .028, .014), aluminum, pivot, .002))
    rails.append(box("Rail_Vertical", (sign * .593, 0, 0), (.014, .028, .72), aluminum, pivot, .002))
join("Aluminum_Frame", rails)


def writing_surface(name, y, back=False):
    w, h = .586, .346
    points = [(-w, y, -h), (w, y, -h), (w, y, h), (-w, y, h)]
    if back:
        points = [(w, y, -h), (-w, y, -h), (-w, y, h), (w, y, h)]
    mesh = bpy.data.meshes.new(name + "_Mesh")
    mesh.from_pydata(points, [], [(0, 1, 2, 3)])
    mesh.update()
    uv = mesh.uv_layers.new(name="UVMap")
    for loop, coord in zip(uv.data, [(0, 0), (1, 0), (1, 1), (0, 1)]):
        loop.uv = coord
    obj = bpy.data.objects.new(name, mesh)
    asset.objects.link(obj)
    obj.parent = pivot
    obj.data.materials.append(enamel)
    obj["replaceable_surface"] = "Independent writing face; material slot 0, full 0-1 UV"
    obj["surface_size_m"] = [w * 2, h * 2]
    return obj


front = writing_surface("Writing_Surface_Front", -.0073)
back = writing_surface("Writing_Surface_Back", .0073, True)
trim = []
for y in (-.0141, .0141):
    for sign in (-1, 1):
        trim.append(box("Extrusion_Inner_Lip", (0, y, sign * .348), (1.17, .0007, .0014), aluminum, pivot, .0003))
        trim.append(box("Extrusion_Inner_Lip", (sign * .588, y, 0), (.0014, .0007, .69), aluminum, pivot, .0003))
join("Aluminum_Inner_Lips", trim)
corners, screws = [], []
for x in (-.591, .591):
    for z in (-.351, .351):
        corners.append(box("Corner_Cap", (x, 0, z), (.018, .031, .018), caps, pivot, .003))
        for y in (-.016, .016):
            screws.append(cylinder("Corner_Fastener", (x, y, z), .0022, .0012, nickel, pivot, "Y", 16))
join("Corner_Caps", corners)
join("Corner_Fasteners", screws)
box("Top_Centre_Badge", (0, -.0148, .353), (.038, .001, .007), caps, pivot, .0005)

# The post tops reach the pivot, with clear space beneath the panel and two braces.
posts = []
for x in (-.628, .628):
    posts.append(box("Upright", (x, 0, .631), (.028, .032, 1.036), steel))
    box("Upright_Top_Plug", (x, 0, 1.15), (.026, .030, .005), rubber, bevel=.001)
join("Stand_Uprights", posts)
join("Stand_Crossbars", [box("Crossbar", (0, .004, z), (1.256, .028, .027), steel)
                         for z in (.196, .546)])
for x in (-.628, .628):
    feet = []
    for sign in (-1, 1):
        feet.append(beam("Foot", (x, 0, .116), (x, sign * .215, .077), .030, .026, steel))
    join("Left_Foot" if x < 0 else "Right_Foot", feet)

# Side axles, collars and black fluted hand knobs match the reference silhouette.
for sign, side in [(-1, "Left"), (1, "Right")]:
    cylinder(side + "_Axle", (sign * .620, 0, 1.115), .0065, .068, nickel, axis="X")
    cylinder(side + "_Pivot_Collar", (sign * .609, 0, 1.115), .014, .015, rubber, axis="X")
    cylinder(side + "_Knob_Hub", (sign * .650, 0, 1.115), .014, .020, steel, axis="X")
    points = []
    segments = 96
    for x in (sign * .657, sign * .677):
        for index in range(segments):
            angle = 2 * math.pi * index / segments
            radius = .021 + .0011 * math.cos(angle * 12)
            points.append((x, math.cos(angle) * radius, 1.115 + math.sin(angle) * radius))
    faces = [tuple(reversed(range(segments))), tuple(range(segments, segments * 2))]
    faces += [(index, (index + 1) % segments, (index + 1) % segments + segments, index + segments)
              for index in range(segments)]
    mesh = bpy.data.meshes.new(side + "_Knob_Mesh")
    mesh.from_pydata(points, [], faces)
    mesh.update()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    knob = bpy.data.objects.new(side + "_Adjustment_Knob", mesh)
    asset.objects.link(knob)
    knob.parent = stand
    knob.data.materials.append(rubber)
    finish(knob, .0007, 2)

# Four complete casters: swivel stems, forks, paired rubber wheels and hub caps.
for index, (x, y, angle) in enumerate([(-.628, -.215, -12), (.628, -.215, 18),
                                        (-.628, .215, 15), (.628, .215, -25)], 1):
    caster = empty("Caster_%02d" % index, (x, y, 0), stand)
    caster.rotation_euler.z = math.radians(angle)
    metal_parts = [cylinder("Swivel_Stem", (0, 0, .076), .0055, .025, nickel, caster),
                   cylinder("Swivel_Bearing", (0, 0, .063), .015, .007, steel, caster),
                   box("Fork_Top", (0, .006, .059), (.042, .032, .005), steel, caster, .001)]
    for sx in (-1, 1):
        metal_parts.append(box("Fork_Side", (sx * .018, .009, .044), (.003, .030, .031), steel, caster, .001))
    metal_parts.append(cylinder("Wheel_Axle", (0, .012, .025), .0035, .042, nickel, caster, "X", 16))
    join("Caster_%02d_Fork" % index, metal_parts)
    wheels, hubs = [], []
    for sx in (-1, 1):
        wheels.append(cylinder("Rubber_Wheel", (sx * .009, .012, .025), .025, .013, rubber, caster, "X"))
        hubs.append(cylinder("Wheel_Hub", (sx * .016, .012, .025), .009, .002, caps, caster, "X", 24))
    join("Caster_%02d_Wheels" % index, wheels)
    join("Caster_%02d_Hubs" % index, hubs)

# Validate the actual exported geometry, including its ground-level origin.
bpy.context.view_layer.update()
meshes = [obj for obj in asset.objects if obj.type == "MESH"]
for obj in meshes:
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    assert all(face.calc_area() > 1e-14 for face in bm.faces), obj.name
    if obj not in (front, back):
        assert all(edge.is_manifold for edge in bm.edges), obj.name
        assert bm.calc_volume(signed=True) > 0, obj.name
    bm.free()
    obj.data.calc_loop_triangles()
    assert all(abs(value - 1.0) < 1e-6 for value in obj.scale), obj.name
assert front.data.polygons[0].normal.y < -.99
assert back.data.polygons[0].normal.y > .99
points = [obj.matrix_world @ vertex.co for obj in meshes for vertex in obj.data.vertices]
minimum = Vector(tuple(min(point[axis] for point in points) for axis in range(3)))
maximum = Vector(tuple(max(point[axis] for point in points) for axis in range(3)))
assert abs(minimum.z) < 1e-5 and abs(maximum.z - 1.475) < 1e-5, (minimum, maximum)
stats = {"dimensions_m_blender_xyz": list(maximum - minimum), "bounds_min": list(minimum),
         "bounds_max": list(maximum), "meshes": len(meshes),
         "triangles": sum(len(obj.data.loop_triangles) for obj in meshes),
         "materials": len({mat.name for obj in meshes for mat in obj.data.materials}),
         "writing_surface_m": [1.172, .692]}
(PREVIEWS / "geometry.json").write_text(json.dumps(stats, indent=2), encoding="utf-8")
print("WHITEBOARD_GEOMETRY_OK", json.dumps(stats), flush=True)
bpy.ops.object.select_all(action="DESELECT")
for obj in asset.objects:
    obj.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(ASSETS / "mobile-whiteboard.glb"), export_format="GLB",
                          use_selection=True, export_extras=True, export_cameras=False, export_lights=False)


def studio_object(obj, name):
    obj.name = name
    for group in list(obj.users_collection):
        group.objects.unlink(obj)
    studio.objects.link(obj)
    return obj


def aim(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


bpy.ops.mesh.primitive_plane_add(size=200)
floor = studio_object(bpy.context.object, "Preview_Floor")
floor.data.materials.append(material("Preview_Warm_Gray", (.68, .69, .68), .88))
for name, position, energy, size in [("Preview_Key", (-3, -4, 5), 650, 4),
                                       ("Preview_Fill", (3, -2, 3), 350, 3),
                                       ("Preview_Rim", (1, 3, 4), 700, 3)]:
    data = bpy.data.lights.new(name, "AREA")
    data.energy, data.size = energy, size
    obj = bpy.data.objects.new(name, data)
    studio.objects.link(obj)
    obj.location = position
    aim(obj, (0, 0, .8))
scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (.65, .68, .72, 1)
scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = .35
scene.render.engine = "CYCLES"
scene.cycles.samples = 32
scene.cycles.use_denoising = True
scene.render.image_settings.file_format = "PNG"
scene.render.resolution_percentage = 100
scene.view_settings.view_transform = "AgX"
scene.view_settings.exposure = 0.0


def camera(name, position, target, scale):
    data = bpy.data.cameras.new(name)
    obj = bpy.data.objects.new(name, data)
    studio.objects.link(obj)
    obj.location = position
    data.type = "ORTHO"
    data.ortho_scale = scale
    data.clip_start = .01
    aim(obj, target)
    return obj


hero = camera("Preview_Hero", (2.2, -4.2, 2.0), (0, 0, .76), 1.83)
front_cam = camera("Preview_Front", (0, -5, .76), (0, 0, .76), 1.72)
rear_cam = camera("Preview_Rear", (-2.1, 4.2, 1.9), (0, 0, .76), 1.83)
detail = camera("Preview_Knob", (1.6, -1.5, 1.55), (.58, 0, 1.115), .34)
for cam, filename, size in [(hero, "hero.png", 1536), (front_cam, "front.png", 1280),
                             (rear_cam, "rear.png", 1280), (detail, "knob-detail.png", 1024)]:
    scene.camera = cam
    scene.render.resolution_x = size
    scene.render.resolution_y = size
    scene.render.filepath = str(PREVIEWS / filename)
    bpy.ops.render.render(write_still=True)
    print("WHITEBOARD_RENDER_OK", filename, flush=True)

scene.camera = hero
studio.hide_viewport = True
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == "VIEW_3D":
            space = area.spaces.active
            space.clip_start = .01
            space.shading.color_type = "MATERIAL"
            space.region_3d.view_location = (0, 0, .76)
            space.region_3d.view_distance = 2.5
            space.region_3d.view_rotation = hero.rotation_euler.to_quaternion()
bpy.ops.object.select_all(action="DESELECT")
root.select_set(True)
bpy.context.view_layer.objects.active = root
bpy.ops.wm.save_as_mainfile(filepath=str(ASSETS / "mobile-whiteboard.blend"))
print("WHITEBOARD_COMPLETE", ASSETS / "mobile-whiteboard.blend", flush=True)
