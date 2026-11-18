"""Bake the tileable cladding and steel PBR maps (albedo, normal, ORM) with NumPy.

Floor maps (hangar_concrete, hangar_lane_paint) are authored as Material Maker
graphs in build_floor_materials.py.
"""

from pathlib import Path
from struct import pack
from zlib import compress, crc32

import numpy as np

OUTPUT = Path(__file__).resolve().parent.parent


def smoothstep(low, high, value):
    t = np.clip((value - low) / (high - low), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def mix(base, overlay, amount):
    return base * (1.0 - amount) + overlay * amount


class Bake:
    """Tileable 2D fields plus the PNG writers used by every surface family."""

    def __init__(self, size):
        self.size = size
        axis = (np.arange(size, dtype=np.float32) + 0.5) / size
        self.u, self.v = np.meshgrid(axis, axis)

    def noise(self, columns, rows, seed):
        columns, rows = max(1, round(columns)), max(1, round(rows))
        grid = np.random.default_rng(seed).random((rows, columns), dtype=np.float32)
        x, y = self.u * columns, self.v * rows
        i, j = x.astype(np.int32), y.astype(np.int32)
        fx, fy = smoothstep(0, 1, x - i), smoothstep(0, 1, y - j)
        i_next, j_next = (i + 1) % columns, (j + 1) % rows
        top = grid[j, i] * (1 - fx) + grid[j, i_next] * fx
        bottom = grid[j_next, i] * (1 - fx) + grid[j_next, i_next] * fx
        return top * (1 - fy) + bottom * fy

    def fbm(self, columns, rows, seed, octaves=4, persistence=0.5, lacunarity=2.0):
        value = np.zeros_like(self.u)
        amplitude, weight = 1.0, 0.0
        columns_f, rows_f = float(columns), float(rows)
        for octave in range(octaves):
            value += amplitude * self.noise(columns_f, rows_f, seed + octave * 17)
            weight += amplitude
            amplitude *= persistence
            columns_f *= lacunarity
            rows_f *= lacunarity
        return value / weight

    def speckle(self, seed):
        return np.random.default_rng(seed).random(self.u.shape, dtype=np.float32)

    def voronoi(self, cells_x, cells_y, seed, randomness=0.9):
        """Return distance-to-centre and distance-to-border in cell units."""
        rng = np.random.default_rng(seed)
        points_x = 0.5 + (rng.random((cells_y, cells_x), dtype=np.float32) - 0.5) * randomness
        points_y = 0.5 + (rng.random((cells_y, cells_x), dtype=np.float32) - 0.5) * randomness
        x, y = self.u * cells_x, self.v * cells_y
        column, row = np.floor(x).astype(np.int32), np.floor(y).astype(np.int32)
        nearest = np.full(x.shape, 8.0, np.float32)
        second = np.full(x.shape, 8.0, np.float32)
        for offset_y in (-1, 0, 1):
            for offset_x in (-1, 0, 1):
                cell_x, cell_y = column + offset_x, row + offset_y
                wrapped_x, wrapped_y = cell_x % cells_x, cell_y % cells_y
                dx = cell_x + points_x[wrapped_y, wrapped_x] - x
                dy = cell_y + points_y[wrapped_y, wrapped_x] - y
                distance = np.sqrt(dx * dx + dy * dy)
                second = np.minimum(second, np.maximum(nearest, distance))
                nearest = np.minimum(nearest, distance)
        return nearest, second - nearest

    def drag_marks(self, seed, count, length, width, angle, spread):
        """Tapered broken strokes that wrap across the texture borders."""
        rng = np.random.default_rng(seed)
        damage = np.zeros_like(self.u)
        breakup = self.noise(77, 90, seed + 2)
        for _ in range(count):
            x, y = rng.random(2)
            direction = angle + rng.uniform(-spread, spread)
            extent = length * rng.uniform(0.36, 1.0)
            radius = width * rng.uniform(0.4, 1.0)
            curvature = rng.uniform(-3, 3)
            dx = (self.u - x + 0.5) % 1.0 - 0.5
            dy = (self.v - y + 0.5) % 1.0 - 0.5
            along = np.cos(direction) * dx + np.sin(direction) * dy
            across = np.cos(direction) * dy - np.sin(direction) * dx
            taper = 1 - smoothstep(0.13, 1, np.abs(along / extent))
            profile = 1 - smoothstep(0, radius, np.abs(across + curvature * along**2))
            damage = np.maximum(damage, profile * taper * rng.uniform(0.35, 1))
        return damage * smoothstep(0.08, 0.62, breakup)

    def dilate(self, mask, radius):
        result = mask.copy()
        for dy in range(-radius, radius + 1):
            for dx in range(-radius, radius + 1):
                if dx * dx + dy * dy <= radius * radius:
                    shifted = np.roll(np.roll(mask, dy, axis=0), dx, axis=1)
                    result = np.maximum(result, shifted)
        return result

    def write_png(self, name, pixels):
        channels = 0 if pixels.ndim == 2 else 2
        quantized = np.rint(np.clip(pixels, 0, 1) * 255).astype(np.uint8)
        scanlines = b"".join(b"\x00" + row.tobytes() for row in quantized)

        def chunk(tag, data):
            return pack(">I", len(data)) + tag + data + pack(">I", crc32(tag + data))

        header = pack(">IIBBBBB", self.size, self.size, 8, channels, 0, 0, 0)
        png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
        png += chunk(b"IDAT", compress(scanlines, level=9)) + chunk(b"IEND", b"")
        (OUTPUT / f"{name}.png").write_bytes(png)
        print("wrote", name)

    def save(self, name, albedo, height, roughness, metallic, ao, normal_strength):
        self.write_png(f"{name}_albedo", albedo)
        orm = np.stack((ao, roughness, metallic), axis=-1)
        self.write_png(f"{name}_orm", orm)
        # PNG rows run down, while the positive green axis of a Godot normal map runs up.
        right = normal_strength * (np.roll(height, 1, axis=1) - np.roll(height, -1, axis=1))
        up = normal_strength * (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0))
        reciprocal_length = 1 / np.sqrt(right**2 + up**2 + 1)
        normal = np.stack((right, up, np.ones_like(height)), axis=-1) * reciprocal_length[..., None]
        self.write_png(f"{name}_normal", normal * 0.5 + 0.5)


