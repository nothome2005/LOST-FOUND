"""Terminal 04 baggage platform. Dimensions in mm, rear at -Y."""
from pathlib import Path
from math import pi, sin, cos
from random import Random
import sys
import bpy

source = Path(__file__).resolve()
sys.dont_write_bytecode = True
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
from modeling import build_asset, material, box, cylinder, outline, mesh, rings, tube, paint_group

Q = pi / 2
signs = (-1, 1)


def m(p):
    return tuple(v / 1000 for v in p)


def build(root):
    gold = material("Apron enamel", "E7A232", .48, .19)
    amber = material("Ochre primer", "AD5B20", .58, .2)
    iron = material("Gunmetal", "505858", .46, .58)
    alloy = material("Zinc", "A7A795", .37, .63)
    steel = material("Pressed steel", "767974", .51, .48)
    black = material("Graphite", "252624", .68)
    rubber = material("Tire", "363432", .83)
    cream = material("Ivory", "F6E3B1")
    red = material("Vermilion", "C04022")
    green = material("Dispatch green", "254945")
    board = material("Hardboard", "74452C")
    paint_group("Dispatch ink", [black, rubber, cream, red, green, board], .73)
    paint_group("Worn metal", [iron, alloy, steel], .45)
    bpy.data.materials["Worn metal"].node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = .54
    paint_group("Safety enamel", [gold, amber], .48)

    def block(name, p, dims, mat, bevel=1, rot=(0, 0, 0)):
        return box(name, m(p), m(dims), mat, root, bevel / 1000, rot)

    def rod(name, p, r, length, mat, axis="Z", n=12):
        o = cylinder(name, m(p), r/1000, length/1000, mat, root, sides=n, axis=axis)
        if n >= 10:
            for f in list(o.data.polygons)[2:]:
                f.use_smooth = True
        return o

    def print_line(text, p, w, h, mat, angle=0):
        font = bpy.data.curves.new(text, "FONT")
        font.body = text
        font.align_x = font.align_y = "CENTER"
        font.resolution_u = 3
        bold = Path("C:/Windows/Fonts/ARIALNB.TTF")
        if bold.exists():
            font.font = bpy.data.fonts.load(str(bold), check_existing=True)
        o = bpy.data.objects.new(text, font)
        bpy.context.collection.objects.link(o)
        bpy.context.view_layer.update()
        data = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        bpy.data.objects.remove(o, do_unlink=True)
        o = bpy.data.objects.new(text, data)
        bpy.context.collection.objects.link(o)
        data.materials.append(mat)
        o.parent = root
        for dim, size in enumerate((w, h)):
            coords = [v.co[dim] for v in data.vertices]
            mid = (max(coords)+min(coords))/2
            for v in data.vertices:
                v.co[dim] = (v.co[dim]-mid)*size/1000/(max(coords)-min(coords))
        o.location = m(p)
        o.rotation_euler = (Q, 0, angle)

    def patch(name, points, mat):
        mesh(name, [m(p) for p in points], [tuple(range(len(points)))], mat, (0,0,0), root)

    def bent(name, path, radius, mat, rotation, pos, loop=False):
        # Sweep in a horizontal plane to keep a constant tube section through each bend.
        if loop:
            # Give both ends of each long straight a local tangent.
            points = []
            for a,b in zip(path, path[1:]+path[:1]):
                points.append(a)
                if max(abs(x-y) for x,y in zip(a,b)) > 60:
                    for dist in (8,-8):
                        points.append(tuple(v+dist*(y-x)/max(abs(y-x),1) for v,x,y in zip(a if dist>0 else b,a,b)))
            path = points
        o = tube(name, [m((x,y,0)) for x,y in path], radius/1000, mat, root, sides=12, closed=loop)
        o.rotation_euler = rotation
        o.location = m(pos)
        for f in o.data.polygons:
            f.use_smooth = len(f.vertices) == 4

    def arch(width, base, top, r):
        half = [(-width,base), (-width,top-r-12)]
        half += [(-width+r-r*cos(i*Q/6),top-r+r*sin(i*Q/6)) for i in range(7)]
        half.append((-width+r+12,top))
        return half + [(-x,z) for x,z in reversed(half)]

    # Rolled chassis, dark gasket and alternating raised anti-slip lozenges.
    rings("Chassis", list(map(m, [
        (161,748,1308,27),(167,760,1320,33),(215,760,1320,33),(221,748,1308,27)])),
        gold, (0,0,0), root)
    block("Seal", (0,0,221), (662,1220,6), black, 2)
    block("Bed", (0,0,225), (650,1208,6), iron, 2)
    verts, faces = [], []
    for i in range(-8,9):
        for j in range(-16,17):
            a = (-1)**(i+j)*Q/2
            k = len(verts)
            for u,v,z in [(-18,0,227.9),(0,-4,227.9),(18,0,227.9),(0,4,227.9),(-9,0,230),(9,0,230)]:
                verts.append(m((i*36+u*cos(a)-v*sin(a),j*36+v*cos(a)+u*sin(a),z)))
            faces.extend(tuple(k+t for t in f) for f in [(0,1,4),(4,1,5),(1,2,5),(5,2,3),(4,5,3),(0,4,3)])
    mesh("Checker plate", verts, faces, steel, (0,0,0), root)
    rng = Random(407)
    for s in signs:
        block("Longeron", (s*272,0,154), (54,1150,18), iron, 3)
        block("Crossmember", (0,s*340,154), (495,45,18), iron, 3)
        print_line("MAX 250 KG", (381*s,0,191), 213,27, black,s*Q)
        print_line("BAGGAGE   /   T04", (0,s*661,191), 337,31, black, Q*(s+1))
        for t in signs:
            for j in range(5):
                y = t*(214+j*53)
                patch("Chevron", [(380.5*s,y+s*u,z) for u,z in [(-25,171),(2,171),(25,211),(-2,211)]], black)
            block("Rub rail", (s*378,t*567,191), (20,135,46), black, 6)
            block("End pad", (s*280,t*658,191), (138,20,46), black, 6)
            for d in signs:
                rod("Rivet", (s*388,t*567+d*48,191), 6,3,steel,"X",8)
                rod("Rivet", (s*280+d*48,t*668,191), 6,3,steel,"Y",8)
            block("Reflector", (s*280,t*669,191), (67,3,19), red if t<0 else cream, 1)
        for j in range(52):
            y = rng.uniform(-480,480)
            z = rng.choice([169,213])+rng.uniform(-2,2)
            w = rng.uniform(2,19)
            patch("Scuff", [(380.25*s,y+s*u,z+v) for u,v in [(-w,0),(w*.2,-1.6),(w,0),(0,2.1)]],
                  rng.choice([amber,steel,amber]))

        # Low side gates with welded mesh, hinges and keeper collars.
        bent("Gate", [(u*1000,v*1000) for u,v in outline(1.20,.221,.023,5)], 10, steel,
             (Q,0,Q), (s*347,0,349))
        for j in range(-9,10):
            rod("Wire", (s*347,j*61,349), 3,218,iron,n=6)
        for z in (294,349,404):
            rod("Wire", (s*351,0,z), 3,1195,iron,"Y",6)
        for t in signs:
            block("Hinge", (s*347,t*445,235), (31,56,30), gold, 3)
            block("Keeper", (s*347,t*606,437), (41,64,39), gold, 4)
            rod("Catch", (s*369,t*590,437), 7,6,iron,"X",6)
            x,y = s*347,t*625
            rod("Foot", (x,y,226), 25,12,amber)
            rod("Socket", (x,y,251), 20,43,iron)
            rod("Collar", (x,y,271), 22,9,alloy)
            rod("Tape", (x,y,592), 17.6,88,cream if t<0 else gold)
            for z in (558,626):
                rod("Band", (x,y,z), 18,10,red if t<0 else black)

        mat = gold if s<0 else iron
        top = 995 if s<0 else 910
        bent("Headboard", arch(347,222,top,75), 17,mat,(Q,0,0),(0,s*625,0))
        for z in (318,top-171):
            rod("Crossrail", (0,s*625,z),14,694,mat,"X")
        for x in (-170,0,170):
            rod("Stay", (x,s*625,(top+147)/2),11,top-489,mat)
        rod("ID band", (s*189,625,910),17.6,103,gold,"X")
        for j in (-1,0,1):
            rod("Black stripe", (s*189+j*32,625,910),18,14,black,"X")
        rod("Grip", (s*170,-758,908),22,142,rubber,"X",20)
        for j in range(-5,6):
            rod("Knurl", (s*170+j*12,-758,908),23,5,black,"X",16)
        for t in signs:
            rod("Ferrule", (s*170+t*70,-758,908),25,10,black,"X",16)
        rod("Weld", (s*347,-639,908),20,17,amber,"Y")
    bent("Push bar", arch(347,625,758,79),17,gold,(pi,0,0),(0,0,908))
    rod("Sleeve", (0,-758,908),18,200,iron,"X")

    # Worn paint on the push posts and frame lip.
    for s in signs:
        for j in range(48):
            z = rng.choice((rng.uniform(275,346),rng.uniform(740,818),rng.uniform(451,538)))
            a = rng.uniform(0,pi*2)
            h = rng.uniform(2,11)
            points = [(s*347+17.7*cos(a+u),-625+17.7*sin(a+u),z+v)
                      for u,v in [(0,-h),(.16,-h*.3),(.08,h),(-.13,h*.35),(-.19,0)]]
            patch("Paint chip",points,rng.choice([amber,steel,iron]))
        for j in range(42):
            y = rng.uniform(-593,593)
            w = rng.uniform(3,24)
            patch("Lip wear",[(s*(369+u), y+s*v,221.25) for u,v in
                  [(-4,0),(1,-w),(4,0),(2,w*.7),(0,w)]],rng.choice([amber,steel]))

    # Rear manifest, offset to keep a view between the rails.
    block("Clipboard", (69,-652,735), (202,10,243), board,4)
    block("Carbon copy", (71,-659,731), (180,3,211), cream,1,(0,.044,0))
    block("Manifest", (69,-662,731), (181,2,211), cream, .6)
    block("Header", (69,-664,784), (165,1,36), green,0)
    print_line("TERMINAL 04", (69,-665,784),134,21,cream)
    print_line("BAGGAGE   CONTROL", (69,-664,752),139,10,black)
    for j in range(7):
        block("Rule", (69,-664,737-j*15), (160,1,1), iron,0)
        if j<5:
            block("Record", (26,-664,730-j*15), (rng.randint(28,70),1,3),iron,0)
    for x in (73,116):
        block("Column", (x,-664,692), (1,1,90),iron,0)
    block("Stamp", (112,-666,661), (63,2,30),red,0)
    print_line("04-17", (112,-668,661),52,17,cream)
    block("Clip", (69,-669,831), (97,13,34),alloy,3)
    rod("Spring", (69,-674,848),8,94,iron,"X")
    for x in (36,102):
        rod("Stud", (x,-676,829),4,3,iron,"Y",8)
        block("Bracket", (x,-641,822), (13,28,12),steel,1)

    for s in signs:
        for t in signs:
            x,y = s*272,t*524
            rod("Swivel", (x,y,143),43,16,steel,n=20)
            rod("Race", (x,y,134),37,8,black,n=20)
            block("Crown", (x,y,131), (80,78,9),alloy,2)
            cy = y-24
            for r,w,mat in [(64,32,rubber),(61,40,black),(48,42,steel),(41,44,iron),
                            (36,46,alloy),(21,48,iron),(14,69,black),(10,80,alloy)]:
                rod("Wheel", (x,cy,64),r,w,mat,"X",32 if r>21 else 6)
            for d in signs:
                block("Fork", (x+d*30,cy+13,96), (9,43,80),steel,4,(-.38,0,0))
                for j in range(6):
                    rod("Hub bolt", (x+d*24,cy+29*cos(j*pi/3),64+29*sin(j*pi/3)),3,3,iron,"X",6)
            if t<0:
                block("Brake arm", (x,cy-44,126), (76,67,8),iron,2,(.14,0,0))
                block("Pedal", (x,cy-87,120), (74,36,9),red,2)
                for j in range(3):
                    block("Tread", (x,cy-95+j*8,125), (62,4,2),black,.5)


build_asset(source, build)

