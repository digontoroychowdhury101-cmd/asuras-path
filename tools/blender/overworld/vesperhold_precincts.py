"""Vesperhold side-keep kit and three procedural look-development scenes.

One Blender unit per stud. Dimensions are X width/run, Z height, Y depth.
Front is -Y; the GLB exporter converts to Y up. Every piece pivots at its foot.
Run: blender -b --python-exit-code 1 -P tools/blender/overworld/vesperhold_precincts.py
Optional Blender arguments after --: exports-only, renders-only, nave, viaduct, ossuary.
"""

from math import ceil, cos, exp, pi, sin, sqrt
from pathlib import Path
from random import Random
import sys

import bpy
import numpy as np
from mathutils import Euler, Vector
from mathutils.noise import fractal


ROOT = Path(__file__).resolve().parents[3]
EXPORTS = ROOT / "work/vesperhold-claude/precincts"
RENDERS = ROOT / "outputs/claude-open-world-2026-11-14/kit/vesperhold"
TRI_LIMIT = 18_000
MAP_SIZE = 2048
SLATE = (0, 1, 2, 3)
TRIM = (1, 4, 5)
LICHEN = (6, 7)
FROST = (8, 9)
BONE = (10, 11)
SHADOW = (12, 13)
ROOF = (0, 2, 14)
RUST = (15,)


def noise_tile(rng, cells, size):
    grid = rng.random((cells, cells), dtype=np.float32)
    q = np.arange(size) * cells / size
    i = q.astype(int)
    j = (i + 1) % cells
    f = (q - i).astype(np.float32)
    f = f * f * (3 - 2 * f)
    a = grid[i[:, None], i] * (1 - f) + grid[i[:, None], j] * f
    b = grid[j[:, None], i] * (1 - f) + grid[j[:, None], j] * f
    return a * (1 - f[:, None]) + b * f[:, None]


def packed_image(name, rgba, data=False):
    image = bpy.data.images.new(name, MAP_SIZE, MAP_SIZE, alpha=False)
    if data:
        image.colorspace_settings.name = "Non-Color"
    image.pixels.foreach_set(np.ascontiguousarray(rgba).ravel())
    image.update()
    image.file_format = "PNG"
    image.pack()
    return image


def atlas_material():
    palette = (
        (.218, .231, .250), (.269, .284, .303), (.183, .196, .220), (.241, .242, .246),
        (.318, .330, .343), (.281, .301, .317), (.231, .254, .229), (.277, .286, .226),
        (.490, .540, .591), (.635, .681, .710), (.650, .606, .486), (.488, .440, .333),
        (.103, .114, .128), (.136, .135, .126), (.287, .301, .321), (.321, .220, .151),
    )
    color, normal, roughness = (np.ones((MAP_SIZE, MAP_SIZE, 4), np.float32) for _ in range(3))
    size = MAP_SIZE // 4
    for index, rgb in enumerate(palette):
        rng = np.random.default_rng(505 + index)
        broad, medium, fine, pits = [noise_tile(rng, cells, size) for cells in (5, 19, 53, 151)]
        height = broad * .23 + medium * .30 + fine * .29 + pits * .18
        veins = np.maximum(0, .085 - abs(medium - .47)) * (broad > .54)
        shade = (height - .5) * .34 - veins * .75
        shade -= np.maximum(0, .31 - pits) * .24
        if index in (6, 7, 8, 9):
            coverage = np.clip((broad * .73 + medium * .27 - .37) * 3, 0, 1)
        else:
            coverage = np.ones_like(broad)
        base = np.array((.210, .226, .245), dtype=np.float32)
        y, x = divmod(index, 4)
        area = np.s_[y * size:(y + 1) * size, x * size:(x + 1) * size]
        color[area][:, :, :3] = np.clip(base + (np.array(rgb) - base) * coverage[..., None] + shade[..., None], 0, 1)
        dy, dx = np.gradient(height - veins)
        n = np.stack((-dx * 4.5, -dy * 4.5, np.ones_like(dx)), axis=-1)
        normal[area][:, :, :3] = .5 + .5 * n / np.linalg.norm(n, axis=-1, keepdims=True)
        r = np.clip(.83 + (fine - .5) * .18 + (broad - .5) * .12, .61, .98)
        roughness[area][:, :, :3] = r[..., None]

    material = bpy.data.materials.new("Vesp_Precinct_Stone")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    shader = nodes.get("Principled BSDF")
    shader.inputs["Specular IOR Level"].default_value = .24
    for label, pixels, is_data, socket in (
        ("Color", color, False, "Base Color"),
        ("Roughness", roughness, True, "Roughness"),
        ("Normal", normal, True, "Normal"),
    ):
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = packed_image(f"Vesp_Precinct_{label}", pixels, is_data)
        if label == "Normal":
            mapping = nodes.new("ShaderNodeNormalMap")
            mapping.inputs["Strength"].default_value = .58
            links.new(tex.outputs["Color"], mapping.inputs["Color"])
            links.new(mapping.outputs["Normal"], shader.inputs[socket])
        elif label == "Roughness":
            channels = nodes.new("ShaderNodeSeparateColor")
            links.new(tex.outputs["Color"], channels.inputs["Color"])
            links.new(channels.outputs["Green"], shader.inputs[socket])
        else:
            links.new(tex.outputs["Color"], shader.inputs[socket])
    return material


