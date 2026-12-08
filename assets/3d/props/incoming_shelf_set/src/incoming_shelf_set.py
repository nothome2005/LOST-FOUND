"""Generate dressed 4-tier Incoming Baggage shelving unit with tag rolls, totes, boxes & clipboard."""

from pathlib import Path
import math
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, box, cylinder, material, tube


def build_incoming_shelf_set(root):
    steel_dark = material("RackSteelDark", "464A45", 0.60, 0.30)
    steel_shelf = material("RackSteelShelf", "7B7D75", 0.52, 0.32)
    cardboard = material("Cardboard", "B08A5E", 0.90)
    tape = material("Tape", "C7B183", 0.48)
    tote_green = material("ToteGreen", "5C7856", 0.68)
    tote_blue = material("ToteBlue", "4F6E7D", 0.68)
    tote_grey = material("ToteGrey", "6D7270", 0.72)
    tote_ochre = material("ToteOchre", "C8963E", 0.65)
    tag_roll = material("TagRoll", "EADCA6", 0.76)
    tag_white = material("TagPaperWhite", "F0E8D4", 0.78)
    tag_yellow = material("TagPaperYellow", "E0A636", 0.74)
    tag_red = material("TagAccentRed", "C64234", 0.68)
    tag_blue = material("TagAccentBlue", "3E6A88", 0.68)
    tag_ink = material("TagInk", "252826", 0.85)
    tag_core = material("TagCore", "4E3D2E", 0.80)
    wood = material("ClipWood", "8B6440", 0.75)
    paper = material("ClipPaper", "F1E8D2", 0.85)

    w, d, h = 1.90, 0.52, 1.94
    # 4 corner posts (front faces +Y)
    for sx in (-w * 0.48, w * 0.48):
        for sy in (-d * 0.46, d * 0.46):
            box(f"Post{sx:.1f}_{sy:.1f}", (sx, sy, h * 0.5), (0.048, 0.048, h), steel_dark, root, bevel=0.004)
            box(f"Foot{sx:.1f}_{sy:.1f}", (sx, sy, 0.012), (0.09, 0.09, 0.024), steel_dark, root, bevel=0.003)

    tiers = (0.16, 0.72, 1.28, 1.92)
    for tz in tiers:
        box(f"Shelf{tz:.2f}", (0, 0, tz), (w, d, 0.030), steel_shelf, root, bevel=0.004)
        for side in (-1, 1):
            box(f"Beam{tz:.2f}_{side}", (0, side * d * 0.47, tz - 0.025), (w, 0.026, 0.044), steel_dark, root, bevel=0.003)
    # Diagonal X-brace on back (-Y)
    tube("BackBraceA", [(-w * 0.46, -d * 0.47, 0.25), (w * 0.46, -d * 0.47, 1.85)], 0.010, steel_dark, root, sides=5)
    tube("BackBraceB", [(w * 0.46, -d * 0.47, 0.25), (-w * 0.46, -d * 0.47, 1.85)], 0.010, steel_dark, root, sides=5)

    # --- Tier 1 (z=0.175): grey & olive storage crates + cardboard box ---
    box("CrateGreyA", (-0.60, 0.0, 0.33), (0.44, 0.38, 0.28), tote_grey, root, bevel=0.008)
    box("CrateGreyLid", (-0.60, 0.0, 0.48), (0.46, 0.40, 0.03), steel_dark, root, bevel=0.005)
    box("CrateBlueB", (-0.05, 0.02, 0.30), (0.42, 0.36, 0.22), tote_blue, root, bevel=0.008)
    box("BoxTier1", (0.52, 0.0, 0.32), (0.48, 0.38, 0.26), cardboard, root, bevel=0.006, rotation=(0, 0, 0.08))
    box("TapeTier1", (0.52, 0.0, 0.452), (0.06, 0.382, 0.005), tape, root, bevel=0.001, rotation=(0, 0, 0.08))

    # --- Tier 2 (z=0.735): LEFT (-x) has totes & tag stack; RIGHT (+0.58) left open for DeskLamp! ---
    box("SmallToteGreen", (-0.64, 0.0, 0.85), (0.36, 0.32, 0.20), tote_green, root, bevel=0.007)
    box("SmallToteOchre", (-0.20, 0.02, 0.82), (0.32, 0.30, 0.14), tote_ochre, root, bevel=0.007)
    box("TagStackA", (0.14, 0.04, 0.78), (0.20, 0.24, 0.06), tag_roll, root, bevel=0.003)
    box("TagStackB", (0.15, 0.03, 0.83), (0.18, 0.22, 0.04), paper, root, bevel=0.002, rotation=(0, 0, -0.10))

    # --- Tier 3 (z=1.295): 3-bay baggage tag roll dispenser + storage boxes ---
    rod_y, rod_z = 0.00, 1.400
    guide_y, guide_z = 0.130, 1.358
    # Dispenser base plate seated flush on Shelf1.28 (top z=1.295)
    box("DispenserBase", (-0.44, 0.03, 1.303), (0.76, 0.26, 0.016), steel_dark, root, bevel=0.003)
    # 4 side brackets / bay dividers with forward arms for the tear-off bar
    for idx, bx in enumerate((-0.80, -0.56, -0.32, -0.08)):
        box(f"DispenserBracket{idx}", (bx, 0.01, 1.375), (0.014, 0.18, 0.130), steel_dark, root, bevel=0.002)
        box(f"DispenserArm{idx}", (bx, 0.125, 1.335), (0.014, 0.07, 0.050), steel_dark, root, bevel=0.002)
    # Main steel axle rod + end caps
    tube("TagRod", [(-0.825, rod_y, rod_z), (-0.055, rod_y, rod_z)], 0.011, steel_shelf, root, sides=12)
    for idx, cx in enumerate((-0.825, -0.055)):
        cylinder(f"RodCap{idx}", (cx, rod_y, rod_z), 0.017, 0.012, steel_dark, root, sides=12, axis="X")
    # Front guide roller & angled metal tear-off cutter bar (positioned cleanly beneath the tag strip)
    tube("TearGuideRod", [(-0.805, guide_y, guide_z), (-0.075, guide_y, guide_z)], 0.007, steel_shelf, root, sides=10)
    box("TearCutterBar", (-0.44, 0.138, 1.345), (0.74, 0.014, 0.006), steel_dark, root, bevel=0.001, rotation=(-0.35, 0, 0))

    roll_specs = (
        (-0.68, 0.074, 0.088, tag_white, tag_red),
        (-0.44, 0.068, 0.088, tag_yellow, tag_ink),
        (-0.20, 0.078, 0.088, tag_white, tag_blue),
    )
    for i, (rx, r_outer, width, body_mat, accent_mat) in enumerate(roll_specs):
        cylinder(f"TagRoll{i}", (rx, rod_y, rod_z), r_outer, width, body_mat, root, sides=28, axis="X")
        cylinder(f"TagStripe{i}", (rx - 0.022, rod_y, rod_z), r_outer + 0.0008, 0.016, accent_mat, root, sides=28, axis="X")
        cylinder(f"TagCore{i}", (rx, rod_y, rod_z), 0.025, width + 0.008, tag_core, root, sides=16, axis="X")

        # Fed tag strip: tangent from top-front of roll to top of guide rod, then draped cleanly over cutter bar
        p0_y, p0_z = rod_y + r_outer * 0.42, rod_z + r_outer * 0.89
        p1_y, p1_z = guide_y, guide_z + 0.009
        dy1, dz1 = p1_y - p0_y, p1_z - p0_z
        len1 = math.hypot(dy1, dz1)
        ang1 = math.atan2(dz1, dy1)
        feed_y, feed_z = (p0_y + p1_y) * 0.5, (p0_z + p1_z) * 0.5
        n1y, n1z = -math.sin(ang1) * 0.0014, math.cos(ang1) * 0.0014
        box(f"TagFeed{i}", (rx, feed_y, feed_z),
            (width * 0.92, len1, 0.0025), body_mat, root, bevel=0.0005, rotation=(ang1, 0, 0))
        box(f"TagFeedStripe{i}", (rx - 0.022, feed_y + n1y, feed_z + n1z),
            (0.016, len1, 0.0012), accent_mat, root, bevel=0.0, rotation=(ang1, 0, 0))

        # Hanging printed tag tip above/over the cutter bar (no clipping, well inside shelf front y=0.26)
        p2_y, p2_z = 0.172, 1.324
        dy2, dz2 = p2_y - p1_y, p2_z - p1_z
        len2 = math.hypot(dy2, dz2)
        ang2 = math.atan2(dz2, dy2)
        tip_y, tip_z = (p1_y + p2_y) * 0.5, (p1_z + p2_z) * 0.5
        n2y, n2z = -math.sin(ang2) * 0.0014, math.cos(ang2) * 0.0014
        box(f"TagTip{i}", (rx, tip_y, tip_z),
            (width * 0.92, len2, 0.0025), body_mat, root, bevel=0.0005, rotation=(ang2, 0, 0))
        box(f"TagTipStripe{i}", (rx - 0.022, tip_y + n2y, tip_z + n2z),
            (0.016, len2, 0.0012), accent_mat, root, bevel=0.0, rotation=(ang2, 0, 0))
        # Printed barcode / label bars on the hanging tip
        for b_idx, t_off in enumerate((-0.008, 0.004, 0.014)):
            by = tip_y + math.cos(ang2) * t_off + n2y * 1.1
            bz = tip_z + math.sin(ang2) * t_off + n2z * 1.1
            bw = 0.036 if b_idx != 1 else 0.026
            box(f"TagBarcode{i}_{b_idx}", (rx + 0.012, by, bz),
                (bw, 0.005, 0.0012), tag_ink, root, bevel=0.0, rotation=(ang2, 0, 0))

    box("Tier3BlueBin", (0.28, 0.02, 1.42), (0.34, 0.34, 0.22), tote_blue, root, bevel=0.007)
    box("Tier3Box", (0.68, 0.0, 1.43), (0.34, 0.34, 0.24), cardboard, root, bevel=0.005, rotation=(0, 0, -0.06))

    # --- Tier 4 / Top (z=1.935): Boxes on left & center; RIGHT (+0.62) left open for PottedPlant! ---
    box("TopBoxA", (-0.62, 0.0, 2.09), (0.46, 0.38, 0.28), cardboard, root, bevel=0.006, rotation=(0, 0, 0.05))
    box("TopBoxB", (-0.12, -0.02, 2.07), (0.42, 0.34, 0.24), cardboard, root, bevel=0.006, rotation=(0, 0, -0.07))
    box("TopBoxC", (-0.60, 0.0, 2.31), (0.34, 0.30, 0.16), cardboard, root, bevel=0.005, rotation=(0, 0, -0.10))

    # --- Hanging Clipboard on front-right post (local x=+0.91, y=+0.28) ---
    cb_pos = (w * 0.48, d * 0.46 + 0.038, 1.12)
    box("Clipboard", cb_pos, (0.22, 0.012, 0.30), wood, root, bevel=0.003, rotation=(0.05, 0, 0))
    box("ClipPaper", (cb_pos[0], cb_pos[1] + 0.009, cb_pos[2] - 0.01), (0.18, 0.004, 0.24), paper, root, bevel=0.001, rotation=(0.05, 0, 0))
    box("ClipMetal", (cb_pos[0], cb_pos[1] + 0.013, cb_pos[2] + 0.12), (0.09, 0.014, 0.032), steel_dark, root, bevel=0.002)


build_asset(source, build_incoming_shelf_set)
