"""Workshop shadow board. Dimensions in millimetres, viewed from the bench."""
from pathlib import Path
import math
import sys
import bpy
from mathutils.bvhtree import BVHTree

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True
from modeling import build_asset, box, cylinder, material, mesh, paint_group, panel


def panel_shading(root):
    """Bake local occlusion from the actual hanging tools onto the steel sheet."""
    bpy.context.view_layer.update()
    verts, faces = [], []
    for piece in root.children:
        if piece.name.startswith("Perforation"):
            continue
        base = len(verts)
        verts.extend(piece.matrix_basis @ v.co for v in piece.data.vertices)
        faces.extend(tuple(base+i for i in f.vertices) for f in piece.data.polygons)
    tree = BVHTree.FromPolygons(verts, faces)
    rays = []
    for i in range(64):
        r = math.sqrt((i+.5)/64)
        a = i*2.399963
        rays.append((r*math.cos(a), math.sqrt(1-r*r), r*math.sin(a)))
    w, h = 136, 78
    points = [((x/w-.5)*1.64, .011, .033+.934*z/h) for z in range(h+1) for x in range(w+1)]
    quads = [(i,i+w+1,i+w+2,i+1) for i in range(h*(w+1)) if i%(w+1)<w]
    coat = material("Pegboard powder coat", "FFFFFF")
    nodes = coat.node_tree.nodes
    paint = nodes.new("ShaderNodeVertexColor")
    paint.layer_name = "Occlusion"
    coat.node_tree.links.new(paint.outputs["Color"], nodes.get("Principled BSDF").inputs["Base Color"])
    sheet = mesh("ToolPanel", points, quads, coat, (0,0,0), root)
    sheet["preserve_uvs"] = True
    layer = sheet.data.color_attributes.new(name="Occlusion", type="FLOAT_COLOR", domain="POINT")
    for i, point in enumerate(points):
        shade = 0
        for ray in rays:
            dist = tree.ray_cast(point, ray, .13)[3]
            if dist is not None:
                shade += 1-dist/.13
        value = max(.21, 1-1.55*shade/len(rays))
        layer.data[i].color = (value,value,value,1)
    uv = sheet.data.uv_layers.new()
    for loop in sheet.data.loops:
        x, _, z = points[loop.vertex_index]
        uv.data[loop.index].uv = (.5-x/1.64,(z-.033)/.934)


