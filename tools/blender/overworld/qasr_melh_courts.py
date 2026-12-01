"""Build the Qasr Melh court kit, embedded GLBs and three offline previews.

One Blender unit is one stud. Local -Y is the facade front. Z=0 is grade.
The cistern is the one piece whose masonry and water continue below grade.
"""
import json
import os
from functools import lru_cache
from math import atan2, ceil, cos, exp, hypot, pi, radians, sin
from pathlib import Path

import bpy
import numpy as np
from mathutils import Quaternion, Vector


ROOT = Path(__file__).resolve().parents[3]
WORK = ROOT / "work/vesperhold-claude/qasr-courts"
RENDERS = ROOT / "outputs/claude-open-world-2026-11-14/kit/saltreach"
LIMIT = 18_000
CELLS = (
    "lime", "salt", "stone", "tile",
    "wood", "rope", "madder", "indigo",
    "linen", "brick", "recess", "bronze",
    "clay", "paving", "water", "sand",
)
CELL = 512
SIZE = 2048
PADDING = 8


def grain(rng, n, cells_x, cells_y):
    samples = rng.normal(0, 1, (cells_y + 1, cells_x + 1)).astype(np.float32)
    u = np.arange(n, dtype=np.float32) * (cells_x / n)
    v = np.arange(n, dtype=np.float32) * (cells_y / n)
    i, j = u.astype(int), v.astype(int)
    a, b = u - i, (v - j)[:, None]
    a, b = a*a*(3-2*a), b*b*(3-2*b)
    lo = samples[j[:, None], i] * (1-a) + samples[j[:, None], i+1] * a
    hi = samples[j[:, None]+1, i] * (1-a) + samples[j[:, None]+1, i+1] * a
    return (lo * (1-b) + hi * b).astype(np.float32)


def surface(zone, seed, n):
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    clouds = grain(rng, n, 9, 8)
    grit = grain(rng, n, 57, 51)
    flecks = rng.normal(0, 1, (n, n)).astype(np.float32)
    colors = {
        "lime": (.84, .79, .68), "salt": (.80, .72, .59), "stone": (.62, .53, .42),
        "tile": (.07, .36, .41), "wood": (.32, .21, .14), "rope": (.65, .49, .32),
        "madder": (.58, .25, .17), "indigo": (.19, .33, .42), "linen": (.78, .67, .46),
        "brick": (.59, .38, .26), "recess": (.22, .18, .14), "bronze": (.37, .29, .18),
        "clay": (.56, .32, .21), "paving": (.72, .61, .47), "water": (.18, .39, .34),
        "sand": (.77, .65, .48),
    }
    tint = np.array(colors[zone], dtype=np.float32)
    height = .5 + .04*clouds + .018*grit + .008*flecks
    color = tint * (1 + .055*clouds + .024*grit + .014*flecks)[..., None]
    rough = np.full_like(x, .83) + .035*grit
    if zone in {"lime", "salt"}:
        wash = grain(rng, n, 41, 6)
        worn = np.clip((clouds + grit*.24 - .55)*.18, 0, .36)
        chips = (clouds + grit*.33 > 1.46)
        joint = ((y*15) % 1 < .07) | (((x*8 + (np.floor(y*15) % 2)*.5) % 1) < .065)
        color = color*(1-worn[..., None]) + np.array((.58,.43,.30))*worn[..., None]
        color *= (1 - .09*chips - .12*(chips & joint) - .04*wash)[..., None]
        height -= .15*chips + .10*(chips & joint)
        if zone == "salt":
            bloom = np.clip(.76 - y + .11*clouds + .10*wash, 0, 1)
            color = color*(1-bloom[..., None]) + np.array((.93,.87,.77))*bloom[..., None]
            height += .03*bloom*grit
    elif zone == "tile":
        u, v = (x*4)%1 - .5, (y*4)%1 - .5
        diamond = abs(u) + abs(v)
        alt = (np.floor(x*4) + np.floor(y*4)) % 2 == 0
        grout = (abs(u) > .465) | (abs(v) > .465)
        turq, cobalt, cream = (.10,.56,.59), (.08,.20,.43), (.91,.84,.67)
        color = np.where(alt[..., None], turq, cream)
        color = np.where((diamond < .30)[..., None], np.where(alt[..., None], cobalt, turq), color)
        color = np.where((abs(diamond-.38) < .025)[..., None], np.where(alt[..., None], cream, cobalt), color)
        color = np.where((diamond < .068)[..., None], (.81,.52,.22), color)
        color = np.where(grout[..., None], (.54,.45,.36), color) * (1 + .05*clouds[..., None])
        height = np.where(grout, .22, .67 - .19*(abs(u)**3+abs(v)**3) + .013*grit)
        rough = np.where(grout, .81, .27 + .037*grit)
    elif zone in {"madder", "indigo", "linen"}:
        seam = (abs(x-.045) < .008) | (abs(x-.955) < .008)
        bands = (abs(x-.075) < .013) | (abs(x-.925) < .013)
        weave = sin_array(214*x) * sin_array(238*y)
        faded = np.clip(.24 + clouds*.11 + sin_array(x*3)*.09, 0, .55)
        color = color*(1-faded[..., None]) + np.array((.82,.70,.50))*faded[..., None]
        color = np.where(bands[..., None], (.79,.67,.45), color)
        color *= (1 + .045*weave - .21*seam)[..., None]
        height += .047*weave + .05*seam
    elif zone in {"wood", "rope", "bronze", "clay"}:
        if zone == "wood":
            pattern = sin_array(34*x + .40*grain(rng,n,23,3)) + grain(rng,n,62,5)*.7
        elif zone == "rope":
            pattern = sin_array(16*y + 3*x) + .23*sin_array(118*x - 34*y)
        elif zone == "clay":
            pattern = sin_array(40*y + .07*clouds)
        else:
            pattern = grit + .3*clouds
            rough = .49 + .06*grit
        color *= (1 + .12*pattern)[..., None]
        height += .05*pattern
    elif zone in {"stone", "brick", "paving"}:
        rows = y*(6 if zone == "paving" else 5)
        cols = x*5 + (np.floor(rows)%2)*.5
        boundary = (.025 + .012*grit)
        joints = (abs(rows%1-.5) > .5-boundary) | (abs(cols%1-.5) > .5-boundary)
        color *= (1 - joints*.24 + .045*sin_array(np.floor(cols)*.17 + np.floor(rows)*.29))[..., None]
        height -= .14*joints
    elif zone == "water":
        ripple = sin_array(y*12 + .32*sin_array(x*3) + clouds*.05)
        color *= (1 + .09*ripple)[..., None]
        height = .5 + .035*ripple + .013*sin_array(x*21 + y*16 + clouds*.06)
        rough = .19 + .027*ripple
    return color, height, rough


def sin_array(turns):
    return np.sin(2*pi*turns)