class Stonework:
    def __init__(self, seed):
        self.rng = Random(seed)
        self.vertices = []
        self.faces = []
        self.tiles = []
        self.smooth = []

    def add(self, vertices, faces, tiles, smooth=False, frost=0):
        offset = len(self.vertices)
        self.vertices.extend(tuple(v) for v in vertices)
        for face in faces:
            a, b, c = (Vector(vertices[i]) for i in face[:3])
            normal = (b - a).cross(c - a).normalized()
            choice = FROST if normal.z > .63 and self.rng.random() < frost else tiles
            self.faces.append(tuple(offset + i for i in face))
            self.tiles.append(self.rng.choice(choice))
            self.smooth.append(smooth)

    def solid(self, outline, depth, axis, tiles, bevel=.08, frost=0, transform=None, plain=False):
        """Extrude a CCW profile in X/Z or X/Y with chipped, bevelled ends."""
        count = len(outline)
        cx, cy = (sum(p[i] for p in outline) / count for i in range(2))
        depth0, depth1 = depth
        lip = min(bevel, (depth1 - depth0) * .24)
        vertices = []
        rings = ((depth0, False), (depth1, False)) if plain else (
            (depth0, True), (depth0 + lip, False), (depth1 - lip, False), (depth1, True))
        for distance, inset in rings:
            for u, v in outline:
                d = max(.001, sqrt((u - cx) ** 2 + (v - cy) ** 2))
                if inset:
                    k = min(.22, bevel / d)
                    u, v = u + (cx-u) * k, v + (cy-v) * k
                point = (u, distance, v) if axis == "Y" else (u, v, distance)
                vertices.append(transform(Vector(point)) if transform else point)
        last = len(rings) - 1
        faces = [tuple(range(count - 1, -1, -1)), tuple(range(last * count, (last + 1) * count))]
        for layer in range(last):
            for i in range(count):
                j = (i + 1) % count
                base = layer * count
                faces.append((base + i, base + j, base + count + j, base + count + i))
        if axis == "Y":
            faces = [tuple(reversed(face)) for face in faces]
        self.add(vertices, faces, tiles, frost=frost)

    def block(self, x, y, z, w, d, h, tiles=SLATE, wear=.22, frost=0, transform=None):
        chip = min(w, h) * wear
        cuts = [self.rng.uniform(.26, 1) * chip for _ in range(4)]
        a, b, c, e = cuts
        l, r, t = x - w / 2, x + w / 2, z + h
        outline = ([(l+a,z), (r-b,z), (r,z+b), (r,t-c), (r-c,t), (l+e,t), (l,t-e), (l,z+a)]
                   if wear else [(l,z), (r,z), (r,t), (l,t)])
        bevel = min(.15, .16 * min(w, d, h))
        self.solid(outline, (y-d/2, y+d/2), "Y", tiles, bevel, frost, transform)

    def add_mesh(self, vertices, polys, pick):
        """Append an existing mesh; pick(index, poly) chooses each face's atlas tile."""
        offset = len(self.vertices)
        self.vertices.extend(tuple(v) for v in vertices)
        for i, poly in enumerate(polys):
            self.faces.append(tuple(offset + k for k in poly))
            self.tiles.append(pick(i, poly))
            self.smooth.append(False)

    def ellipsoid(self, center, size, tiles, sides=10, rings=5, rotation=0):
        tx, ty, tz = center
        sx, sy, sz = size
        vertices = [(tx, ty, tz - sz)]
        for row in range(1, rings):
            lat = -pi / 2 + pi * row / rings
            for k in range(sides):
                a = k * 2 * pi / sides
                x, y = sx * cos(a) * cos(lat), sy * sin(a) * cos(lat)
                vertices.append((tx + x*cos(rotation)-y*sin(rotation), ty+x*sin(rotation)+y*cos(rotation), tz+sz*sin(lat)))
        vertices.append((tx, ty, tz + sz))
        faces = [(0, 1 + (k + 1) % sides, 1 + k) for k in range(sides)]
        for row in range(rings - 2):
            n = 1 + row * sides
            for k in range(sides):
                j = (k + 1) % sides
                faces.append((n + k, n + j, n + j + sides, n + k + sides))
        end = len(vertices) - 1
        faces.extend((end, end - sides + k, end - sides + (k+1)%sides) for k in range(sides))
        self.add(vertices, faces, tiles, smooth=True)

    def object(self, name, mat, collection):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        mesh.update()
        mesh.materials.append(mat)
        uv = mesh.uv_layers.new(name="Stone UV")
        rng = Random(21)
        for face, tile, smooth in zip(mesh.polygons, self.tiles, self.smooth):
            face.use_smooth = smooth
            axis = max(range(3), key=lambda k: abs(face.normal[k]))
            u, v = ((1, 2), (0, 2), (0, 1))[axis]
            im_y, im_x = divmod(tile, 4)
            used = [mesh.vertices[mesh.loops[i].vertex_index].co for i in face.loop_indices]
            lo_u, lo_v = min(p[u] for p in used), min(p[v] for p in used)
            scale = .85 / max(2.6, max(p[u] for p in used) - lo_u, max(p[v] for p in used) - lo_v)
            shift_u, shift_v = rng.uniform(.02, .10), rng.uniform(.02, .10)
            for loop, p in zip(face.loop_indices, used):
                uv.data[loop].uv = (
                    (im_x + shift_u + (p[u] - lo_u) * scale) / 4,
                    (im_y + shift_v + (p[v] - lo_v) * scale) / 4,
                )
        obj = bpy.data.objects.new(name, mesh)
        collection.objects.link(obj)
        return obj


def lancet(radius, spring, z):
    if z < spring:
        return radius
    lift = z - spring
    return max(0, sqrt(max(0, 4 * radius**2 - lift**2)) - radius)


def pointed(radius, spring, thickness, steps=10):
    inner, outer = [], []
    for side in (-1, 1):
        for i in range(steps + 1):
            if side < 0 and i == steps:
                continue
            t = ((steps - i) if side > 0 else i) * pi / (3 * steps)
            inner.append((side * radius * (2 * cos(t) - 1), spring + 2 * radius * sin(t)))
            outer.append((side * (radius + thickness) * (2 * cos(t) - 1), spring + 2 * (radius + thickness) * sin(t)))
    return inner, outer


def arch(m, x, y, r, spring, thickness, depth, tiles=TRIM, steps=10):
    inner, outer = pointed(r, spring, thickness, steps)
    for i in range(len(inner)-1):
        wedge = [inner[i], inner[i+1], outer[i+1], outer[i]]
        cx, cz = (sum(p[k] for p in wedge)/4 for k in range(2))
        wedge = [(x+cx + .969*(u-cx), cz+.969*(v-cz)) for u, v in wedge]
        m.solid(wedge, (y-depth/2, y+depth/2), "Y", tiles, .10, frost=.15)


def circle_stones(m, x, y, z, radii, depth, start=0, stop=2*pi, count=24, tiles=TRIM, plain=False):
    r0, r1 = radii
    for k in range(count):
        a = start + (stop-start)*(k+.024)/count
        b = start + (stop-start)*(k+.976)/count
        wedge = [(x+r*cos(t), z+r*sin(t)) for t, r in ((a,r0), (a,r1), (b,r1), (b,r0))]
        m.solid(wedge, (y-depth/2, y+depth/2), "Y", tiles, .075, frost=.12, plain=plain)


def radial_bar(m, x, y, z, angle, r0, r1, width, depth, tiles=TRIM):
    """Plain stone bar laid along a radius of a window centred at (x, z)."""
    c, s = cos(angle), sin(angle)
    outline = [(x + r*c - v*s, z + r*s + v*c) for r, v in ((r0, -width/2), (r1, -width/2), (r1, width/2), (r0, width/2))]
    m.solid(outline, (y-depth/2, y+depth/2), "Y", tiles, .05, frost=.1, plain=True)


