"""Textura de arena propia para gg_india (512 px, se repite sin costuras).

Ruido suave en varias escalas, huellas y piedritas, todo con envoltura
para que los bordes calcen. Uso: python3 tools/art/make_sand.py
"""
import numpy as np
from PIL import Image, ImageFilter

N = 512
rng = np.random.default_rng(1947)


def tile_noise(cells: int) -> np.ndarray:
    """Ruido de valores con interpolación suave que se repite en N px."""
    grid = rng.random((cells, cells))
    x = np.arange(N) * cells / N
    i0 = np.floor(x).astype(int)
    t = x - i0
    t = t * t * (3 - 2 * t)
    i1 = (i0 + 1) % cells
    a = grid[i0][:, i0] * (1 - t)[None, :] + grid[i0][:, i1] * t[None, :]
    b = grid[i1][:, i0] * (1 - t)[None, :] + grid[i1][:, i1] * t[None, :]
    return a * (1 - t)[:, None] + b * t[:, None]


n = sum(tile_noise(c) * w for c, w in [(4, 0.45), (12, 0.3), (40, 0.15), (128, 0.1)])
grain = rng.random((N, N)) * 0.12
v = (n - n.min()) / (n.max() - n.min()) * 0.75 + grain

base = np.array([196, 142, 88], dtype=float)
dark = np.array([150, 100, 58], dtype=float)
img = dark[None, None, :] + (base - dark)[None, None, :] * v[:, :, None]

# Piedritas: puntos oscuros y claros con envoltura.
for _ in range(260):
    cx, cy = rng.integers(0, N, 2)
    r = rng.uniform(1.0, 3.2)
    shade = rng.uniform(0.55, 1.18)
    for dy in range(-4, 5):
        for dx in range(-4, 5):
            if dx * dx + dy * dy <= r * r:
                y, x = (cy + dy) % N, (cx + dx) % N
                img[y, x] *= shade

out = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))
out = out.filter(ImageFilter.GaussianBlur(0.6))
out.save("assets/textures/world/own/arena.jpg", quality=90)
print("assets/textures/world/own/arena.jpg")