def cladding():
    b = Bake(1024)
    fade = b.fbm(6, 7, 101, 4, 0.55)
    mottle = b.fbm(19, 17, 102, 4, 0.5)
    peel = b.fbm(157, 163, 103, 2, 0.5)
    micro = b.speckle(104)
    vertical = b.noise(190, 5, 105)
    vertical_soft = b.noise(64, 3, 106)
    streaks = smoothstep(0.62, 0.85, vertical * 0.65 + vertical_soft * 0.35)
    rust_base = smoothstep(0.64, 0.82, b.fbm(7, 8, 107, 4, 0.55))
    rust_runs = smoothstep(0.62, 0.82, vertical) * smoothstep(0.45, 0.72, b.fbm(4, 5, 108, 3, 0.5))
    rust = np.clip(rust_base * 0.45 + rust_runs * 0.5, 0, 1)
    scratches = b.drag_marks(109, 22, 0.16, 0.0032, 0.1, 1.4)
    flake = smoothstep(0.74, 0.88, b.fbm(83, 79, 110, 2, 0.5))
    wear_zone = smoothstep(0.5, 0.8, b.fbm(4, 4, 111, 3, 0.55) + 0.3 * vertical_soft)
    chips = smoothstep(0.64, 1.02, np.clip(flake * wear_zone * 1.5, 0, 1)
                       + scratches * smoothstep(0.3, 0.7, b.fbm(5, 6, 112, 3, 0.5)))
    rust_rim = np.clip(b.dilate(chips, 1) - chips, 0, 1)

    paint = np.stack((0.585, 0.555, 0.5), axis=-1) * (0.9 + 0.16 * (fade - 0.5))[..., None]
    paint *= (0.92 + 0.08 * (mottle - 0.5))[..., None]
    paint *= (1 - 0.18 * streaks)[..., None]
    metal = (0.46 + 0.1 * (mottle - 0.5))[..., None] * np.ones(3, np.float32)
    rust_color = np.array([0.34, 0.235, 0.16], np.float32) * (0.85 + 0.3 * mottle)[..., None]
    rim_color = np.array([0.31, 0.22, 0.155], np.float32) * np.ones(3, np.float32)
    albedo = mix(paint, rust_color, (0.55 * rust)[..., None])
    albedo = mix(albedo, rim_color, (0.28 * rust_rim)[..., None])
    albedo = mix(albedo, metal, chips[..., None])

    roughness = 0.6 + 0.1 * (fade - 0.5) + 0.06 * streaks
    roughness = mix(roughness, 0.84, rust)
    roughness = mix(roughness, 0.42, chips)
    metallic = 0.03 + 0.5 * chips + 0.05 * rust
    height = 0.05 * (peel - 0.5) + 0.09 * (mottle - 0.5) + 0.03 * (micro - 0.5)
    height -= 0.18 * chips + 0.05 * scratches + 0.02 * streaks
    ao = 1 - 0.16 * chips - 0.07 * rust_rim - 0.06 * streaks
    b.save("hangar_cladding", albedo, height, np.clip(roughness, 0.3, 0.95),
           np.clip(metallic, 0, 1), np.clip(ao, 0.4, 1), 1.7)


