"""Bake the tileable baggage maps with Python and NumPy (also bundled with Blender)."""

from pathlib import Path
from struct import pack
from zlib import compress, crc32

import numpy as np


SIZE = 1024
OUTPUT = Path(__file__).resolve().parent.parent
AXIS = (np.arange(SIZE, dtype=np.float32) + 0.5) / SIZE
U, V = np.meshgrid(AXIS, AXIS)


def smoothstep(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def noise(columns, rows, seed):
    """Repeat a grid of random values, smoothing between adjacent cells."""
    grid = np.random.default_rng(seed).random((rows, columns), dtype=np.float32)
    x, y = U * columns, V * rows
    i, j = x.astype(np.int32), y.astype(np.int32)
    fx, fy = smoothstep(0, 1, x - i), smoothstep(0, 1, y - j)
    i_next, j_next = (i + 1) % columns, (j + 1) % rows
    top = grid[j, i] * (1 - fx) + grid[j, i_next] * fx
    bottom = grid[j_next, i] * (1 - fx) + grid[j_next, i_next] * fx
    return top * (1 - fy) + bottom * fy


def cell_edges(cells, seed):
    """Use the two closest jittered points to shape the creases in the grain."""
    rng = np.random.default_rng(seed)
    points = rng.uniform(0.14, 0.86, (2, cells, cells)).astype(np.float32)
    x = U * cells + 0.48 * (noise(26, 23, seed + 1) - 0.5)
    y = V * cells + 0.48 * (noise(22, 27, seed + 2) - 0.5)
    column = np.floor(x).astype(np.int32)
    row = np.floor(y).astype(np.int32)
    closest = np.full_like(U, np.inf)
    second = np.full_like(U, np.inf)
    for offset_y in (-1, 0, 1):
        for offset_x in (-1, 0, 1):
            i, j = column + offset_x, row + offset_y
            dx = i + points[0, j % cells, i % cells] - x
            dy = j + points[1, j % cells, i % cells] - y
            distance = dx * dx + dy * dy
            second = np.minimum(second, np.maximum(closest, distance))
            closest = np.minimum(closest, distance)
    return np.sqrt(second) - np.sqrt(closest)


def drag_marks(seed, count, length, width, angle, spread):
    """Draw tapered, broken strokes that wrap across the texture borders."""
    rng = np.random.default_rng(seed)
    damage = np.zeros_like(U)
    breakup = noise(77, 90, seed + 1)
    for _ in range(count):
        x, y = rng.random(2)
        direction = angle + rng.uniform(-spread, spread)
        extent = length * rng.uniform(0.36, 1)
        radius = width * rng.uniform(0.4, 1)
        curvature = rng.uniform(-3, 3)
        dx = (U - x + 0.5) % 1.0 - 0.5
        dy = (V - y + 0.5) % 1.0 - 0.5
        along = np.cos(direction) * dx + np.sin(direction) * dy
        across = np.cos(direction) * dy - np.sin(direction) * dx
        taper = 1 - smoothstep(0.13, 1, np.abs(along / extent))
        profile = 1 - smoothstep(0, radius, np.abs(across + curvature * along**2))
        damage = np.maximum(damage, profile * taper * rng.uniform(0.35, 1))
    return damage * smoothstep(0.08, 0.62, breakup)


def write_png(name, pixels):
    channels = 0 if pixels.ndim == 2 else 2
    quantized = np.rint(np.clip(pixels, 0, 1) * 255).astype(np.uint8)
    scanlines = b"".join(b"\x00" + row.tobytes() for row in quantized)

    def chunk(tag, data):
        return pack(">I", len(data)) + tag + data + pack(">I", crc32(tag + data))

    header = pack(">IIBBBBB", SIZE, SIZE, 8, channels, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
    png += chunk(b"IDAT", compress(scanlines, level=9)) + chunk(b"IEND", b"")
    (OUTPUT / f"{name}.png").write_bytes(png)


def write_normal(name, height):
    # PNG rows run down, while the positive green axis of a Godot normal map runs up.
    right = 2.4 * (np.roll(height, 1, axis=1) - np.roll(height, -1, axis=1))
    up = 2.4 * (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0))
    reciprocal_length = 1 / np.sqrt(right**2 + up**2 + 1)
    normal = np.stack((right, up, np.ones_like(U)), axis=-1) * reciprocal_length[..., None]
    write_png(f"{name}_normal", normal * 0.5 + 0.5)


def write_surface(name, albedo, roughness, height):
    write_png(f"{name}_albedo", albedo)
    write_png(f"{name}_roughness", roughness)
    write_normal(name, height)


def weave(columns, rows, seed):
    """Alternate which yarn crosses on top and add irregular slubs to the crowns."""
    x = U * columns + 0.24 * (noise(19, 21, seed) - 0.5)
    y = V * rows + 0.24 * (noise(23, 17, seed + 1) - 0.5)
    warp = (0.5 - 0.5 * np.cos(2 * np.pi * x)) ** 0.62
    weft = (0.5 - 0.5 * np.cos(2 * np.pi * y)) ** 0.62
    over = (np.floor(x) + np.floor(y)) % 2 == 0
    crown = np.where(over, np.maximum(warp, 0.54 * weft), np.maximum(weft, 0.54 * warp))
    slubs = np.where(over, noise(156, 18, seed + 2), noise(21, 158, seed + 3))
    return crown * (0.87 + 0.18 * slubs)


def canvas():
    yarn = weave(104, 88, 14)
    flecks = noise(221, 172, 28)
    fade = noise(5, 7, 29) * 0.65 + noise(17, 23, 30) * 0.35
    rub = smoothstep(0.59, 0.88, noise(8, 12, 31)) * noise(23, 34, 32)
    albedo = 0.79 + 0.13 * yarn + 0.06 * fade + 0.085 * rub + 0.035 * flecks
    roughness = 0.91 - 0.095 * yarn + 0.05 * flecks + 0.05 * rub
    write_surface("canvas", albedo, roughness, 0.27 * yarn + 0.044 * flecks)


def ripstop():
    yarn = weave(124, 124, 44)
    # Thicker reinforcement yarns with an alternating crown at grid intersections.
    warp = (0.5 + 0.5 * np.cos(2 * np.pi * U * 24)) ** 13
    weft = (0.5 + 0.5 * np.cos(2 * np.pi * V * 24)) ** 13
    grid = np.maximum(warp, weft) - warp * weft * 0.18 * (1 - yarn)
    fade = 0.65 * noise(6, 5, 50) + 0.35 * noise(22, 15, 51)
    fibers = noise(173, 141, 52)
    albedo = 0.78 + 0.075 * yarn + 0.17 * grid + 0.105 * fade + 0.025 * fibers
    roughness = 0.86 - 0.13 * grid - 0.05 * yarn + 0.06 * fibers
    write_surface("ripstop", albedo, roughness, 0.17 * yarn + 0.21 * grid + 0.028 * fibers)


def leather():
    folds = cell_edges(58, 61)
    grain = smoothstep(0, 0.23, folds)
    pores = smoothstep(0.68, 0.94, noise(166, 194, 65))
    cloudy = 0.65 * noise(5, 6, 66) + 0.35 * noise(17, 19, 67)
    polish = smoothstep(0.35, 0.72, cloudy)
    scars = drag_marks(69, 13, 0.078, 0.0042, 0.4, 1.9)
    albedo = 0.72 + 0.115 * cloudy + 0.093 * grain + 0.068 * polish + 0.16 * scars - 0.06 * pores
    roughness = 0.78 - 0.17 * polish + 0.05 * (1 - grain) + 0.14 * scars
    height = 0.29 * grain + 0.09 * cloudy - 0.093 * pores - 0.13 * scars
    write_surface("leather", albedo, roughness, height)


def molded_polymer():
    stipple = smoothstep(0.17, 0.82, noise(187, 176, 81))
    molding = noise(12, 40, 82)
    dust = smoothstep(0.56, 0.84, noise(8, 10, 83)) * noise(42, 51, 84)
    scuff = drag_marks(86, 18, 0.138, 0.013, -0.61, 0.62)
    scratch = drag_marks(90, 30, 0.097, 0.0031, -0.68, 0.60)
    albedo = 0.84 + 0.052 * stipple + 0.042 * molding - 0.06 * dust
    albedo += 0.135 * scuff + 0.11 * scratch
    roughness = 0.36 + 0.13 * stipple + 0.045 * molding + 0.22 * scuff + 0.23 * scratch
    height = 0.13 * stipple + 0.045 * molding - 0.105 * scratch
    write_surface("polymer", albedo, roughness, height)


def painted_aluminum():
    enamel = noise(115, 127, 101)
    fade = 0.65 * noise(7, 9, 102) + 0.35 * noise(27, 26, 103)
    rub = drag_marks(104, 22, 0.137, 0.015, -0.32, 1.4)
    scratch = drag_marks(106, 32, 0.12, 0.0044, -0.37, 1.05)
    flecks = smoothstep(0.73, 0.96, noise(108, 96, 108))
    chip = smoothstep(0.22, 0.48, scratch + flecks * rub * 1.1)
    primer = smoothstep(0.12, 0.38, scratch + flecks * rub * 1.1) * (1 - chip)
    brightness = 0.88 + 0.10 * fade + 0.033 * enamel + 0.075 * rub
    bare_alloy = (0.47 + 0.17 * noise(6, 167, 110))[..., None]
    palettes = {
        "orange": (0.72, 0.465, 0.31),
        "charcoal": (0.254902, 0.282353, 0.313725),
        "teal": (0.345098, 0.478431, 0.490196),
    }
    for name, color in palettes.items():
        paint = brightness[..., None] * np.asarray(color)
        paint = paint * (1 - 0.38 * primer[..., None]) + 0.54 * 0.38 * primer[..., None]
        albedo = paint * (1 - chip[..., None]) + bare_alloy * chip[..., None]
        write_png(f"painted_metal_{name}_albedo", albedo)

    roughness = 0.40 + 0.10 * enamel + 0.043 * fade + 0.19 * rub - 0.14 * chip
    metalness = 0.13 + 0.81 * chip
    write_png("painted_metal_surface", np.stack((np.zeros_like(U), roughness, metalness), -1))
    write_normal("painted_metal", 0.095 * enamel - 0.18 * chip - 0.042 * scratch)


def brushed_aluminum():
    brush = 0.64 * noise(8, 153, 119) + 0.36 * noise(24, 204, 120)
    tarnish = noise(6, 8, 121)
    scratches = drag_marks(122, 26, 0.14, 0.0037, 0.15, 0.75)
    albedo = 0.79 + 0.14 * brush + 0.07 * tarnish + 0.1 * scratches
    roughness = 0.34 + 0.16 * brush + 0.11 * tarnish + 0.12 * scratches
    write_surface("brushed_metal", albedo, roughness, 0.15 * brush - 0.12 * scratches)


if __name__ == "__main__":
    canvas()
    ripstop()
    leather()
    molded_polymer()
    painted_aluminum()
    brushed_aluminum()