def atlas_images():
    base = np.ones((SIZE, SIZE, 4), dtype=np.float32)
    normal = np.ones_like(base)
    roughness = np.ones_like(base)
    n = CELL - 2*PADDING
    for index, zone in enumerate(CELLS):
        color, height, rough = surface(zone, 793+index*17, n)
        dy, dx = np.gradient(height)
        nx, ny = -dx*2.0, -dy*2.0
        length = np.sqrt(nx*nx + ny*ny + 1)
        normals = np.stack((.5+.5*nx/length, .5+.5*ny/length, .5+.5/length), axis=-1)
        x, y = (index%4)*CELL, (index//4)*CELL
        for dest, pixels in ((base,color), (normal,normals), (roughness,np.repeat(rough[...,None],3,axis=-1))):
            dest[y:y+CELL,x:x+CELL,:3] = np.pad(
                np.clip(pixels,0,1), ((PADDING,PADDING),(PADDING,PADDING),(0,0)), mode="edge")
    images = {}
    for name, data in (("Albedo",base), ("Normal",normal), ("Roughness",roughness)):
        image = bpy.data.images.new(f"Qasr_{name}_2048", width=SIZE, height=SIZE, alpha=False)
        image.colorspace_settings.name = "sRGB" if name == "Albedo" else "Non-Color"
        image.pixels.foreach_set(data.ravel())
        image.filepath_raw = str(WORK / f"Qasr_{name}_2048.png")
        image.file_format = "PNG"
        image.save()
        image.pack()
        images[name] = image
    return images


def material():
    mat = bpy.data.materials.new("MAT_Qasr_Court_Atlas")
    mat.use_nodes = True
    tree = mat.node_tree
    shader = next(node for node in tree.nodes if node.type == "BSDF_PRINCIPLED")
    shader.inputs["Metallic"].default_value = 0
    norm = tree.nodes.new("ShaderNodeNormalMap")
    norm.inputs["Strength"].default_value = .75
    for name, image in atlas_images().items():
        node = tree.nodes.new("ShaderNodeTexImage")
        node.label, node.image = name, image
        socket = {"Albedo": shader.inputs["Base Color"], "Roughness": shader.inputs["Roughness"],
                  "Normal": norm.inputs["Color"]}[name]
        tree.links.new(node.outputs["Color"], socket)
    tree.links.new(norm.outputs["Normal"], shader.inputs["Normal"])
    return mat


def atlas_uv(zone, u, v):
    index = CELLS.index(zone)
    span = CELL - 2*PADDING - 1
    return ((index%4*CELL + PADDING + .5 + u*span) / SIZE,
            (index//4*CELL + PADDING + .5 + v*span) / SIZE)


class Masonry:
    def __init__(self):
        self.vertices = []
        self.index = {}
        self.faces = []
        self.face_keys = set()
        self.uvs = []
        self.smooth = set()

    def face(self, vertices, zone, uv=None, smooth=False):
        ids = []
        for xyz in vertices:
            key = tuple(round(float(t), 6) for t in xyz)
            if key not in self.index:
                self.index[key] = len(self.vertices)
                self.vertices.append(key)
            ids.append(self.index[key])
        if len(set(ids)) != len(ids):
            return
        key = tuple(sorted(ids))
        if key in self.face_keys:
            return
        self.face_keys.add(key)
        if uv is None:
            a = Vector(vertices[1]) - Vector(vertices[0])
            b = Vector(vertices[-1]) - Vector(vertices[0])
            normal = a.cross(b)
            major = max(range(3), key=lambda i: abs(normal[i]))
            axes = ((1,2),(0,2),(0,1))[major]
            p, q = zip(*[(v[axes[0]],v[axes[1]]) for v in vertices])
            u0, v0 = min(p), min(q)
            du, dv = max(max(p)-u0, 1e-6), max(max(q)-v0, 1e-6)
            uv = [((x-u0)/du,(y-v0)/dv) for x,y in zip(p,q)]
        if smooth:
            self.smooth.add(len(self.faces))
        self.faces.append(ids)
        self.uvs.append([atlas_uv(zone,u,v) for u,v in uv])

    def prism(self, loop, depth, zone, axis=2, face_uv=None):
        area = sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(loop,loop[1:]+loop[:1]))
        if area < 0:
            loop = loop[::-1]
        def convert(u, v, h):
            return (u,v,h) if axis == 2 else (u,h,v)
        lo, hi = [[convert(u,v,h) for u,v in loop] for h in depth]
        sign = 1 if axis == 2 else -1
        self.face(lo[::-sign], zone, [face_uv(*p) for p in loop[::-sign]] if face_uv else None)
        self.face(hi[::sign], zone, [face_uv(*p) for p in loop[::sign]] if face_uv else None)
        for i in range(len(loop)):
            j = (i+1) % len(loop)
            self.face([lo[i],lo[j],hi[j],hi[i]][::sign], zone)

    def box(self, x, y, z, w, d, h, zone="lime", bevel=0):
        a,b,c,e = x-w/2, x+w/2, y-d/2, y+d/2
        if bevel > 0:
            k = min(bevel, w/3, d/3)
            loop = [(a+k,c),(b-k,c),(b,c+k),(b,e-k),(b-k,e),(a+k,e),(a,e-k),(a,c+k)]
        else:
            loop = [(a,c),(b,c),(b,e),(a,e)]
        self.prism(loop, (z,z+h), zone)

    def lathe(self, x, y, profile, zone, count=32, smooth=True):
        rings = [[(x+r*cos(2*pi*k/count),y+r*sin(2*pi*k/count),z)
                  for k in range(count)] for r,z in profile]
        self.face(rings[0][::-1], zone)
        self.face(rings[-1], zone)
        for i in range(len(rings)-1):
            for k in range(count):
                j = (k+1)%count
                uv = [(k/count,i/(len(rings)-1)),((k+1)/count,i/(len(rings)-1)),
                      ((k+1)/count,(i+1)/(len(rings)-1)),(k/count,(i+1)/(len(rings)-1))]
                self.face([rings[i][k],rings[i][j],rings[i+1][j],rings[i+1][k]],zone,uv,smooth)

    def rod(self, start, end, r, zone="wood", count=8, tip=None):
        a,b = Vector(start),Vector(end)
        axis = (b-a).normalized()
        u = axis.cross(Vector((0,0,1)) if abs(axis.z)<.9 else Vector((1,0,0))).normalized()
        v = axis.cross(u)
        ring = [u*cos(i*2*pi/count)+v*sin(i*2*pi/count) for i in range(count)]
        lo = [a+r*p for p in ring]
        hi = [b+(tip if tip is not None else r)*p for p in ring]
        self.face(lo[::-1],zone)
        self.face(hi,zone)
        for i in range(count):
            j = (i+1)%count
            self.face([lo[i],lo[j],hi[j],hi[i]],zone,[(i/count,0),( (i+1)/count,0),
                                                       ((i+1)/count,1),(i/count,1)],True)

    def stretch(self, x, y, z, w, h, zone, depth=.06):
        self.box(x,y,z,w,depth,h,zone)

    def object(self, name, mat, collection, recenter=True):
        mesh = bpy.data.meshes.new(name)
        if recenter:
            center = [(min(v[i] for v in self.vertices)+max(v[i] for v in self.vertices))/2 for i in (0,1)]
            vertices = [(x-center[0],y-center[1],z) for x,y,z in self.vertices]
        else:
            vertices = self.vertices
        mesh.from_pydata(vertices, [], self.faces)
        if mesh.validate(verbose=False):
            raise ValueError(f"{name} has invalid mesh data")
        mesh.update()
        mesh.materials.append(mat)
        primary = mesh.uv_layers.new(name="Qasr atlas")
        for poly, coords in zip(mesh.polygons, self.uvs, strict=True):
            poly.use_smooth = poly.index in self.smooth
            for i, uv in zip(poly.loop_indices, coords, strict=True):
                primary.uv[i].vector = uv
        obj = bpy.data.objects.new(name, mesh)
        collection.objects.link(obj)
        return obj


def arch_profile(half, spring, rise, pointed, steps=16):
    curve = []
    for k in range(steps+1):
        x = -half*cos(pi*k/steps)
        t = abs(x/half)
        z = (max(0, 1-t*t)**.5 if not pointed else max(0, 1-t*t)**.5*(1-.43*t))
        curve.append((x, spring+rise*z))
    return curve


def arcade(mesh, x, y, z, width, depth, height, opening, spring, rise, pointed=False, trim="stone"):
    half = opening/2
    outer = width/2
    spring += z
    top = z + height
    soffit = arch_profile(half,spring,rise,pointed)
    if soffit[len(soffit)//2][1] >= top:
        raise ValueError("Arch crown must fit below the cap")
    jamb = outer-half
    for side in (-1,1):
        mesh.box(x+side*(outer+half)/2,y,z,jamb,depth,height,"lime")
        mesh.box(x+side*(outer+half)/2,y,z,jamb,depth+.10,min(.88,height),"salt")
        mesh.box(x+side*(half+.22),y-depth/2-.05,z,.44,.18,spring-z,trim)
    for (xa,za),(xb,zb) in zip(soffit,soffit[1:]):
        mesh.prism([(x+xa,za),(x+xb,zb),(x+xb,top),(x+xa,top)],
                   (y-depth/2,y+depth/2),"lime",axis=1,
                   face_uv=lambda u,v: ((u-x+half)/opening,(v-z)/height))
    border = min(.58, jamb*.62, (top-spring-rise)*.79)
    extrados = arch_profile(half+border,spring,rise+border,pointed)
    for i, ((a,b),(c,d)) in enumerate(zip(zip(soffit,extrados),zip(soffit[1:],extrados[1:]))):
        shape = [(x+a[0],a[1]),(x+c[0],c[1]),(x+d[0],d[1]),(x+b[0],b[1])]
        mesh.prism(shape, (y-depth/2-.15-(i%2)*.014,y-depth/2+.005),trim,axis=1)


def web_screen(mesh, x, y, z, width, height):
    mesh.stretch(x,y+.08,z,width,height,"recess",.12)
    for j in range(5):
        xi = x + width*(j-2)/5
        mesh.stretch(xi,y-.06,z,.066,height,"wood",.10)
    for k in range(5):
        mesh.stretch(x,y-.08,z+height*k/5,width,.058,"wood",.10)


def window(mesh, x, y, z, width=1.4, height=2.1):
    mesh.stretch(x,y-.018,z,width+.44,height+.40,"stone",.14)
    web_screen(mesh,x,y-.13,z+.15,width,height)
    mesh.box(x,y-.17,z-.10,width+.60,.45,.22,"tile",.04)


def ledge(mesh, x, y, z, w, d, zone="stone", h=.30):
    mesh.box(x,y,z,w,d,h,zone,.23)


def jar(mesh, x, y, z, r, height):
    profile = [(r*k,z+height*t) for k,t in
               ((.64,0),(.83,.12),(1,.46),(.90,.69),(.50,.82),(.43,.90),(.51,.92),(.51,1),(.35,1),(.34,.83))]
    mesh.lathe(x,y,profile,"clay",count=18)


def lamp(mesh, x, y, z, length=.8):
    mesh.rod((x,y,z),(x,y,z-length),.038,"rope")
    mesh.lathe(x,y,[(.16,z-length-.52),(.26,z-length-.38),(.22,z-length-.11),
                    (.11,z-length-.03)],"bronze",count=8)
    for j in range(4):
        t = j*pi/2
        mesh.rod((x+.18*cos(t),y+.18*sin(t),z-length-.39),
                 (x+.17*cos(t),y+.17*sin(t),z-length-.14),.036,"bronze",6)


def dome(mesh, x, y, z, radius, rise, ribs=8):
    profile = [(radius,z-.10)]
    for i in range(11):
        t = i*pi/22
        profile.append((max(.16,radius*cos(t)),z+rise*sin(t)))
    profile.append((.16,z+rise))
    mesh.lathe(x,y,profile,"lime",count=48)
    for k in range(ribs):
        a = 2*pi*k/ribs
        points = [(x+(r+.02)*cos(a),y+(r+.02)*sin(a),h) for r,h in profile[1:]]
        for p,q in zip(points[:-1],points[1:-1]):
            mesh.rod(p,q,.047,"stone",count=5)
    mesh.lathe(x,y,[(.33,z+rise-.10),(.32,z+rise+.24),(.14,z+rise+.37),
                    (.15,z+rise+.64),(.24,z+rise+.82),(.08,z+rise+1.04)],"bronze",16)


def door_planks(mesh, x, y, z, w, h):
    for j in range(7):
        mesh.stretch(x+w*(j-3)/7,y,z,w/7-.044,h-.035,"wood",.16)
    for dz in (.62,h-.72):
        mesh.stretch(x,y-.13,z+dz,w+.04,.14,"bronze",.10)
    mesh.rod((x+.37,y-.28,z+h*.51),(x+.37,y-.28,z+h*.61),.085,"bronze",10)


def dome_house():
    m = Masonry()
    ledge(m,0,0,0,20,21.2,"stone",.42)
    m.box(0,9.35,.42,18.4,1.8,10.15,"lime",.32)
    for x in (-8.45,8.45):
        m.box(x,0,.42,1.8,19.5,10.15,"lime",.24)
    arcade(m,0,-9.10,.42,18.4,2,10.15,4.6,4.8,2.6,True,"tile")
    door_planks(m,0,-8.86,.43,4.6,4.75)
    m.box(0,-8.71,5.14,4.62,.11,2.82,"recess")
    for x,w in [(-6.15,1.52),(5.75,1.73)]:
        window(m,x,-10.13,5.04,w,2.15)
    for x in (-8.52,8.52):
        m.box(x,-9.75,.43,1.5,1.24,3.5,"salt",.18)
    ledge(m,0,0,10.45,19.78,21.0,"stone",.42)
    ledge(m,0,0,10.85,19.23,20.62,"tile",.55)
    ledge(m,0,0,11.38,19.69,20.90,"lime",.41)
    m.lathe(0,.72,[(6.82,11.62),(6.82,12.12),(6.43,12.23),(6.43,14.66),(6.67,14.73),
                    (6.67,15.10)],"stone",48)
    m.lathe(0,.72,[(6.69,14.60),(6.69,14.91)],"tile",48)
    for a in (20,65,113,163,208,248,295,339):
        t = radians(a)
        x,y = 6.43*cos(t),.72+6.43*sin(t)
        m.rod((x,y,12.95),(x+.12*cos(t),y+.12*sin(t),13.24),.34,"wood",8)
    dome(m,0,.72,15.08,6.62,4.05,10)
    for x in (-5.1,5.3):
        m.rod((x,-10.14,9.71),(x,-10.73,9.65),.16,"wood")
    jar(m,-5.8,-10.19,.42,.63,1.47)
    jar(m,4.85,-10.34,.42,.54,1.07)
    return m


def stair(mesh, x, y, z, width, run, rise, steps, axis="Y", direction=1):
    for i in range(steps):
        length = run/steps
        h = rise*(i+1)/steps
        d = direction * (-run/2 + length*(i+.5))
        if axis == "Y":
            mesh.box(x,y+d,z,width,length,h,"stone")
            mesh.box(x,y+d-.034*direction,z+h-.115,width+.10,length+.065,.12,"lime")
        else:
            mesh.box(x+d,y,z,length,width,h,"stone")
            mesh.box(x+d-.034,y,z+h-.115,length+.065,width+.10,.12,"lime")


def flat_house():
    m = Masonry()
    ledge(m,0,0,0,18,16,"stone",.38)
    m.box(-1.85,.32,.38,12.60,13.6,8.34,"lime",.36)
    m.stretch(-1.85,-6.516,.40,12.0,.95,"salt",.14)
    m.stretch(-3.5,-6.60,.37,4.25,5.75,"stone",.19)
    door_planks(m,-3.5,-6.76,.41,3.17,5.08)
    window(m,.98,-6.57,4.50,1.8,1.85)
    for x in (-6.7,-1.5,2.8):
        m.rod((x,-6.51,8.43),(x,-7.27,8.26),.17,"wood")
        m.stretch(x,-6.57,6.77,.21,1.36,"salt",.10)
    ledge(m,-1.87,.55,8.52,13.2,14.2,"tile",.38)
    ledge(m,-1.87,.55,8.89,13.2,14.2,"lime",.26)
    # The side stair lands at a gap in the terrace parapet.
    stair(m,6.28,-.04,.38,3.9,13.7,8.76,19)
    m.box(8.56,-.05,.38,.37,13.8,.52,"salt")
    m.rod((8.49,-6.74,1.44),(8.49,6.81,10.21),.13,"wood")
    for i in range(5):
        t=i/4
        m.rod((8.49,-6.70+13.4*t,1.05+8.71*t),(8.49,-6.70+13.4*t,1.49+8.71*t),.10,"wood")
    m.box(5.19,6.76,9.0,5.01,1.80,.16,"stone")
    m.box(-1.90,-6.42,9.13,13.45,.61,1.53,"lime")
    m.box(-1.90,-6.45,10.66,13.58,.75,.23,"stone")
    m.box(-8.45,.48,9.13,.60,14.11,2.03,"lime")
    m.box(-1.90,7.74,9.13,13.46,.48,2.03,"lime")
    m.box(4.53,-.16,9.13,.52,12.22,1.45,"lime")
    m.box(-4.65,4.64,9.13,5.48,3.85,4.62,"lime",.21)
    ledge(m,-4.65,4.64,13.75,5.94,4.20,"tile",.27)
    window(m,-4.66,2.67,10.50,1.42,1.48)
    for x,y,h in [(1.4,-1.9,1.31),(2.65,-2.77,.97),(-6.2,1.18,1.21)]:
        jar(m,x,y,9.15,.53,h)
    return m


def wind_tower():
    m = Masonry()
    ledge(m,0,0,0,8,8,"stone",.52)
    m.box(0,0,.52,6.85,6.85,21.72,"lime",.42)
    m.box(0,0,.53,6.94,6.94,1.42,"salt",.44)
    window(m,0,-3.45,3.24,1.20,2.45)
    window(m,-.5,-3.45,15.25,.76,2.64)
    for h in (8.7,16.9,20.6):
        for x in (-2.54,2.52):
            m.rod((x,-3.39,h),(x,-3.65,h-.09),.14,"wood")
    ledge(m,0,0,22.20,7.72,7.72,"stone",.34)
    ledge(m,0,0,22.53,7.56,7.56,"tile",.57)
    for x in (-3.04,3.04):
        for y in (-3.04,3.04):
            m.box(x,y,23.08,1.50,1.50,9.6,"lime",.11)
    for x in (-1.09,1.09):
        for y in (-3.18,3.18):
            m.box(x,y,23.09,.63,1.18,9.52,"stone")
            m.box(y,x,23.09,1.18,.63,9.52,"stone")
    for sign in (-1,1):
        m.box(0,sign*1.66,23.08,.24,3.35,8.93,"brick")
        m.box(sign*1.66,0,23.08,3.35,.24,8.93,"brick")
    ledge(m,0,0,32.59,7.90,7.90,"lime",.37)
    ledge(m,0,0,32.96,7.97,7.97,"stone",.36)
    for x in (-3.04,3.04):
        for y in (-3.04,3.04):
            m.box(x,y,33.30,1.31,1.31,.70,"lime",.15)
    return m


def watch_tower():
    m = Masonry()
    ledge(m,0,0,0,11,11,"stone",.50)
    m.lathe(0,0,[(4.46,.45),(4.41,2.3),(3.47,18.4),(2.90,26.7)],"lime",24)
    m.lathe(0,0,[(4.47,.45),(4.44,1.97)],"salt",24)
    for z,r in [(9.44,4.15),(18.4,3.55),(25.8,3.24)]:
        m.lathe(0,0,[(r,z),(r,z+.31),(r-.09,z+.48)],"tile",24)
    for z,a in [(4.9,-pi/2),(11.5,-pi/3),(18.8,-pi/2),(22.5,-2*pi/3)]:
        r=4.52-z*.057
        m.rod((r*cos(a),r*sin(a),z),(r*cos(a)*1.03,r*sin(a)*1.03,z+1.6),.26,"recess",8)
    m.lathe(0,0,[(3.1,25.85),(3.8,26.42),(4.62,27.48),(4.73,28.1),(4.73,28.55)],"stone",36)
    for i in range(12):
        a=i*pi/6
        x,y=4.56*cos(a),4.56*sin(a)
        m.rod((x,y,28.41),(x,y,30.22),.17,"stone",8)
        b=a+pi/6
        m.rod((x,y,30.18),(4.56*cos(b),4.56*sin(b),30.18),.14,"tile",8)
    for k in range(8):
        a=k*pi/4
        x,y=2.78*cos(a),2.78*sin(a)
        m.rod((x,y,28.50),(x,y,34.75),.33,"stone",12)
        m.rod((x,y,34.38),(x,y,35.0),.48,"lime",12)
    m.lathe(0,0,[(3.39,34.84),(3.39,35.23),(3.22,35.44),(3.14,36.49)],"tile",32)
    dome(m,0,0,36.40,3.15,3.6,8)
    return m


def gallery():
    m = Masonry()
    ledge(m,0,0,0,32,10,"stone",.39)
    for center in (-12,-4,4,12):
        arcade(m,center,-3.86,.39,8.0,1.4,7.4,5.63,4.25,2.04,False,"stone")
        arcade(m,center,-3.82,8.10,8.0,1.25,6.96,5.12,3.08,2.24,True,"tile")
        lamp(m,center,-3.54,5.66)
        m.stretch(center,-4.58,8.1,5.12,.19,"wood",.10)
        for x in (center-1.70,center,center+1.70):
            m.stretch(x,-4.54,8.10,.12,1.18,"wood",.14)
        m.stretch(center,-4.56,9.28,5.38,.18,"wood",.18)
    m.box(0,4.64,.39,31.30,.63,14.70,"lime")
    m.box(0,4.27,.39,31.20,.16,1.50,"salt")
    m.box(-9.2,.02,7.77,12.07,8.92,.34,"stone")
    m.box(11.35,.02,7.77,9.14,8.92,.34,"stone")
    m.box(2.0,-1.36,7.77,12.66,6.16,.34,"stone")
    stair(m,-1.8,3.16,.39,2.44,17,7.72,16,"X")
    m.rod((-10.3,1.98,1.34),(6.7,1.98,9.36),.10,"wood")
    for i in range(7):
        t=i/6
        m.rod((-10.3+17*t,1.98,.86+7.6*t),(-10.3+17*t,1.98,1.34+8.02*t),.10,"wood")
    ledge(m,0,0,14.93,32,9.98,"stone",.40)
    m.box(-4.05,-4.6,15.30,23.30,.69,.74,"lime")
    m.box(12.16,-4.6,15.30,7.51,.69,1.42,"lime")
    for i,x in enumerate((-13.1,-9.5,-5.5,-1.55,2.50,6.4)):
        m.box(x,-4.61,16.02,1.34,.66,.48 if i%2 else .67,"lime",.09)
    for x in (-12.1,-4.4,3.7,12.2):
        m.rod((x,-4.60,7.45),(x,-4.98,7.47),.16,"wood")
    jar(m,13.44,-.30,.39,.66,1.65)
    jar(m,12.15,.82,.39,.47,1.07)
    return m


def cistern():
    m = Masonry()
    for sign in (-1,1):
        m.box(sign*10.66,0,-.42,8.68,30,.42,"paving")
        m.box(sign*6.68,0,-3.80,.72,21.2,3.91,"stone")
        m.box(sign*6.85,0,.08,1.09,21.0,.26,"tile")
        m.box(sign*7.36,1.33,.33,.54,17.85,.86,"lime",.10)
        m.box(sign*7.36,1.33,1.17,.72,17.93,.21,"stone",.08)
    for y,d in [(-12.80,4.4),(11.1,7.8)]:
        m.box(0,y,-.42,13, d,.42,"paving")
    m.box(0,0,-3.85,12.87,21.00,.31,"stone")
    m.box(0,.45,-2.98,12.55,13.20,.08,"water")
    m.box(0,7.34,-3.78,12.8,.54,3.85,"stone")
    stair(m,0,-8.36,-3.53,12.58,4.42,3.54,8,direction=-1)
    # The well-head stands on the rear deck, with a lower dome than the house.
    for x in (-3.53,3.53):
        for y in (7.67,13.39):
            m.lathe(x,y,[(.57,0),(.57,.30),(.42,.41),(.36,4.47),(.55,4.76)],"stone",14)
    arcade(m,0,7.67,3.70,8.68,.80,2.91,5.8,.04,1.65,False,"tile")
    arcade(m,0,13.39,3.70,8.68,.80,2.91,5.8,.04,1.65,False,"tile")
    ledge(m,0,10.47,6.52,9.14,7.70,"tile",.39)
    dome(m,0,10.47,6.88,3.70,2.56,8)
    for k in range(24):
        a,b=k*pi/12,(k+1)*pi/12
        m.prism([(1.60*cos(a),10.75+1.60*sin(a)),(2.36*cos(a),10.75+2.36*sin(a)),
                 (2.36*cos(b),10.75+2.36*sin(b)),(1.60*cos(b),10.75+1.60*sin(b))],
                (.0,1.76),"stone")
    m.rod((-2.25,10.75,3.70),(2.25,10.75,3.70),.17,"wood",12)
    m.rod((0,10.75,3.70),(0,10.75,.70),.056,"rope")
    jar(m,5.36,11.28,0,.69,1.47)
    jar(m,-5.44,12.68,0,.51,1.02)
    return m


def gate():
    m = Masonry()
    for side in (-1,1):
        x = side*10.0
        ledge(m,x,0,0,6,10,"stone",.54)
        m.box(x,0,.54,5.34,8.90,22.30,"lime",.39)
        m.box(x,0,.55,5.41,9.08,1.72,"salt",.33)
        ledge(m,x,0,22.80,5.92,9.40,"stone",.52)
        ledge(m,x,0,23.30,5.84,9.38,"tile",.55)
        for y in (-3.89,.02,3.89):
            m.box(x,y,23.83,5.54,1.09,1.65,"lime",.14)
        for z in (5.5,13.3,18.2):
            window(m,x,-4.49,z,.63,1.9)
    arcade(m,0,-3.70,0,16.0,2.05,26.08,11.22,10.0,11.82,True,"tile")
    arcade(m,0,-.42,0,15.85,4.51,23.4,10.72,9.65,10.31,True,"stone")
    arcade(m,0,3.74,0,15.75,2.10,23.84,10.42,9.52,10.05,True,"stone")
    for x in (-6.40,6.40):
        m.stretch(x,-4.80,1.19,.73,23.84,"tile",.20)
        m.stretch(x*1.10,-4.78,1.19,.23,23.84,"stone",.16)
    ledge(m,0,-.21,25.78,16.24,9.57,"stone",.43)
    m.box(0,-4.13,26.17,14.98,.91,.67,"tile")
    for x,z in [(-6.45,1.34),(-3.84,1.53),(0,1.86),(3.84,1.53),(6.45,1.34)]:
        m.box(x,-4.16,26.83,1.36,1.00,z,"lime",.15)
    for side in (-1,1):
        m.rod((side*4.96,-2.6,9.1),(side*4.52,-2.6,8.85),.08,"bronze")
        lamp(m,side*4.57,-2.6,8.86,1.36)
    return m


def cloth(mesh, x, y, w, d, high, low, material_id, phase):
    nu, nv = 24, 10
    def position(u,v):
        sag = -.52*sin(v*pi)*(1+.24*cos(6*pi*u))
        drape = -.10*cos(8*pi*u+phase)*(1-v)**3
        return (x+w*(u-.5),y+d*(v-.5),low+(high-low)*v+sag+drape)
    for i in range(nu):
        for j in range(nv):
            uv=[(i/nu,j/nv),((i+1)/nu,j/nv),((i+1)/nu,(j+1)/nv),(i/nu,(j+1)/nv)]
            points=[position(*p) for p in uv]
            mesh.face(points,material_id,uv,True)
        a,b = position(i/nu,0),position((i+1)/nu,0)
        def hem(p,u):
            return (p[0],p[1]-.04,p[2]-.53-.10*cos(12*pi*u))
        mesh.face([a,b,hem(b,(i+1)/nu),hem(a,i/nu)],material_id,
                  [(i/nu,.10),((i+1)/nu,.10),((i+1)/nu,0),(i/nu,0)],True)


def awnings():
    m = Masonry()
    for x,w,c,high,low,phase in [(-3.62,6.56,"madder",7.50,6.24,.34),(3.62,6.56,"indigo",8.01,6.44,1.22)]:
        for dx in (-w/2+.24,w/2-.24):
            for y,z in [(-3.74,low),(3.79,high)]:
                m.rod((x+dx,y,0),(x+dx,y,z+.29),.12,"wood")
                for i in range(4):
                    m.lathe(x+dx,y,[(.149,z-.09+i*.069),(.149,z-.036+i*.069)],"rope",8)
        for y,z in [(-3.74,low),(3.79,high)]:
            m.rod((x-w/2,y,z-.05),(x+w/2,y,z-.05),.09,"wood")
        cloth(m,x,.025,w,7.55,high,low,c,phase)
        m.box(x,1.65,3.20,w-.64,2.3,.20,"wood",.10)
        for dx in (-w/2+.57,w/2-.57):
            for y in (.70,2.57):
                m.rod((x+dx,y,0),(x+dx,y,3.22),.11,"wood")
        for dx,dy,r,h in [(-1.45,.12,.56,.72),(-.3,-.15,.47,.56),(1.12,.18,.55,.62),(2.0,-.2,.39,.52)]:
            jar(m,x+dx,1.65+dy,3.40,r,h)
        m.box(x,1.77,3.40,1.06,1.33,.075,"linen",.06)
    return m


BUILD = {
    "Qasr_Court_Dome_House": dome_house,
    "Qasr_Court_Flat_House": flat_house,
    "Qasr_Wind_Tower": wind_tower,
    "Qasr_Arcade_Gallery": gallery,
    "Qasr_Cistern_Court": cistern,
    "Qasr_Caravan_Gate": gate,
    "Qasr_Awning_Set": awnings,
    "Qasr_Watch_Tower": watch_tower,
}

# Absolute X, Z and yaw for the same proposed at() rows in the plan.
TOWN = [
    ("Caravan Iwan", "Qasr_Caravan_Gate", -8738.62675,-3378.05270,121.78778),
    ("Caravan Gallery", "Qasr_Arcade_Gallery", -8767.22044,-3373.87343,42.71064),
    ("Caravan Badgir", "Qasr_Wind_Tower", -8769.59390,-3349.90748,42.71064),
    ("Market Awnings", "Qasr_Awning_Set", -8847.71822,-3140.00047,-118.09564),
    ("Market Dome", "Qasr_Court_Dome_House", -8864.88395,-3083.28981,-126.69353),
    ("Market Gallery", "Qasr_Arcade_Gallery", -8896.87170,-3112.88005,58.54331),
    ("Cistern", "Qasr_Cistern_Court", -9034.62145,-3010.93917,-192.38711),
    ("Residential Watch", "Qasr_Watch_Tower", -9019.41830,-3047.52966,-12.38711),
    ("Residential Flat", "Qasr_Court_Flat_House", -9017.74777,-3073.78246,-12.38711),
    ("Residential Dome", "Qasr_Court_Dome_House", -9038.11292,-3057.23048,70.09202),
]
ORIGIN = (-8870., -3190.)
# Surveyed arc stations, X, Z and road grade before the pad. See the plan for the survey method.
KILN_ROAD = (
    (0,-8500,-3300,120),(23.99,-8523.74,-3296.54,122.70),(49.81,-8549.39,-3299.49,125.47),
    (78.41,-8576.71,-3307.96,128.36),(109.58,-8605.24,-3320.50,131.38),
    (142.30,-8634.44,-3335.26,134.50),(175.05,-8663.66,-3350.07,137.65),
    (206.22,-8692.19,-3362.62,140.76),(230.39,-8716.23,-3360.17,143.72),
    (254.96,-8737.12,-3347.22,146.45),(281.36,-8756.52,-3329.31,148.89),
    (310.11,-8774.58,-3306.95,151.01),(341.24,-8791.52,-3280.84,152.79),
    (374.37,-8807.60,-3251.86,154.23),(408.89,-8823.13,-3221.04,155.34),
    (443.98,-8838.43,-3189.46,156.11),(478.78,-8853.84,-3158.26,156.56),
    (512.45,-8869.70,-3128.55,156.67),(544.31,-8886.32,-3101.38,156.44),
    (573.86,-8903.99,-3077.68,155.83),(601.02,-8922.92,-3058.22,154.85),
    (626.11,-8943.30,-3043.57,153.46),(650,-8965.23,-3034.11,151.66),
    (673.89,-8988.75,-3029.94,149.45),(698.98,-9013.83,-3030.94,146.83),
    (726.14,-9040.35,-3036.77,143.81),(755.69,-9068.14,-3046.83,140.43),
    (785,-9095.43,-3057.69,137.05),
)
TERRACE = 153.5014463


def world_xy(x,z):
    return x-ORIGIN[0], ORIGIN[1]-z


def road_at(d, offset=0):
    left,right = next((p,q) for p,q in zip(KILN_ROAD,KILN_ROAD[1:]) if q[0]>=d)
    a,x,z,y = left
    b,qx,qz,qy = right
    t = (d-a)/(b-a)
    length = hypot(qx-x,qz-z)
    tx,tz = (qx-x)/length,(qz-z)/length
    px,py = world_xy(x+(qx-x)*t-tz*offset,z+(qz-z)*t+tx*offset)
    return px,py,y+(qy-y)*t-TERRACE


def export(objects, path):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True,
                              export_apply=False, export_yup=True, export_normals=True,
                              export_texcoords=True, export_materials="EXPORT")
    if not path.is_file() or path.stat().st_size < 1000:
        raise RuntimeError(f"Empty export: {path}")


def evaluated_spec(obj):
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = evaluated.to_mesh()
    try:
        mesh.calc_loop_triangles()
        count = len(mesh.loop_triangles)
        if not 0 < count < LIMIT:
            raise ValueError(f"{obj.name}: {count} triangles exceeds the strict {LIMIT} budget")
        if len(mesh.materials) != 1 or not mesh.uv_layers.active:
            raise ValueError(f"{obj.name}: expected one material and atlas UVs")
        limits = [[round(fn(v.co[i] for v in mesh.vertices),4) for i in range(3)] for fn in (min,max)]
        if abs(limits[0][0]+limits[1][0]) > .002 or abs(limits[0][1]+limits[1][1]) > .002:
            raise ValueError(f"{obj.name}: footprint pivot has moved")
        print(f"QASR {obj.name}: {count} triangles, bounds {limits}", flush=True)
        return {"name":obj.name,"triangles":count,"bounds":{"min":limits[0],"max":limits[1]}}
    finally:
        evaluated.to_mesh_clear()


def collection(name):
    group = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(group)
    return group


def instance(name, piece, x, y, yaw, group):
    obj = bpy.data.objects.new(name,piece.data)
    obj.location = x,y,0
    obj.rotation_euler.z = radians(yaw)
    group.objects.link(obj)
    return obj


def sand_material(name, shade, scale, road=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    shader = next(n for n in tree.nodes if n.type=="BSDF_PRINCIPLED")
    shader.inputs["Roughness"].default_value = .91
    geom = tree.nodes.new("ShaderNodeNewGeometry")
    coarse = tree.nodes.new("ShaderNodeTexNoise")
    fine = tree.nodes.new("ShaderNodeTexNoise")
    coarse.inputs["Scale"].default_value=scale
    fine.inputs["Scale"].default_value=1.9
    for node in (coarse,fine):
        tree.links.new(geom.outputs["Position"],node.inputs["Vector"])
        node.inputs["Detail"].default_value=3
    ramp=tree.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position=.25
    ramp.color_ramp.elements[0].color=(*shade[0],1)
    ramp.color_ramp.elements[1].position=.76
    ramp.color_ramp.elements[1].color=(*shade[1],1)
    tree.links.new(coarse.outputs["Fac"],ramp.inputs[0])
    color=ramp.outputs["Color"]
    if road:
        mask=tree.nodes.new("ShaderNodeAttribute")
        mask.attribute_name="KilnRoadShade"
        mix=tree.nodes.new("ShaderNodeMixRGB")
        mix.inputs[2].default_value=(.57,.49,.37,1)
        tree.links.new(mask.outputs["Fac"],mix.inputs[0])
        tree.links.new(color,mix.inputs[1])
        color=mix.outputs[0]
    tree.links.new(color,shader.inputs["Base Color"])
    bump=tree.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value=.24
    bump.inputs["Distance"].default_value=.12
    tree.links.new(fine.outputs["Fac"],bump.inputs["Height"])
    tree.links.new(bump.outputs["Normal"],shader.inputs["Normal"])
    return mat


def smoothstep(t):
    t = min(1,max(0,t))
    return t*t*(3-2*t)


def split_polygon(poly, distance):
    inside, outside = [], []
    for a,b in zip(poly,poly[1:]+poly[:1]):
        da,db=distance(a),distance(b)
        (inside if da >= 0 else outside).append(a)
        if (da > 0 and db < 0) or (da < 0 and db > 0):
            t=da/(da-db)
            p=(a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t)
            inside.append(p)
            outside.append(p)
        elif da == 0:
            outside.append(a)
    return inside,outside


def ground_preview(group, cistern_obj=None):
    mesh=Masonry()
    if cistern_obj:
        pad_centers=[road_at(d)[:2] for d in range(270,691,30)]
        path=[(d,*world_xy(x,z),y-TERRACE) for d,x,z,y in KILN_ROAD]
        @lru_cache(maxsize=65_536)
        def grade_and_distance(x,y):
            segments=[]
            for (_,ax,ay,az),(_,bx,by,bz) in zip(path,path[1:]):
                dx,dy=bx-ax,by-ay
                t=min(1,max(0,((x-ax)*dx+(y-ay)*dy)/(dx*dx+dy*dy)))
                dist=hypot(x-ax-t*dx,y-ay-t*dy)
                segments.append((dist,az+t*(bz-az)))
            nearest=min(d for d,_ in segments)
            weights=[exp(-(d-nearest)/13) for d,_ in segments]
            grade=sum(weight*g for weight,(_,g) in zip(weights,segments))/sum(weights)
            return grade,nearest

        def surface_y(x,y):
            distance=min(hypot(x-px,y-py) for px,py in pad_centers)
            grade,nearest=grade_and_distance(x,y)
            dunes=(3.3*sin(x*.021-y*.016)+2.1*cos(y*.036+x*.022)+8*sin(y*.011))*smoothstep((nearest-12)/120)
            return (grade+dunes)*(smoothstep((distance-58)/75))
        cx,cy,_=cistern_obj.location
        a=cistern_obj.rotation_euler.z
        def u(p): return cos(a)*(p[0]-cx)+sin(a)*(p[1]-cy)
        def v(p): return -sin(a)*(p[0]-cx)+cos(a)*(p[1]-cy)
        cuts=(lambda p:13.8-u(p),lambda p:13.8+u(p),lambda p:13.85-v(p),lambda p:13.85+v(p))
        extent=(-610,655,-555,565)
    else:
        def surface_y(x,y):
            return smoothstep((hypot(x,y)-40)/150)*(4*sin(x*.025)+6*cos(y*.021))
        cuts=()
        extent=(-425,425,-370,460)
    x0,x1,y0,y1=extent
    step=6 if cuts else 8
    for x in range(x0,x1,step):
        for y in range(y0,y1,step):
            poly=[(x,y),(x+step,y),(x+step,y+step),(x,y+step)]
            if cuts and hypot(x-cx,y-cy)<31:
                fragments=[]
                for cut in cuts:
                    poly,outside=split_polygon(poly,cut)
                    fragments.append(outside)
            else:
                fragments=[poly]
            for fragment in fragments:
                if len(fragment)>=3:
                    mesh.face([(px,py,surface_y(px,py)-.035) for px,py in fragment],"sand",smooth=True)
    sand=sand_material("MAT_Qasr_Dune_Preview",((.36,.24,.13),(.62,.45,.27)),.038,road=bool(cuts))
    obj=mesh.object("Kiln road terrain" if cuts else "Court presentation terrain",sand,group,recenter=False)
    if cuts:
        attribute=obj.data.attributes.new("KilnRoadShade","FLOAT","POINT")
        weights=[]
        for x,y,_ in mesh.vertices:
            _,distance=grade_and_distance(x,y)
            drift=1.2*sin(x*.19+y*.13)+.8*cos(x*.23-y*.41)
            weights.append(.93*(1-smoothstep((distance+drift-6)/13)))
        attribute.data.foreach_set("value",weights)
    return surface_y


def town_surfaces(group, mat, height, pieces):
    footprints=[]
    for obj in pieces:
        vertices=list(obj.bound_box)
        size_x=max(v[0] for v in vertices)
        size_y=max(v[1] for v in vertices)
        yaw=obj.rotation_euler.z
        footprints.append((obj.location.x,obj.location.y,cos(yaw),sin(yaw),size_x+1.2,size_y+1.2))

    def clear(x,y):
        return all(abs(c*(x-px)+s*(y-py))>=w or abs(-s*(x-px)+c*(y-py))>=h
                   for px,py,c,s,w,h in footprints)

    mesh=Masonry()
    for d,off,w,n in [(236,25,16,18),(248,27,14,20),(263,24,18,17),(275,20,14,11),
                      (484,-16,14,12),(500,-32,24,15),(515,-23,23,15),
                      (533,-20,18,17),(546,-18,15,15),(699,28,11,13),(712,26,14,20),
                      (721,22,12,18),(708,-13,9,8),(726,-13,12,9)]:
        cx,cy,_=road_at(d,off)
        dx,dy,_=road_at(d+1,off)
        yaw=atan2(dy-cy,dx-cx)
        for i in range(ceil(w/2)):
            for j in range(ceil(n/2)):
                u,v=i*2-w/2+.95,j*2-n/2+.95
                x,y=cx+u*cos(yaw)-v*sin(yaw),cy+u*sin(yaw)+v*cos(yaw)
                if clear(x,y) and (i*23+j*13+d)%17<14:
                    mesh.box(x,y,height(x,y)-.035,1.79,1.82,.094,"paving",.16)
    mesh.object("Loose courtyard setts",mat,group,recenter=False)


def stage_surfaces(group,mat):
    mesh=Masonry()
    for i in range(-14,17):
        for j in range(-19,23):
            if abs(i)>11 and (31*i+7*j)%9>4:
                continue
            if abs(j)>18 and (i*11+j*19)%7>3:
                continue
            x,y=i*2.48+(j%2)*1.24,j*2.58
            mesh.box(x,y,-.052,2.34,2.45,.08,"paving",.13)
    for x,y,seed in [(-23,-6,3),(23,1,9),(-9,35,12),(18,-9,15),(-17,8,19)]:
        for i in range(4):
            jar(mesh,x+sin(i*3.8)*1.32,y+cos(i*2.38)*1.12,0,.48+.18*sin(i+seed),1.13+.40*cos(i+seed))
    mesh.object("Salt market setts and jars",mat,group,recenter=False)


def lighting(scene):
    world=bpy.data.worlds.new("Saltreach afternoon")
    scene.world=world
    world.use_nodes=True
    tree=world.node_tree
    background=next(n for n in tree.nodes if n.type=="BACKGROUND")
    co=tree.nodes.new("ShaderNodeTexCoord")
    sep=tree.nodes.new("ShaderNodeSeparateXYZ")
    ramp=tree.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position=.01
    ramp.color_ramp.elements[0].color=(.64,.73,.81,1)
    ramp.color_ramp.elements[1].position=.46
    ramp.color_ramp.elements[1].color=(.18,.38,.62,1)
    inverse=tree.nodes.new("ShaderNodeMath")
    inverse.operation="MULTIPLY"
    inverse.inputs[1].default_value=-1
    tree.links.new(co.outputs["Normal"],sep.inputs[0])
    tree.links.new(sep.outputs["Z"],inverse.inputs[0])
    tree.links.new(inverse.outputs[0],ramp.inputs[0])
    tree.links.new(ramp.outputs["Color"],background.inputs["Color"])
    background.inputs["Strength"].default_value=.74
    sun=bpy.data.lights.new("Low salt sun","SUN")
    sun.energy=3.15
    sun.color=(1,.84,.65)
    sun.angle=radians(8)
    key=bpy.data.objects.new(sun.name,sun)
    scene.collection.objects.link(key)
    key.rotation_euler=Vector((.52,.36,-.77)).to_track_quat("-Z","Y").to_euler()
    fill=bpy.data.lights.new("Open sky bounce","SUN")
    fill.energy=.32
    fill.color=(.61,.75,1)
    fill.angle=radians(36)
    ambient=bpy.data.objects.new(fill.name,fill)
    scene.collection.objects.link(ambient)
    ambient.rotation_euler=Vector((-.31,.12,-.94)).to_track_quat("-Z","Y").to_euler()


def render(scene, camera, name, eye, target, lens, ortho=None, horizontal=None):
    camera.location=eye
    rotation=(Vector(target)-camera.location).to_track_quat("-Z","Y")
    if horizontal:
        right=rotation @ Vector((1,0,0))
        up=rotation @ Vector((0,1,0))
        direction=Vector(horizontal)
        rotation @= Quaternion((0,0,1),atan2(direction.dot(up),direction.dot(right)))
    camera.rotation_euler=rotation.to_euler()
    camera.data.type="ORTHO" if ortho else "PERSP"
    camera.data.clip_end=2500
    camera.data.lens=lens
    if ortho:
        camera.data.ortho_scale=ortho
    scene.render.filepath=str(RENDERS/name)
    bpy.ops.render.render(write_still=True)
    if not (RENDERS/name).is_file():
        raise RuntimeError(f"Render did not produce {name}")


def overhead(scene, camera, pieces):
    bpy.context.view_layer.update()
    direction=pieces[-1].location-pieces[0].location
    tilt=Vector((138,-128,552))
    rotation=(-tilt).to_track_quat("-Z","Y")
    original_right=rotation @ Vector((1,0,0))
    original_up=rotation @ Vector((0,1,0))
    rotation @= Quaternion((0,0,1),atan2(direction.dot(original_up),direction.dot(original_right)))
    right=rotation @ Vector((1,0,0))
    up=rotation @ Vector((0,1,0))
    corners=[obj.matrix_world @ Vector(v) for obj in pieces for v in obj.bound_box]
    u,v=[(min(p.dot(axis) for p in corners),max(p.dot(axis) for p in corners)) for axis in (right,up)]
    target=right*(sum(u)/2)+up*(sum(v)/2)
    aspect=scene.render.resolution_x/scene.render.resolution_y
    scale=max(u[1]-u[0]+75,(v[1]-v[0]+75)*aspect)
    render(scene,camera,"qasr_courts_overhead_layout.png",target+tilt,target,46,
           scale,horizontal=direction)


def main():
    WORK.mkdir(parents=True,exist_ok=True)
    RENDERS.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    base=collection("COL_Qasr_Pieces")
    mat=material()
    pieces={name:build().object(name,mat,base) for name,build in BUILD.items()}
    specs=[]
    for name,obj in pieces.items():
        rec=evaluated_spec(obj)
        path=WORK/f"{name}.glb"
        export([obj],path)
        rec["glb"]=path.relative_to(ROOT).as_posix()
        specs.append(rec)
    layout=collection("COL_Qasr_Layout")
    town_pieces=[instance(tag,pieces[name],*world_xy(x,z),yaw,layout) for tag,name,x,z,yaw in TOWN]
    layout_path=WORK/"Qasr_Courts_Layout.glb"
    export(town_pieces,layout_path)
    base.hide_render=True
    base.hide_viewport=True
    manifest={"units":"studs","bounds_axes":"Blender X, Y, Z; GLB is Y up, front +Z",
              "grade_local_z":0,"layout_world_origin_xz":ORIGIN,"layout_grade_world_y":TERRACE,
              "layout_glb":layout_path.relative_to(ROOT).as_posix(),"pieces":specs}
    (WORK/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n",encoding="utf-8")
    town_ground=collection("COL_Qasr_Terrain")
    height=ground_preview(town_ground,town_pieces[6])
    town_surfaces(town_ground,mat,height,town_pieces)
    lighting(scene)
    camera=bpy.data.objects.new("CAM_Qasr_Review",bpy.data.cameras.new("CAM_Qasr_Review"))
    scene.collection.objects.link(camera)
    scene.camera=camera
    scene.render.engine=os.environ.get("QASR_ENGINE","BLENDER_EEVEE")
    if scene.render.engine=="CYCLES":
        scene.cycles.device="CPU"
        scene.cycles.samples=16
        scene.cycles.use_denoising=True
    scene.render.image_settings.file_format="PNG"
    scene.render.resolution_x=1600
    scene.render.resolution_y=900
    scene.render.resolution_percentage=100
    scene.view_settings.view_transform="AgX"
    overhead(scene,camera,town_pieces)
    x,y,_=road_at(35)
    tx,ty,_=road_at(255,22)
    render(scene,camera,"qasr_courts_300_kiln_road.png",(x,y,height(x,y)+9.5),(tx,ty,8),49)
    c=town_pieces[6]
    entry=c.rotation_euler.to_matrix() @ Vector((12,-13,5.5))
    focal=c.rotation_euler.to_matrix() @ Vector((-2,4,2.6))
    render(scene,camera,"qasr_courts_eye_height_cistern.png",c.location+entry,c.location+focal,24)
    layout.hide_render=True
    town_ground.hide_render=True
    stage=collection("COL_Qasr_Eye_Study")
    arrangement=[
        ("Caravan iwan", "Qasr_Caravan_Gate",7,23,-13),
        ("Madder court dome", "Qasr_Court_Dome_House",-19,21,13),
        ("Roof terraces", "Qasr_Court_Flat_House",32,15,-17),
        ("Courtyard badgir", "Qasr_Wind_Tower",37,45,-9),
        ("Market arcade", "Qasr_Arcade_Gallery",-40,36,23),
        ("Market canvas", "Qasr_Awning_Set",-19,-1,7),
        ("Far watch", "Qasr_Watch_Tower",-45,59,0),
    ]
    for tag,name,x,y,yaw in arrangement:
        instance(tag,pieces[name],x,y,yaw,stage)
    ground_preview(stage)
    stage_surfaces(stage,mat)
    render(scene,camera,"qasr_courts_eye_height_market.png",(0,-52,5.5),(1,20,13.4),29)


if __name__=="__main__":
    main()