def steel():
    b = Bake(1024)
    fade = b.fbm(5, 6, 301, 4, 0.55)
    mottle = b.fbm(17, 19, 302, 4, 0.5)
    peel = b.fbm(161, 149, 303, 2, 0.5)
    micro = b.speckle(304)
    vertical = b.noise(180, 4, 305)
    streaks = smoothstep(0.65, 0.86, vertical)
    scratches = b.drag_marks(306, 30, 0.12, 0.0026, 0.0, 1.5)
    flake = smoothstep(0.73, 0.86, b.fbm(71, 79, 307, 2, 0.5))
    wear_zone = smoothstep(0.4, 0.75, b.fbm(4, 4, 308, 3, 0.55))
    chips = smoothstep(0.55, 0.95, flake * wear_zone * 1.6 + scratches * 0.8)
    rust_rim = np.clip(b.dilate(chips, 2) - chips, 0, 1)

    brightness = 0.78 + 0.05 * (fade - 0.5) + 0.06 * (mottle - 0.5)
    brightness += 0.02 * (micro - 0.5) - 0.055 * streaks - 0.02 * scratches
    albedo = np.repeat(brightness[..., None], 3, axis=-1)
    albedo = mix(albedo, np.array([0.34, 0.23, 0.15], np.float32), (0.35 * rust_rim)[..., None])
    albedo = mix(albedo, np.array([0.56, 0.57, 0.58], np.float32), chips[..., None])

    roughness = 0.56 + 0.08 * (fade - 0.5) + 0.04 * streaks
    roughness = mix(roughness, 0.84, rust_rim)
    roughness = mix(roughness, 0.3, chips)
    metallic = 0.04 * (1 - chips) + 0.85 * chips + 0.12 * rust_rim
    height = 0.05 * (peel - 0.5) + 0.04 * (mottle - 0.5) - 0.16 * chips
    height -= 0.04 * scratches + 0.015 * streaks
    ao = 1 - 0.3 * chips - 0.12 * rust_rim
    b.save("hangar_steel", albedo, height, np.clip(roughness, 0.25, 0.95),
           np.clip(metallic, 0, 1), np.clip(ao, 0.4, 1), 1.8)


if __name__ == "__main__":
    # Floor maps are authored as Material Maker graphs (build_floor_materials.py);
    # this baker only owns the cladding and steel maps.
    cladding()
    steel()