def build_pegboard(root):
    colors = "12222A 273840 35555B 517378 A46738 D59852 E9BD78 DB4930 FFBB26 308CAD F9E5B9 9BD65A"
    pigments = [material("Finish " + c, c) for c in colors.split()]
    ink, black, pine, edge, wood, oak, honey, red, gold, blue, ivory, lime = pigments
    paint_group("Workshop enamel", [ink,pine,edge,honey,red,gold,blue,ivory,lime], .43, coat=.16)
    black = material("Grip rubber", "202932", .84)
    wood = material("Frame hardwood", "925531", .62)
    upright = material("Vertical hardwood", "925531", .62)
    vinyl = material("Electrical tape", "CA3522", .31, coat=.25)
    masking = material("Masking tape", "DEC79C", .83)
    core = material("Paper core", "97714D", .92)
    steel = material("Satin chrome", "C1CFD1", .36, .48)
    iron = material("Gunmetal", "53636A", .48, .38)
    brass = material("Brass", "EFAC50", .39, .42)

    def bar(x, z, w, h, color, y=41, depth=14, bevel=2, angle=0):
        box("Stock", (-x/1000, y/1000, z/1000), (w/1000, depth/1000, h/1000),
            color, root, min(bevel, depth*.4, w*.4, h*.4)/1000, (0, angle, 0))

    def disc(x, z, r, color, y=50, d=5, sides=12):
        cylinder("Fastener", (-x/1000, y/1000, z/1000), r/1000, d/1000,
                 color, root, axis="Y", sides=sides)

    def profile(x, z, pts, color, y=41, d=12):
        part = panel("Profile", [(-u/1000, v/1000) for u,v in pts], -(y+d/2)/1000, d/1000, color, root)
        part.rotation_euler.x = math.pi/2
        part.location = (-x/1000, 0, z/1000)
        mod = part.modifiers.new("Soft edge", "BEVEL")
        mod.width = min(.0016, d*.00025)
        mod.segments = 1

    def ring(x, z, outer, inner, color, y=40, depth=12, count=24):
        verts, faces = [], []
        for radius, offset in [(outer,-depth/2),(outer,depth/2),(inner,depth/2),(inner,-depth/2)]:
            for j in range(count):
                a = j*math.tau/count
                verts.append(((-x+radius*math.cos(a))/1000, (y+offset)/1000, (z+radius*math.sin(a))/1000))
        for i in range(4):
            for j in range(count):
                k, t = (i+1)%4, (j+1)%count
                faces.append((count*i+j,count*k+j,count*k+t,count*i+t))
        part = mesh("Socket", verts, faces, color, (0,0,0), root)
        mod = part.modifiers.new("Rolled edge", "BEVEL")
        mod.width = .0008
        mod.segments = 2
        mod.angle_limit = .5

    def peg(x, z):
        disc(x,z,10,iron,15,8)
        disc(x,z,4,steel,36,46)
        bar(x,z+6,8,20,steel,58,8)

    # Recessed panel with punched holes, timber surround and corner shoes.
    bar(0,500,1660,960,pine,-1,20)
    for z in (106,894):
        bar(0,z,1550,42,iron,-19,16)
    for s in (-1,1):
        bar(s*829,500,42,935,upright,6,45,5)
        bar(s*818,500,8,935,oak,29,3)
        bar(0,500+s*478,1700,44,wood,6,45,5)
        bar(0,500+s*467,1610,7,oak,29,3)
        for t in (-1,1):
            profile(s*830,500+t*480,[(s*u,t*v) for u,v in
                [(-80,19),(19,19),(19,-80),(-18,-80),(-18,-34),(-34,-18),(-80,-18)]],black,32,7)
            for dx,dz in [(0,0),(-60,0),(0,-60)]:
                disc(s*(830+dx),500+t*(480+dz),7,brass,37,5,6)
    for x in range(-780,781,60):
        for z in range(80,941,60):
            cylinder("Perforation",(-x/1000,.011,z/1000),.0048,.0018,ink,root,axis="Y",sides=10)

    # Upper left saw with a closed grip, pinned blade and tensioner.
    for x in (-660,-300):
        peg(x,860)
    profile(-500,800,[(-210,-64),(-210,55),(-184,88),(218,88),(247,56),(247,-64),
        (225,-64),(225,46),(209,64),(-172,64),(-187,44),(-187,-64)],iron)
    bar(-482,877,395,10,red,48,4)
    bar(-482,745,457,14,steel,40,4)
    for i in range(50):
        profile(-680+i*8,739,[(0,0),(7,0),(2,-4)],steel,40,3)
    profile(-700,800,[(-9,61),(-71,50),(-82,33),(-73,-64),(-51,-78),(9,-59),
        (9,-35),(-47,-46),(-54,23),(0,33)],red,42,26)
    bar(-764,789,28,72,black,43,29,5,-.09)
    for x in (-698,-264):
        disc(x,745,9,brass,51,7,6)
    bar(-242,745,32,8,steel)
    bar(-228,745,8,32,black)

    # Hammer with split claw, ferrule and ribbed anti-slip sleeve.
    for x in (-142,-78):
        peg(x,816)
    bar(-110,697,28,270,upright,41,24,6)
    bar(-110,617,38,136,black,41,32,6)
    for i in range(7):
        bar(-110,569+i*16,39,6,iron,41,33)
    for z in (558,681,801):
        bar(-110,z,40,11,gold,41,34)
    bar(-110,850,74,47,steel,41,37,6)
    bar(-65,850,32,28,iron,41,27)
    bar(-46,850,19,46,steel,41,40,4)
    for y in (30,52):
        profile(-110,850,[(-32,20),(-63,15),(-88,-3),(-104,-29),(-68,-9),(-32,-9)],steel,y,14)
    disc(-110,850,11,iron,61,5)

    # Four fluted drivers on a folded rail.
    bar(154,753,306,36,black,25,28)
    bar(154,741,306,16,iron,49,46)
    for i,c in enumerate((red,gold,blue,red)):
        x = 48+i*70
        bar(x,661+i*8,9,165-i*16,steel,52,8)
        bar(x,577+i*16,13,17,iron,52,6)
        bar(x,822,42,130,c,52,36,10)
        bar(x,828,29,87,black,66,14,5)
        bar(x,828,7,65,c,74,4)
        for z in (760,882):
            bar(x,z,46,18,black,52,40,6)
        bar(x,773,44,8,ivory,52,38)
        disc(x,741,5,brass,73,4)

    # Graduated combination spanners with forged jaws and recessed shanks.
    for i in range(5):
        x, low = 380+i*94, 637-i*39
        peg(x,860)
        ring(x,850,25+i,14,steel)
        bar(x,(831+low)/2,23,846-low,steel,40,10)
        bar(x,(830+low)/2,10,770-low,iron,46,3)
        profile(x,low,[(-12,18),(-30,2),(-34,-21),(-22,-37),(-15,-14),
            (6,-9),(20,-24),(15,-44),(32,-32),(36,-10),(28,6),(11,19)],steel,40,14)
        bar(x,808,21,8,(blue,gold,red,blue,gold)[i],47,4)

    # Pliers and cutters with distinct jaws, pivot pins and dipped grips.
    for i,c in enumerate((red,blue,gold)):
        x = -720+i*139
        for s in (-1,1):
            peg(x+s*24,560)
            top = (56,92,39)[i]
            profile(x,560,[(s*u,v) for u,v in [(1,0),(1,top),(6 if i==1 else 16,top),
                (24,21),(18,0),(33,-56),(19,-56),(4,-14)]],steel)
            profile(x,560,[(s*u,v) for u,v in [(14,-33),(39,-29),(38,-50),
                (51,-132),(45,-160),(26,-157),(29,-126),(19,-59)]],c,41,23)
            bar(x+s*39,441,13,52,black,53,4,2,s*.11)
        disc(x,560,22,iron,48,10)
        disc(x,560,12,steel,54,5,8)
        bar(x,560,14,3,black,57,2,0,.55)

    # Tape and graduated square.
    for x,c,r,bore,width in [(-292,masking,57,32,34),(-154,vinyl,49,21,22)]:
        peg(x,500)
        z = 504-bore
        ring(x,z,r,bore+4,c,35,width,48)
        ring(x,z,bore+4.2,bore,core,35,width-2,48)
    bar(566,357,332,47,steel,37,8)
    bar(726,260,51,240,upright,38,24,4)
    bar(700,260,7,239,brass,38,26)
    for i in range(28):
        bar(412+10*i,373-(i%5==0)*4,2,12+(i%5==0)*8,black,42,2,0)
    for z in (165,258,353):
        disc(726,z,7,brass,52)
    for x in (430,670):
        peg(x,328)

    # Lower rail: socket set, ratchet and spirit level.
    bar(202,424,322,35,ink,31,42)
    for i in range(9):
        x = 65+i*34
        bar(x,451+i*2,22+i,37+i*4,steel,41,25,4)
        bar(x,461+i*4,23+i,5,iron,41,26)
    bar(202,414,322,12,red,54,6)
    for x in (91,303):
        peg(x,312)
    bar(204,326,271,20,steel,39,14)
    bar(272,326,149,32,black,39,26,6)
    bar(270,326,110,12,blue,53,5)
    disc(66,326,32,steel,39,24,20)
    disc(66,326,24,iron,53,8)
    bar(66,326,23,23,steel,63,15)
    for x in (-249,249):
        peg(x,158)
        bar(x*1.36,192,28,65,black,40,33,5)
    bar(0,192,660,59,gold,40,27,4)
    for z in (168,216):
        bar(0,z,648,4,honey,55,4)
    for x,a in [(-251,math.pi/2),(0,0),(251,.78)]:
        bar(x,192,55,25,ink,56,6,2,a)
        bar(x,192,43,13,lime,60,4,1,a)
        disc(x,192,5,ivory,63,3)
        for s in (-9,9):
            bar(x+s*math.cos(a),192+s*math.sin(a),2,14,ink,63,2,0,a)

    # Folded shelf and open parts bins with visible socket heads.
    bar(-544,103,518,22,iron,53,99)
    bar(-544,122,518,26,black,99,8)
    for x,c in [(-717,blue),(-565,gold)]:
        for s in (-1,1):
            bar(x+s*65,162,9,95,c,54,74)
        bar(x,162,126,95,c,21,9)
        bar(x,150,130,70,c,87,9)
        bar(x,186,137,9,c,88,15)
        bar(x,165,63,22,black,93,4)
        disc(x,165,8,steel,97,6,6)
        disc(x,165,4,ink,101,3,6)
        for i in range(5):
            disc(x-46+i*23,187+(i%3)*9,14,iron if i%2 else steel,56+i*3,15,6)
    bar(-398,163,82,97,red,55,66,12)
    bar(-398,211,55,23,iron,55,47,5)
    bar(-398,227,31,14,brass,55,26)
    profile(-398,230,[(-5,0),(5,0),(15,51),(55,86),(52,91),(6,57)],brass,55,8)
    disc(-398,165,22,ivory,89,4,20)
    profile(-398,165,[(0,16),(10,-3),(8,-10),(0,-14),(-8,-10),(-10,-3)],red,93,3)

    panel_shading(root)
    for piece in root.children:
        piece["merge_name"] = "WorkshopBoard"


build_asset(source, build_pegboard)