def courses(m, x0, x1, y, depth, z0, z1, void=None, brick=(4, 7), rise=2.5, crown=None, frost=.12):
    """Stack staggered ashlar, with wedge-cut ends up against each opening."""
    n = ceil((z1-z0)/rise)
    for row in range(n):
        a, b = z0 + (z1-z0)*row/n + .035, z0 + (z1-z0)*(row+1)/n - .035
        middle = (a+b)/2
        cuts = void(middle) if void else ()
        edges = [x0] + [v for left, right in cuts for v in (left(middle), right(middle))] + [x1]
        for segment in range(0, len(edges), 2):
            left, right = edges[segment:segment+2]
            left_edge = (lambda z: x0) if segment == 0 else cuts[segment//2-1][1]
            right_edge = (lambda z: x1) if segment == len(edges)-2 else cuts[segment//2][0]
            cursor = left
            while cursor < right - .04:
                step = m.rng.uniform(*brick)
                end = min(right, cursor + step)
                if right - end < brick[0] * .37:
                    end = right
                lb, lt = (left_edge(a), left_edge(b)) if cursor == left else (cursor, cursor)
                rb, rt = (right_edge(a), right_edge(b)) if end == right else (end, end)
                top_l, top_r = b, b
                if crown:
                    top_l, top_r = min(b, crown(lt)), min(b, crown(rt))
                    if max(top_l, top_r) < a + .08:
                        cursor = end
                        continue
                if rb > lb + .12 and rt > lt + .12:
                    stagger = m.rng.uniform(-.085, .085)
                    outline = [(lb+.05,a), (rb-.05,a), (rt-.05,max(a+.07,top_r)), (lt+.05,max(a+.07,top_l))]
                    m.solid(outline, (y-depth/2+stagger, y+depth/2+stagger), "Y", SLATE, .12, frost)
                cursor = end


def interval(x, width):
    return (lambda z: x-width(z), lambda z: x+width(z))


def rib(m, points, widths, tiles=TRIM, sides=8):
    """Faceted voussoirs with open fracture ends."""
    for i, (a,b) in enumerate(zip(points,points[1:])):
        a, b = Vector(a), Vector(b)
        tangent = (b-a).normalized()
        across = tangent.cross(Vector((1, 0, 0)))
        if across.length < .1:
            across = tangent.cross(Vector((0, 1, 0)))
        across.normalize()
        up = tangent.cross(across)
        verts = []
        for point, radius in ((a.lerp(b,.012),widths[i]), (a.lerp(b,.978),widths[i+1])):
            for k in range(sides):
                t = 2*pi*k/sides
                wobble = m.rng.uniform(.92,1.07)
                verts.append(point + radius*wobble*(cos(t)*across + sin(t)*up))
        faces = [tuple(reversed(range(sides))), tuple(range(sides,2*sides))]
        faces.extend((j,(j+1)%sides,(j+1)%sides+sides,j+sides) for j in range(sides))
        m.add(verts, faces, tiles, frost=.39)


def shaft(m, x, y, z0, z1, r0, r1, tiles=TRIM, sides=12, rings=1):
    """One closed, continuous drum with a little radial wobble; no open ends."""
    vertices = []
    for ring in range(rings + 1):
        t = ring / rings
        radius = r0 + (r1 - r0) * t
        for k in range(sides):
            a = 2 * pi * k / sides
            w = m.rng.uniform(.985, 1.015)
            vertices.append((x + radius*w*cos(a), y + radius*w*sin(a), z0 + (z1 - z0) * t))
    faces = [tuple(range(sides - 1, -1, -1)), tuple(range(rings * sides, (rings + 1) * sides))]
    for ring in range(rings):
        for k in range(sides):
            j = (k + 1) % sides
            a = ring * sides
            faces.append((a + k, a + j, a + sides + j, a + sides + k))
    m.add(vertices, faces, tiles, frost=.2)


def nave_arcade():
    m = Stonework(68)
    for side in (-1, 1):
        x = side*11.5
        m.block(x, 1.3, 0, 7, 13, 1.7, TRIM, wear=.04)
        m.block(x, 1.3, 1.65, 6.6, 12.4, 1.05, TRIM, wear=.04)
        courses(m, x-3, x+3, 1.5, 9.6, 2.6, 35, brick=(2.9, 5), rise=2.5)
        # Engaged shafts: base drums sit on the upper plinth tier (top 2.7), capitals tuck
        # under the abacus (underside 33.2), and every drum overlaps its neighbour by 0.05.
        for dx, radius in ((0,1.18),(-side*2.1,.68),(side*2.25,.66)):
            sx = x + dx
            shaft(m, sx, -3.3, 2.65, 3.45, radius*1.30, radius*1.26)
            shaft(m, sx, -3.3, 3.40, 4.15, radius*1.12, radius*1.12)
            shaft(m, sx, -3.3, 4.10, 31.7, radius*1.02, radius*.98, rings=3)
            shaft(m, sx, -3.3, 31.65, 32.45, radius*1.12, radius*1.12)
            shaft(m, sx, -3.3, 32.40, 33.30, radius*1.12, radius*1.36)
        for z, w, d, h in ((33.2,6.9,11.4,.9),(34.1,7,12,1.38),(35.5,6.9,11.5,.85)):
            m.block(x, .4, z, w, d, h, TRIM, frost=.27)
        stump_y = 57.5 if side < 0 else 52.9
        courses(m, x-2.5, x+2.5, 3.5, 10, 36.1, stump_y, rise=2.1)
        for z in (1.4,16,29):
            m.block(x, 8.5, z, 5.7, 4.3, 2.7, SLATE, frost=.28)
        points = [(x,-3.3,36.3),(x,-4.4,38.4),(x+side*.65,-6.1,41.5),(x+side*1.2,-8.4,44.6),
                  (x+side*1.5,-10.6,46.8)]
        if side < 0:
            points += [(x-1.1,-12.8,49),(x-1.3,-13.1,50.6)]
        rib(m, points, [1.27,1.14,1,.92,.78,.75,.63][:len(points)])
        for dx, dy, z, h in ((.2,3.4,stump_y,1.2),(-.8,4.6,stump_y-.5,1.8),(.9,5.4,stump_y+.3,1.9)):
            m.block(x+dx,dy,z,2.2,3.0,h,LICHEN,frost=.8)

    arch(m,0,0,8.6,34,2.25,8.6)
    arch(m,0,-4.42,8.1,34,1.05,1.8)
    arch(m,0,4.28,8.25,34,.85,1.5)
    wedge = interval(0, lambda z: lancet(10.2,34,z))
    courses(m,-10.9,10.9,0,6.3,36,58.4,lambda z: [wedge] if z<51.55 else (),
            crown=lambda x: 49.7 + 7.1*max(0,1-abs(x+5)/8) + 1.25*sin(x*1.83), rise=1.95)
    return m


def west_front():
    m = Stonework(118)
    portal = interval(0, lambda z: lancet(10.2,14,z))
    rose = interval(0, lambda z: sqrt(max(0, 12.5**2-(z-56)**2)))

    def void(z):
        if z < 31.66:
            return [portal]
        if 43.5 < z < 68.5:
            return [rose]
        return []

    profile = [(-35,72),(-28,83),(-25,90),(-19,87),(-12,80),(-6,84),(1,78),
               (9,75),(14,70),(19,78),(24,77),(29,67),(35,57)]
    heights = np.array(profile)
    courses(m,-35,35,.15,8.1,0,90,void,brick=(4.6,8.1),rise=3.12,
            crown=lambda x: float(np.interp(x,heights[:,0],heights[:,1]))+.65*sin(1.63*x), frost=.19)
    for x, top in ((-27,83),(-16,43),(16,41),(27,68)):
        for z in range(2, top-2, 4):
            d = 11.6 - 5.0*z/top
            m.block(x,-.1,z,4.9-1.9*z/top,d,3.89,TRIM,frost=.22)
        m.block(x,-.1,0,7.1,15.8,2.0,TRIM,frost=.55)
        m.block(x,-.1,top-1,4.0,7.0,2.4,LICHEN,frost=.7)
    for x in (-13,13):
        for z in (0,2,5,8,11):
            m.block(x,-4.1,z,2.5,5.1,2.98,TRIM)
    for r,t,y in ((10.2,2.5,-4.1),(10.5,1.3,-5.8),(11.6,.8,-6.62)):
        arch(m,0,y,r,14,t,2.3,steps=11)
    for y, radii in ((-4.44,(11.45,15.2)),(-5.35,(12,13)),(4.45,(11.9,14.0))):
        circle_stones(m,0,y,56,radii,1.55,count=26)
    # Abstract tracery: oculus, eight round lobes, and a ring of small cusps.
    lobes = 8
    circle_stones(m,0,-1,56,(2.4,3.3),1.6,count=12,plain=True)
    for k in range(lobes):
        a = k*2*pi/lobes
        lx, lz = 7.6*cos(a), 56 + 7.6*sin(a)
        circle_stones(m,lx,-1,lz,(2.2,2.9),1.5,count=12,plain=True)
        radial_bar(m,0,-1,56,a,3.15,5.0,.62,1.5)
        radial_bar(m,0,-1,56,a,10.35,11.65,.55,1.5)
        b = a + pi/lobes
        cx, cz = 10.3*cos(b), 56 + 10.3*sin(b)
        circle_stones(m,cx,-1,cz,(.38,.82),1.4,count=5,plain=True)
        radial_bar(m,0,-1,56,b,10.9,11.65,.34,1.4)
    for x, w, z in ((-21,25,39),(23,19,39),(-24,10,71),(25,12,72)):
        m.block(x,-3.38,z,w,2.05,.7,TRIM,frost=.28)
    return m


def viaduct():
    m = Stonework(136)
    opening = interval(0,lambda z:lancet(21.8,32,z))
    courses(m,-30,30,0,7.05,0,73.6,lambda z:[opening] if z < 69.76 else (),
            brick=(3.5,7.7),rise=2.6,frost=.025)
    for side in (-1,1):
        y = side*3.45
        arch(m,0,y,21.65,32,1.94,1.76,steps=13)
        arch(m,0,y+side*.8,21.7,32,.70,.67,steps=13)
        for x in (-25.6,25.6):
            for z,w,d,h in ((0,8.7,8.8,1.3),(1.3,8.3,8.2,1.1),(26.4,8.7,8.5,.9),(31.2,8.7,8.6,1.1)):
                m.block(x,0,z,w,d,h,TRIM,wear=.04)
            for row in range(11):
                m.block(x,side*3.55,2.4+row*2.6,4.3,1.5,2.53,SLATE)
    for z,w,d,h in ((72.2,60,8.9,1.15),(73.35,60,9.6,1.2),(74.55,60,10,2.05)):
        m.block(0,0,z,w,d,h,TRIM,wear=0)
    for x in range(-28,30,4):
        for y in (-2.2,2.2):
            m.block(x,y,76.18,3.94,4.36,.42,SLATE,wear=.05,frost=.17)
    for y in (-4.37,4.37):
        m.block(0,y,76.6,60,1.24,.55,TRIM,wear=0)
        for i in range(15):
            x = -28+4*i
            if i in (0,4,10,14):
                m.block(x,y,77.15,2.6,1.26,2.32,TRIM, frost=.45)
                m.block(x,y,79.47,3.1,1.26,.53,TRIM, frost=.88)
            else:
                for dx in (-1,1):
                    m.block(x+dx,y,77.15,.72,.89,1.45,TRIM,wear=.08)
                m.block(x,y,78.58,3.99,1.05,.64,SLATE,wear=.035,frost=.40)
    return m


def gargoyle():
    # Use Vesperhold's crouching sculpt directly at the runtime topology.
    from vesperhold_gargoyles import project, spec_A, surface_nets

    m = Stonework(267)
    roles, _ = spec_A()
    sculpt = []
    for name, step in (("Body", .168),("Head", .108),("Wings", .132)):
        field = roles[name]["field"]
        distance, origin = field.grid(step)
        if name == "Wings":
            # The original membranes are thinner than one cell at kit resolution.
            vertices, faces = surface_nets(distance - .057,origin,step)
        else:
            vertices, faces = surface_nets(distance,origin,step)
            vertices = project(field,vertices,step)
        sculpt.append((vertices,faces))
    merged = np.concatenate([v for v,_ in sculpt])
    lo, hi = merged.min(axis=0),merged.max(axis=0)
    scale = np.array((6,10,8))/(hi-np.array((lo[0],lo[1],0)))
    offset = np.array(((lo[0]+hi[0])/2,(lo[1]+hi[1])/2,0))
    for vertices,faces in sculpt:
        m.add((vertices-offset)*scale, faces, (1,1,1,1,5), smooth=True)
    for w,d,z,h in ((3.6,5.4,0,.42),(3.8,5.8,.42,.31),(3.4,5.1,.73,.98),(4.1,6.13,1.71,.44),(4.4,6.65,2.15,.39)):
        m.block(0,.38,z*scale[2],w*.79,d*1.19,h*scale[2],TRIM,wear=.07,frost=.26)
    return m


def skull(m,x,y,z,s,seed):
    r = Random(seed)
    yaw = r.uniform(-.28,.29)
    def head(dx,dy,dz,sx,sy,sz,tiles=BONE,sides=10,rings=5):
        m.ellipsoid((x+s*(dx*cos(yaw)-dy*sin(yaw)),y+s*(dy*cos(yaw)+dx*sin(yaw)),z+s*dz),
                    (s*sx,s*sy,s*sz),tiles,sides,rings,yaw)
    head(0,.08,.66,.59,.55,.62,sides=9,rings=4)
    head(0,-.31,.42,.44,.40,.36,sides=8,rings=4)
    head(0,-.32,.18,.34,.29,.19,sides=7,rings=3)
    for side in (-1,1):
        head(side*.24,-.657,.61,.174,.069,.155,SHADOW,sides=7,rings=3)
        head(side*.32,-.48,.42,.19,.19,.12,BONE,sides=7,rings=3)
    head(0,-.717,.405,.085,.038,.105,SHADOW,sides=5,rings=3)
    head(0,-.601,.187,.29,.028,.060,SHADOW,sides=6,rings=3)
    for dx in (-.18,-.06,.06,.18):
        head(dx,-.625,.20,.038,.029,.057,BONE,sides=5,rings=3)


def ossuary_wall():
    m = Stonework(154)
    bays = (-14.35,-4.9,4.72,14.15)
    openings = [interval(x,lambda z:lancet(3.35,9,z)) for x in bays]
    courses(m,-20,20,-.3,4.7,0,13.74,lambda z:openings if 1.22<z<14 else (),
            brick=(2.1,4.6),rise=1.31,crown=lambda x:13.77+.17*sin(x*.58)+.16*cos(x*1.21))
    for i in range(10):
        m.block(-18+4*i,2.3,0,4.01,1.36,12.9,SHADOW,wear=.025)
    m.block(0,-.20,0,40,5.5,1.18,TRIM,wear=.016,frost=.09)
    for i,x in enumerate(bays):
        arch(m,x,-2.46,3.31,8.45,.54,1.1,steps=7)
        for z in (1.2,4.1,7.2):
            m.block(x,-.39,z,6.75,4.78,.45,TRIM,wear=.05)
            for j,dx in enumerate((-1.9,0,1.78)):
                if z == 7.2 and j != (i+1)%3:
                    continue
                skull(m,x+dx+m.rng.uniform(-.21,.21),-1.03+m.rng.uniform(-.34,.37),
                      z+.45,.81+m.rng.random()*.22, i*13+int(z)*3+j)
        for dx in (-3.55,3.55):
            m.block(x+dx,-2.25,1.2,.74,1.25,7.2,TRIM,wear=.09)
    for i in range(8):
        m.block(-17.5+5*i,-.05,13.38,4.92,5.9,.68+m.rng.uniform(-.15,.16),LICHEN,frost=.62)
    return m


def sigil_shapes(S):
    """The Vesperhold sigil in unit space, scaled by S: (ring outer, crescent, star).

    A crescent cradling a seven-point star inside a thin ring; abstract, no letters.
    Ring: radius .86 to 1.0 about the origin.
    Crescent: the disc of radius .66 about (0,-.06) minus the disc of radius .54 about
    (0,.14), tips at (+-.473,.40), open upward.
    Star: seven points, outer radius .30 and inner .13 about (0,.16), one point up.
    """
    ring = [(S * cos(2*pi*k/28), S * sin(2*pi*k/28)) for k in range(28)]
    crescent = [(S*.66*cos(t*pi/180), S*(-.06 + .66*sin(t*pi/180))) for t in np.linspace(135.8, 404.2, 17)]
    crescent += [(S*.54*cos(t*pi/180), S*(.14 + .54*sin(t*pi/180))) for t in np.linspace(388.8, 151.2, 13)]
    star = []
    for k in range(14):
        r = .30 if k % 2 == 0 else .13
        t = pi/2 + 2*pi*k/14
        star.append((S*r*cos(t), S*(.16 + r*sin(t))))
    return ring, crescent, star


def bare_object(name, vertices, faces):
    import bmesh
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def sigil_cutter(name, cx, cz, S, y_face, side, depth=.11):
    """Cutter that carves the sigil `depth` deep into the face at y_face.

    side is -1 for the -Y face and +1 for the +Y face, whose sigil is mirrored so it
    reads correctly from behind the slab.
    """
    ring, crescent, star = sigil_shapes(S)
    y_out, y_in = y_face + side * .4, y_face - side * depth
    flip = -side
    vertices, faces = [], []

    def prism(points):
        n, base = len(points), len(vertices)
        for yy in (y_out, y_in):
            vertices.extend((cx + flip*u, yy, cz + v) for u, v in points)
        faces.append(tuple(range(base, base + n)))
        faces.append(tuple(range(base + n, base + 2*n)))
        faces.extend((base+i, base+(i+1) % n, base+n+(i+1) % n, base+n+i) for i in range(n))

    prism(crescent)
    prism(star)
    n, base = len(ring), len(vertices)
    for yy in (y_out, y_in):
        vertices.extend((cx + flip*u, yy, cz + v) for u, v in ring)
        vertices.extend((cx + flip*.88*u, yy, cz + .88*v) for u, v in ring)
    for i in range(n):
        j = (i+1) % n
        o0, i0, o1, i1 = base + i, base + n + i, base + 2*n + i, base + 3*n + i
        o0j, i0j, o1j, i1j = base + j, base + n + j, base + 2*n + j, base + 3*n + j
        faces += [(o0, o0j, i0j, i0), (o1, i1, i1j, o1j), (o0, o1, o1j, o0j), (i0, i0j, i1j, i1)]
    return bare_object(name, vertices, faces)


def carve_slab(profile, thickness, sigil, seed):
    """Build one stone slab and boolean the sigil into both faces. Returns local geometry."""
    t = thickness
    cx, cz, S = sigil
    blank = Stonework(seed)
    blank.solid(profile, (-t/2, t/2), "Y", TRIM, .12)
    slab = bare_object("slab", blank.vertices, blank.faces)
    cutters = [sigil_cutter("cut_front", cx, cz, S, -t/2, -1), sigil_cutter("cut_back", cx, cz, S, t/2, 1)]
    for cut in cutters:
        mod = slab.modifiers.new("carve", "BOOLEAN")
        mod.operation, mod.solver, mod.object = "DIFFERENCE", "MANIFOLD", cut
        bpy.context.view_layer.update()
        evaluated = slab.evaluated_get(bpy.context.evaluated_depsgraph_get())
        mesh = bpy.data.meshes.new_from_object(evaluated)
        assert len(mesh.vertices) > len(slab.data.vertices), "sigil carve produced no geometry"
        old = slab.data
        bpy.data.objects.remove(slab)
        bpy.data.meshes.remove(old)
        slab = bpy.data.objects.new("slab", mesh)
        bpy.context.scene.collection.objects.link(slab)
    verts = [tuple(v.co) for v in slab.data.vertices]
    polys = [(tuple(p.vertices), Vector(p.normal), Vector(p.center)) for p in slab.data.polygons]
    for obj in [slab, *cutters]:
        mesh = obj.data
        bpy.data.objects.remove(obj)
        bpy.data.meshes.remove(mesh)
    return verts, polys


def slab_profile(kind, w, h, rng):
    """CCW outline in the face plane (x across, z up), jittered so no two slabs match."""
    if kind == "broken":     # tall slab, right shoulder snapped away
        pts = [(-.5,0),(.5,0),(.5,.66),(.33,.70),(.16,.86),(-.10,.98),(-.34,1.0),(-.5,.90)]
    elif kind == "ledger":   # low, wide, chipped along the crown
        pts = [(-.5,0),(.5,0),(.5,.86),(.36,1.0),(.05,.95),(-.22,1.0),(-.5,.84)]
    elif kind == "leaner":   # blunt top, one rough shoulder
        pts = [(-.5,0),(.5,0),(.5,.92),(.30,1.0),(-.12,.97),(-.40,.99),(-.5,.88)]
    else:                    # small rounded marker
        pts = [(-.5,0),(.5,0)] + [(.5*cos(t), .66 + .34*sin(t)) for t in np.linspace(0, pi, 9)]
    out = []
    for u, v in pts:
        grounded = v == 0
        out.append((u*w + (0 if grounded else rng.uniform(-.03, .03)*w),
                    v*h + (0 if grounded else rng.uniform(-.03, .03)*h)))
    return out


# kind, mirrored, x, y, yaw, pitch, roll (rad), w, h, t, burial, sigil centre (fractions), sigil radius
SLABS = (
    ("broken", False, -5.8, -1.0, -.15,  .10,  .06, 4.0, 6.6, 1.00, .25, (-.05, .52), 1.30),
    ("ledger", False, -1.0,  1.9,  .12, -.24,  .00, 5.0, 2.1, 1.60, .22, (0.0, .55), .72),
    ("leaner", False,  3.5, -2.4, -.30,  .06,  .22, 3.7, 5.0, .95, .55, (0.0, .55), 1.15),
    ("round",  False,  7.4,  .4,  .08,  .14, -.08, 2.4, 3.0, .85, .20, (0.0, .52), .78),
    ("round",  True,   0.9, -3.3,  .25, -.05,  .15, 2.2, 2.6, .85, .35, (0.0, .50), .70),
    ("broken", True,   4.4,  2.9,  .30, -.12, -.05, 3.2, 5.0, .90, .30, (.04, .50), 1.0),
)


def graves():
    m = Stonework(67)
    rng = Random(906)
    for index, (kind, mirrored, x, y, yaw, pitch, roll, w, h, t, burial, sig, S) in enumerate(SLABS):
        profile = slab_profile(kind, w, h, rng)
        if mirrored:
            profile = [(-u, v) for u, v in reversed(profile)]
        sigil = (sig[0] * w, sig[1] * h, S)
        verts, polys = carve_slab(profile, t, sigil, 700 + index)
        # Sink the low side so no corner floats: tilt lift plus the chosen burial.
        z0 = -(w/2*abs(sin(roll)) + t/2*abs(sin(pitch))) - burial
        turn = Euler((pitch, roll, yaw)).to_matrix()

        def place(p, turn=turn, x=x, y=y, z0=z0):
            return turn @ Vector(p) + Vector((x, y, z0))

        def pick(i, poly, turn=turn, polys=polys, sigil=sigil, t=t, reach=S*1.12):
            normal = turn @ polys[i][1]
            c = polys[i][2]
            deep = abs(c.y) < t/2 - .004
            near = (c.x - sigil[0])**2 + (c.z - sigil[1])**2 < reach**2
            if deep and near:
                return m.rng.choice(SHADOW)
            if normal.z > .63 and m.rng.random() < .4:
                return m.rng.choice(FROST)
            return m.rng.choice((1, 4, 5, 0))

        m.add_mesh([place(v) for v in verts], [p[0] for p in polys], pick)
        # Soil and moss heaped round the foot, moss on the crown, lichen low on the face.
        m.ellipsoid((x, y, 0), (w*.55, t*.9 + .15, .42), LICHEN, 10, 5, yaw)
        for u in (-.28, .12, .31):
            top = place((u*w, 0, h*.9))
            m.ellipsoid((top.x, top.y, top.z), (w*.17, t*.46, .17), LICHEN, 8, 4, yaw)
        for _ in range(3):
            u, v = rng.uniform(-.4, .4)*w, rng.uniform(.05, .26)*h
            if (u - sigil[0])**2 + (v - sigil[1])**2 > (S*1.2)**2:
                m.block(0, -t/2 - .015, 0, rng.uniform(.5, 1.1), .05, rng.uniform(.3, .6), LICHEN, wear=.4,
                        transform=lambda p, u=u, v=v, place=place: place(p + Vector((u, 0, v))))
    for _ in range(12):
        x, y = m.rng.uniform(-7.5,8.8), m.rng.uniform(-3.6,3.8)
        m.block(x,y,0,m.rng.uniform(.25,1.25),m.rng.uniform(.35,1.2),m.rng.uniform(.08,.41),LICHEN,wear=.37,frost=.56)
    return m


def charnel():
    m = Stonework(386)
    for x in (-10.15,10.15):
        a = Euler((0,0,pi/2)).to_matrix()
        side = Stonework(15 if x<0 else 28)
        courses(side,-9.5,9.5,0,2.66,0,13.04,rise=1.7,brick=(2.2,4.5))
        m.add([a@Vector(v)+Vector((x,0,0)) for v in side.vertices],side.faces,SLATE,frost=.095)
    door = interval(-.8,lambda z:lancet(3.08,6.2,z))
    roundel = interval(0,lambda z:sqrt(max(0,1.45**2-(z-15.75)**2)))
    for y in (-8.55,8.55):
        def void(z):
            if y < 0 and z < 11.53:
                return [door]
            if 14.30 < z < 17.2:
                return [roundel]
            return []
        courses(m,-11.35,11.35,y,2.05,0,21.0,void,rise=1.52,brick=(2.6,5),
                crown=lambda x:20.5-.73*abs(x))
    arch(m,-.8,-9.5,3.04,6.2,.9,1.0,steps=9)
    circle_stones(m,0,-9.51,15.75,(1.35,2.04),.9,count=12)
    for x in (-10.9,10.9):
        for y in (-8.7,8.7):
            for row in range(7):
                m.block(x,y,row*1.76,2.2,2.5,1.71,TRIM,frost=.12)
    for side in (-1,1):
        for row in range(8):
            near, far = side*row*1.5,side*(row+1)*1.5
            za,zb = 21.13-.68*abs(near),21.13-.68*abs(far)
            profile = [(near,za-.89),(far,zb-.73),(far,zb),(near,za)]
            if side < 0:
                profile.reverse()
            for i in range(8):
                y = -9.94+i*2.48
                if side > 0 and (row,i) in ((1,4),(1,5),(2,5)):
                    continue
                m.solid(profile,(y,y+2.43),"Y",ROOF,.08,frost=.28 if side<0 else .15)
    for i in range(9):
        m.block(0,-8.8+i*2.20,20.86,1.8,2.16,.94,TRIM,frost=.55)
    for x in (-5.5,5.5):
        m.block(x,-8.74,0,7.2,2.51,.7,TRIM,wear=.05)
    m.block(-.8,-9.36,0,5.75,1.22,.35,TRIM,wear=.04)
    return m


BUILDERS = {
    "Vesper_Nave_Arcade": nave_arcade,
    "Vesper_Nave_West_Front": west_front,
    "Vesper_Viaduct_Span": viaduct,
    "Vesper_Gargoyle": gargoyle,
    "Vesper_Ossuary_Wall": ossuary_wall,
    "Vesper_Grave_Slab": graves,
    "Vesper_Charnel_House": charnel,
}


def inspect(obj):
    mesh = obj.data
    mesh.calc_loop_triangles()
    triangles = len(mesh.loop_triangles)
    assert 0 < triangles < TRI_LIMIT, (obj.name, triangles)
    assert len(mesh.materials) == 1 and len(mesh.uv_layers) == 1, obj.name
    assert min(t.area for t in mesh.loop_triangles) > 1e-10, f"{obj.name} has degenerate triangles"
    low = [min(v.co[i] for v in mesh.vertices) for i in range(3)]
    high = [max(v.co[i] for v in mesh.vertices) for i in range(3)]
    bounds = ", ".join(f"{a:.2f}..{b:.2f}" for a,b in zip(low,high))
    w, d, h = (b-a for a,b in zip(low,high))
    print(f"MESH {obj.name}: {triangles} tris, XYZ [{bounds}], W/H/D {w:.2f}, {h:.2f}, {d:.2f}", flush=True)


def export(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    path = EXPORTS / f"{obj.name}.glb"
    result = bpy.ops.export_scene.gltf(
        filepath=str(path), export_format="GLB", use_selection=True, export_apply=False,
    )
    assert result == {"FINISHED"} and path.stat().st_size > 0, path


def scree_material():
    mat = bpy.data.materials.new("Shale and windblown frost")
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .94
    coords = nodes.new("ShaderNodeTexCoord")
    patch = nodes.new("ShaderNodeTexNoise")
    patch.inputs["Scale"].default_value = .18
    patch.inputs["Detail"].default_value = 5
    links.new(coords.outputs["Object"],patch.inputs["Vector"])
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = .37
    ramp.color_ramp.elements[0].color = (.035,.043,.049,1)
    ramp.color_ramp.elements[1].position = .69
    ramp.color_ramp.elements[1].color = (.26,.33,.39,1)
    ramp.color_ramp.elements.new(.55).color = (.081,.105,.12,1)
    links.new(patch.outputs["Fac"],ramp.inputs[0])
    links.new(ramp.outputs["Color"],shader.inputs["Base Color"])
    grit = nodes.new("ShaderNodeTexNoise")
    grit.inputs["Scale"].default_value = 4.6
    grit.inputs["Detail"].default_value = 2.6
    links.new(coords.outputs["Object"],grit.inputs["Vector"])
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = .44
    bump.inputs["Distance"].default_value = .16
    links.new(grit.outputs["Fac"],bump.inputs["Height"])
    links.new(bump.outputs["Normal"],shader.inputs["Normal"])
    return mat


def terrain(collection, name, center, half, step, height):
    verts = []
    faces = []
    nx, ny = (ceil(2*half[i]/step) for i in range(2))
    for j in range(ny+1):
        y = center[1]-half[1]+2*half[1]*j/ny
        for i in range(nx+1):
            x = center[0]-half[0]+2*half[0]*i/nx
            verts.append((x,y,height(x,y)))
    for j in range(ny):
        for i in range(nx):
            a = j*(nx+1)+i
            faces.append((a,a+1,a+nx+2,a+nx+1))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    mesh.materials.append(scree_material())
    for p in mesh.polygons:
        p.use_smooth = True
    obj = bpy.data.objects.new(name,mesh)
    collection.objects.link(obj)


def tree(m,x,y,z,scale,seed):
    rng = Random(seed)
    base = Vector((x,y,z))
    spine = [base + scale*Vector(v) for v in ((0,0,0),(-.3,.25,3),(.7,.24,6),(1.2,.47,8.1),(.45,.7,11.6))]
    rib(m,spine,[r*scale for r in (.69,.56,.36,.23,.055)],SHADOW)
    for i in range(5):
        a = i*2.4+rng.uniform(-.35,.35)
        direction = Vector((cos(a),sin(a),0))
        p = spine[1+i%3].lerp(spine[2+i%3],.51)
        branch = [p,p+direction*scale*1.3+Vector((0,0,scale*.4)),
                  p+direction*scale*3.0+Vector((0,0,scale*1.7)),
                  p+direction*scale*4.0+Vector((0,0,scale*(2.5+i*.19)))]
        rib(m,branch,[r*scale for r in (.29,.19,.11,.026)],SHADOW,sides=6)
        twig = branch[-2]+scale*Vector((-.56,.39,1.45))
        rib(m,[branch[-3],twig,twig+scale*Vector((.2,.44,.68))],[.13*scale,.065*scale,.019*scale],SHADOW,sides=5)


def stage_copy(obj, collection, label, point, yaw=0, scale=(1,1,1)):
    prop = obj.copy()
    prop.name = label
    prop.location = point
    prop.rotation_euler.z = yaw
    prop.scale = scale
    collection.objects.link(prop)
    return prop


def set_dressing(m, spread, center, n, mode, surface):
    rng = Random(416+n)
    for _ in range(n):
        x = center[0]+rng.uniform(-spread[0],spread[0])
        y = center[1]+rng.uniform(-spread[1],spread[1])
        if mode == "nave" and abs(x) < 7:
            continue
        z = surface(x,y)-.15
        sz = rng.uniform(.24,1.5)**2
        a = rng.uniform(0,pi)
        rotate = Euler((rng.uniform(-.25,.25),rng.uniform(-.19,.19),a)).to_matrix()
        center3 = Vector((x,y,z))
        m.block(0,0,0,sz*rng.uniform(1.1,2.9),sz*rng.uniform(.8,1.7),sz*rng.uniform(.28,.91),
                LICHEN if rng.random()<.24 else SLATE,wear=.36,frost=.47,
                transform=lambda p:rotate@p+center3)


def nave_scene(collection, pieces, mat, view="eye"):
    for side in (-1,1):
        for j,y in enumerate((-17,13,43,73)):
            if side == 1 and j == 2:
                continue
            stage_copy(pieces["Vesper_Nave_Arcade"],collection,f"Arcade {side} {j}",
                       (side*(25.2+.15*sin(j)),y,0),-side*pi/2,(1,1,.87+.13*cos(j*.87+side*.41)))
    stage_copy(pieces["Vesper_Nave_West_Front"],collection,"Rose front",(0,91,0))
    m = Stonework(804)
    for row in range(27):
        y = -36 + row*4.65
        for i in range(8):
            x = -17.6 + i*4.8 + (row%2)*1.1
            if m.rng.random()< .13+ .18*(abs(x)>9):
                continue
            m.block(x,y,-.37,4.66,4.52,.3+m.rng.uniform(0,.22),SLATE,wear=.12,frost=.21)
    set_dressing(m,(28,66),(0,25),135,"nave",lambda x,y:0)
    set_dressing(m,(16,17),(-29,49),40,"nave",lambda x,y:0)
    for x,y,h in ((-43,74,1.4),(44,108,1.08),(-28,124,1.85),(38,145,1.6),(-58,9,.93)):
        tree(m,x,y,-.15,h,int(y))
    for i,(x,y,top) in enumerate(((-70,118,58),(52,164,70),(-46,197,105),(16,219,82))):
        courses(m,x-6,x+6,y,13,-.3,top,rise=4.3,brick=(4,7.5),crown=lambda a:top-4+3*cos(a))
        m.solid([(x-6.6,top-4),(x+6.6,top-4),(x+1.0,top+10)],(y-5.5,y+5.5),"Y",ROOF,.38)
    m.object("Paving, remnants and chapter-house skyline",mat,collection)
    if view == "rose":
        return (0,50,9),(0,90,54),40
    if view == "piers":
        return (-2,-21,5.5),(-25.2,-5.5,19),17
    return (8,-47,5.5),(1,66,28),21


def viaduct_scene(collection,pieces,mat):
    for j,x in enumerate((-60,0,60)):
        stage_copy(pieces["Vesper_Viaduct_Span"],collection,f"Bridge bay {j}",(x,0,0))
        for side,dx in ((-1,9),(1,-9)):
            stage_copy(pieces["Vesper_Gargoyle"],collection,f"Gargoyle {j} {side}",
                       (x+dx,side*4.05,79.98),.068*j if side<0 else pi-.052*j)
    m = Stonework(97)
    for x in (-30,30):
        for z,w,d,h in ((-39,32,27,13),(-27,27,23,11),(-17,23,19,8),(-9,19,15,10)):
            m.block(x+.018*z,.018*z,z,w,d,h,SLATE,wear=.17,frost=.19)
    for side,hx in ((-1,102),(1,106)):
        m.block(side*hx,2,-21,53,47,23,SHADOW,wear=.24)
        for i in range(7):
            z = i*8.38
            m.block(side*(hx-i*.95),2,z,46-i*1.72,41-i*2.73,9,SHADOW,wear=.23,frost=.32)
        for i in range(8):
            x = side*(100+i*4.2)
            m.block(x,3,54+m.rng.uniform(-7,1),m.rng.uniform(7,16),m.rng.uniform(13,26),
                    m.rng.uniform(12,22),SLATE,wear=.36,frost=.52)
    for x,y,w,h in ((-105,27,18,59),(-115,47,22,74),(-128,58,17,52),(112,24,20,53)):
        courses(m,x-w/2,x+w/2,y,15,65,65+h,rise=3.1,brick=(4,8), frost=.12)
        m.solid([(x-w/1.8,65+h),(x+w/1.8,65+h),(x+w*.08,65+1.55*h)],(y-6,y+6),"Y",ROOF,.25)
    m.object("Ridge abutments and keep skyline",mat,collection)
    return (20,-143,-1),(0,0,44),26


def ossuary_scene(collection,pieces,mat,view="dusk"):
    for j,(x,y,yaw) in enumerate(((-25,21,-.035),(15,23,.035),(38,6,-pi/2))):
        stage_copy(pieces["Vesper_Ossuary_Wall"],collection,f"Ossuary niche wall {j}",(x,y,0),yaw)
    stage_copy(pieces["Vesper_Charnel_House"],collection,"Charnel house",(-17,6,0),.15)
    for j,(x,y,a,s) in enumerate(((2,-1,-.29,1),(18,7,.25,.94),(21,-12,-.19,1.07),(-13,-15,.38,.72),(-37,4,-.07,.88))):
        stage_copy(pieces["Vesper_Grave_Slab"],collection,f"Grave cluster {j}",(x,y,.02),a,(s,s,s))
    m=Stonework(116)
    for x,y,s in ((-36,14,1.15),(24,17,1.56),(54,10,1.65),(-39,-16,.91),(12,28,.8)):
        tree(m,x,y,0,s,int(x*y))
    for i in range(12):
        y = -26+i*2.6
        x = -2.8-.43*i+.12*i*sin(i*.48)
        for dx in (-2.7,0,2.7):
            if m.rng.random()<.12:
                continue
            m.block(x+dx,y,-.23,2.53,2.54,.28,SLATE,wear=.21,frost=.47)
    set_dressing(m,(48,32),(0,0),108,"ossuary",lambda x,y:0)
    for x,y,w,h in ((-55,30,12,29),(-42,51,17,40),(27,44,12,36),(40,49,16,60)):
        courses(m,x-w/2,x+w/2,y,15,0,h,rise=3.1,brick=(4,8))
        m.solid([(x-w/1.8,h),(x+w/1.8,h),(x+w*.08,1.4*h)],(y-6,y+6),"Y",ROOF,.25)
    m.object("Ossuary forecourt and watch keep",mat,collection)
    if view == "graves":
        return (-10,-21,5.5),(3,-1,2.6),34
    return (11,-41,8.1),(0,11,8.7),27


# key: (scene builder, file stem, builder arguments, light rig, exposure)
SHOTS = {
    "nave": (nave_scene,"nave_eye",{},"nave",1.0),
    "piers": (nave_scene,"nave_piers",{"view":"piers"},"nave",1.4),
    "rose": (nave_scene,"rose_window",{"view":"rose"},"nave",2.9),
    "viaduct": (viaduct_scene,"viaduct_below",{},"viaduct",.45),
    "ossuary": (ossuary_scene,"ossuary_dusk",{},"dusk",.34),
    "graves": (ossuary_scene,"graves_eye",{"view":"graves"},"nave",2.0),
}


def light(collection,name,kind,location,target,energy,color,size):
    data = bpy.data.lights.new(name,kind)
    data.energy,data.color = energy,color
    if kind == "SUN":
        data.angle = size
    elif kind == "POINT":
        data.shadow_soft_size = size
    else:
        data.shape,data.size = "DISK",size
    obj = bpy.data.objects.new(name,data)
    obj.location = location
    obj.rotation_euler = (Vector(target)-Vector(location)).to_track_quat("-Z","Y").to_euler()
    collection.objects.link(obj)


def sky(scene,dusk):
    world = bpy.data.worlds.new("Frostmere cloud ceiling")
    world.use_nodes = True
    nodes,links = world.node_tree.nodes,world.node_tree.links
    coords = nodes.new("ShaderNodeTexCoord")
    separate = nodes.new("ShaderNodeSeparateXYZ")
    links.new(coords.outputs["Normal"],separate.inputs[0])
    remap = nodes.new("ShaderNodeMapRange")
    remap.inputs["From Min"].default_value = -.54
    remap.inputs["From Max"].default_value = .045
    links.new(separate.outputs["Z"],remap.inputs[0])
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (.034,.049,.082,1) if dusk else (.23,.31,.43,1)
    ramp.color_ramp.elements[1].color = (.32,.158,.101,1) if dusk else (.65,.72,.81,1)
    links.new(remap.outputs["Result"],ramp.inputs[0])
    cloud = nodes.new("ShaderNodeTexNoise")
    cloud.inputs["Scale"].default_value = 3.9
    cloud.inputs["Detail"].default_value = 5.4
    links.new(coords.outputs["Normal"],cloud.inputs["Vector"])
    mix = nodes.new("ShaderNodeMixRGB")
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = .63
    links.new(ramp.outputs["Color"],mix.inputs[1])
    links.new(cloud.outputs["Fac"],mix.inputs[2])
    background = nodes.get("Background")
    links.new(mix.outputs[0],background.inputs["Color"])
    background.inputs["Strength"].default_value = .85 if dusk else .68
    scene.world = world


def render_shot(key,pieces,mat):
    scene = bpy.context.scene
    collection = bpy.data.collections.new(f"COL_{key.title()}Study")
    scene.collection.children.link(collection)
    builder, name, arguments, rig, exposure = SHOTS[key]
    eye, target, lens = builder(collection,pieces,mat,**arguments)
    dusk = rig == "dusk"
    sky(scene,dusk)
    if rig == "viaduct":
        def ground(x,y):
            ridge = exp(-((y-207)/62)**2) * (55+43*cos(x/104)+34*sin(x/49))
            return -27 + ridge + 13*fractal(Vector((x/49,y/45,4)),.8,2,3) + min(28,abs(x)*.25) - 7*cos(y/41)
        center,half,step = (0,2),(435,320),4.5
    else:
        def ground(x,y):
            edge = min(1,max(0,(abs(x)-15)/22))
            start = 158 if builder is nave_scene else 84
            blend = max(0,min(1,(y-start)/75))
            ridge = blend * max(0,36+34*cos(x/41)+18*cos(x/22)+19*sin(y/33))
            if builder is nave_scene:
                ridge *= .42 + .58 * min(1,abs(x+18)/81)
            return -.21 + ridge + (.79*edge + 11*blend)*fractal(Vector((x/11,y/11,2.3)),.76,2.1,3)
        center,half,step = (0,47),(290,320),3
    terrain(collection, "Frost split ridge",center,half,step,ground)
    if dusk:
        light(collection,"Late sun","SUN",(-64,31,19),(0,0,0),2.15,(1,.47,.22),.16)
        light(collection,"Sky at blue hour","AREA",(19,-22,32),(0,8,7),15200,(.42,.61,1),36)
        light(collection,"Charnel firelight","POINT",(-17,.05,4.9),(-17,0,0),840,(1,.41,.16),1.18)
    elif rig == "nave":
        light(collection,"Winter sun","SUN",(-39,13,64),(0,32,0),2.85,(1,.86,.72),.21)
        light(collection,"Northern bounce","AREA",(22,10,32),(-8,26,9),16300,(.53,.70,1),34)
    else:
        light(collection,"Gorge sidelight","SUN",(-64,-34,45),(0,0,1),2.45,(1,.85,.67),.20)
        light(collection,"Ice bounce","AREA",(41,-89,10),(0,0,46),76000,(.40,.61,1),51)
    camera_data = bpy.data.cameras.new("Camera")
    camera_data.lens,camera_data.clip_end = lens,1500
    camera = bpy.data.objects.new("Camera",camera_data)
    camera.location = eye
    camera.rotation_euler = (Vector(target)-Vector(eye)).to_track_quat("-Z","Y").to_euler()
    collection.objects.link(camera)
    scene.camera = camera
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 5
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.view_settings.exposure = exposure
    scene.render.filepath = str(RENDERS / f"precincts_{name}.png")
    result = bpy.ops.render.render(write_still=True)
    assert result == {"FINISHED"} and Path(scene.render.filepath).stat().st_size > 0
    shot = bpy.data.images.load(scene.render.filepath)
    pixels = np.array(shot.pixels[:]).reshape(-1,4)[:,:3]
    print(f"RENDER {name}: mean luminance {255*float((pixels@np.array((.2126,.7152,.0722))).mean()):.1f}/255",flush=True)
    bpy.data.images.remove(shot)
    scene.collection.children.unlink(collection)


def main():
    sys.dont_write_bytecode = True
    sys.path.insert(0,str(Path(__file__).resolve().parents[1] / "vesperhold"))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    kit = bpy.data.collections.new("COL_VesperholdPrecinctKit")
    scene.collection.children.link(kit)
    mat = atlas_material()
    objects = {}
    for name,build in BUILDERS.items():
        obj = build().object(name,mat,kit)
        inspect(obj)
        objects[name] = obj
    options = set(sys.argv[sys.argv.index("--")+1:]) if "--" in sys.argv else set()
    assert options <= {"exports-only","renders-only",*SHOTS}, options
    if "renders-only" not in options:
        EXPORTS.mkdir(parents=True,exist_ok=True)
        for obj in objects.values():
            export(obj)
    scene.collection.children.unlink(kit)
    if "exports-only" not in options:
        RENDERS.mkdir(parents=True,exist_ok=True)
        for key in SHOTS:
            if not options.intersection(SHOTS) or key in options:
                render_shot(key,objects,mat)


if __name__ == "__main__":
    main()
