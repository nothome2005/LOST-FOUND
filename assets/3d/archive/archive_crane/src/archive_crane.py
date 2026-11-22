"""Build the archive hoist with exposed drums and a continuous wire-rope path."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, cylinder, empty, material, tube, build_asset


ROPE_RADIUS = 0.016
DRUM_WRAP_RADIUS = 0.174
DRUM_Y = -DRUM_WRAP_RADIUS
DRUM_Z = 3.82
EXIT_Z = 3.79
SOCKET_Z = 2.76
ROPE_POSITIONS = (("Left", -0.205), ("Right", 0.205))


def build_bridge(root, enamel, iron, steel):
    bridge = empty("Gantry", parent=root)
    for side, x in (("Left", -0.86), ("Right", 0.86)):
        box(f"{side}WallPlate", (x, -1.185, 3.93), (.30, .085, .66), iron, bridge, .012)
        for bolt_x in (x - .105, x + .105):
            for z in (3.70, 4.16):
                cylinder("WallAnchor", (bolt_x, -1.133, z), .019, .025,
                         steel, bridge, sides=6, axis="Y")
        box(f"{side}Cantilever", (x, -.70, 4.23), (.235, 1.02, .16),
            enamel, bridge, .013)
        tip, foot = (x, -.26, 4.16), (x, -1.14, 3.73)
        length = math.dist(tip, foot)
        angle = math.atan2(tip[2] - foot[2], tip[1] - foot[1])
        midpoint = tuple((a + b) * .5 for a, b in zip(tip, foot))
        box(f"{side}DiagonalBrace", midpoint, (.125, length, .11),
            iron, bridge, .010, rotation=(angle, 0, 0))

    box("CrossbeamWeb", (0, -.33, 4.16), (2.68, .09, .25), enamel, bridge, .007)
    for z in (4.018, 4.302):
        box("CrossbeamFlange", (0, -.33, z), (2.72, .32, .034), enamel, bridge, .005)
    for x in (-1.27, 1.27):
        box("EndPlate", (x, -.36, 4.16), (.15, .28, .25), iron, bridge, .012)
        for z in (4.08, 4.24):
            cylinder("EndPlateBolt", (x, -.205, z), .024, .035, steel, bridge, sides=6, axis="Y")


def build_winch(root, enamel, iron, steel, rope):
    housing = empty("Winch", parent=root)
    for x in (-.48, .48):
        box("Hanger", (x, -.27, 3.958), (.125, .24, .305), enamel, housing, .015)
        box("BearingPedestal", (x, DRUM_Y, DRUM_Z), (.118, .255, .239),
            iron, housing, .023)
        cylinder("BearingCap", (x, DRUM_Y, DRUM_Z), .096, .136,
                 steel, housing, sides=28, axis="X")
        for z in (3.738, 3.924):
            cylinder("BearingBolt", (x, -.033, z), .016, .025,
                     steel, housing, sides=6, axis="Y")

    box("Gearbox", (.635, DRUM_Y, DRUM_Z), (.253, .295, .34),
        iron, housing, .035)
    box("GearboxCover", (.637, -.015, DRUM_Z), (.19, .038, .25),
        enamel, housing, .020)
    for x in (.566, .708):
        for z in (3.731, 3.909):
            cylinder("GearboxBolt", (x, .009, z), .015, .016, steel, housing, sides=6, axis="Y")

    cylinder("DriveMotor", (.917, DRUM_Y, DRUM_Z), .101, .329,
             iron, housing, sides=32, axis="X")
    for x in (.811, .849, .887, .925, .963, 1.001):
        cylinder("MotorCoolingFin", (x, DRUM_Y, DRUM_Z), .117, .012,
                 iron, housing, sides=32, axis="X")
    cylinder("FanShroud", (1.079, DRUM_Y, DRUM_Z), .112, .053,
             enamel, housing, sides=32, axis="X", upper=.091)
    box("TerminalBox", (.924, -.192, 3.953), (.15, .11, .074),
        iron, housing, .013)
    cylinder("BrakeBody", (-.632, DRUM_Y, DRUM_Z), .123, .205,
             iron, housing, sides=32, axis="X")
    cylinder("BrakeCover", (-.751, DRUM_Y, DRUM_Z), .108, .051,
             enamel, housing, sides=32, axis="X")
    tube("MotorConduit", [(1.0, -.23, 3.96), (1.045, -.27, 4.013),
                           (.94, -.46, 4.027), (.61, -.56, 4.069),
                           (.61, -.57, 4.175)],
         .015, iron, housing, sides=10)

    drums = empty("Drums", (0, DRUM_Y, DRUM_Z), root)
    cylinder("DriveShaft", (0, 0, 0), .057, 1.12, steel, drums, sides=24, axis="X")
    for _, x in ROPE_POSITIONS:
        cylinder("DrumCore", (x, 0, 0), .159, .287,
                 iron, drums, sides=56, axis="X")
        for edge in (-.154, .154):
            cylinder("DrumFlange", (x + edge, 0, 0), .209, .028,
                     enamel, drums, sides=56, axis="X")
            cylinder("FlangeHub", (x + edge * 1.105, 0, 0), .090, .015,
                     steel, drums, sides=36, axis="X")
            # The fasteners give the flange a visible reference as it turns.
            for angle in (0.25, 2.34, 4.44):
                cylinder("FlangeFastener", (x + edge * 1.118, .127 * math.cos(angle),
                                             .127 * math.sin(angle)),
                         .013, .016, steel, drums, sides=6, axis="X")

    windings = empty("DrumRopeWindings", parent=root)
    for side, x in ROPE_POSITIONS:
        # Ease the axial pitch to zero at the tangent of the final winding.
        side_sign = math.copysign(1, x)
        lead = []
        for step in range(257):
            remaining = 1 - step / 256
            axial = side_sign * .132 * remaining * min(1, remaining * 72)
            lead.append(drum_point(x + axial, remaining * 4 * math.tau))
        lead.append((x, 0, EXIT_Z))
        sides = 16
        winding = tube(f"DrumLead{side}", lead, ROPE_RADIUS, rope, windings, sides=sides)
        distances = [0.0]
        for before, after in zip(lead, lead[1:]):
            distances.append(distances[-1] + math.dist(before, after))
        length = EXIT_Z - SOCKET_Z
        v_coords = [1 + (d - distances[-1]) / length for d in distances]
        unwrap_wire(winding, sides, v_coords, cap_start=1)
        empty(f"DrumExit{side}", (x, 0, EXIT_Z), root)


def drum_point(x, angle):
    return (x, DRUM_Y + DRUM_WRAP_RADIUS * math.cos(angle),
            DRUM_Z + DRUM_WRAP_RADIUS * math.sin(angle))


def build_payout_ropes(root, rope):
    payout = empty("PayoutCables", (0, 0, EXIT_Z), root)
    length = EXIT_Z - SOCKET_Z
    sides = 24
    for side, x in ROPE_POSITIONS:
        payout_rope = cylinder(f"WireRope{side}", (x, 0, -length / 2), ROPE_RADIUS, length,
                               rope, payout, sides=sides)
        unwrap_wire(payout_rope, sides, [2.0, 1.0], cap_start=2, u_direction=-1)


def unwrap_wire(wire, sides, v_coords, cap_start, u_direction=1):
    """Follow the circumference and arc length instead of projecting the turns apart."""
    wire["preserve_uvs"] = True
    uv = wire.data.uv_layers.new(name="UVMap")
    for ring, (v0, v1) in enumerate(zip(v_coords, v_coords[1:])):
        for side in range(sides):
            face = wire.data.polygons[cap_start + ring * sides + side]
            face.use_smooth = True
            u0, u1 = u_direction * side / sides, u_direction * (side + 1) / sides
            for loop, coord in zip(face.loop_indices, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
                uv.data[loop].uv = coord


def build_spreader(root, enamel, iron, steel):
    spreader = empty("Spreader", parent=root)
    for y in (-.895, .895):
        box("SpreaderSide", (0, y, 2.264), (2.37, .105, .112),
            enamel, spreader, .009)
    for x in (-1.14, 1.14):
        box("SpreaderEnd", (x, 0, 2.264), (.105, 1.682, .112),
            enamel, spreader, .009)
        for y in (-.895, .895):
            box("CornerShoe", (x, y, 2.244), (.14, .086, .12), iron, spreader, .009)
            cylinder("PickupPin", (x, y, 2.22), .023, .167, steel, spreader, sides=16, axis="X")
            tube("AngledSpreaderStanchion", [(x * .92, y * .94, 2.315),
                                             (x * .164, y * .116, 2.616)],
                 .038, enamel, spreader, sides=8)

    box("EqualizerPlate", (0, 0, 2.605), (.60, .24, .086), enamel, spreader, .013)
    for side, x in ROPE_POSITIONS:
        for lug in (-.050, .050):
            box("SocketLug", (x + lug, 0, 2.677), (.035, .114, .129),
                iron, spreader, .013)
        cylinder("SocketPin", (x, 0, 2.676), .028, .154, steel, spreader, sides=24, axis="X")
        cylinder("SwagedRopeSocket", (x, 0, 2.725), .036, .090, steel, spreader,
                 sides=28, upper=.028)
        empty(f"SpreaderSocket{side}", (x, 0, SOCKET_Z), spreader)


def build_archive_crane(root):
    # Blender slots are placeholders. Godot imports all surfaces with Material Maker maps.
    enamel = material("archive_crane_enamel", "C28A33", roughness=.54)
    iron = material("archive_crane_cast_iron", "444A50", roughness=.68, metallic=.48)
    steel = material("archive_machined_steel", "788185", roughness=.46, metallic=.70)
    rope = material("archive_crane_cable", "656A6D", roughness=.52, metallic=.76)
    build_bridge(root, enamel, iron, steel)
    build_winch(root, enamel, iron, steel, rope)
    build_payout_ropes(root, rope)
    build_spreader(root, enamel, iron, steel)


if __name__ == "__main__":
    build_asset(source, build_archive_crane)
