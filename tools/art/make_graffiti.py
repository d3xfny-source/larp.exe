#!/usr/bin/env python3
"""Genera los grafitis de gg_azotea: texto y dibujos con estilo de spray,
bordes con niebla de pintura y tinta chorreando.

Uso (desde la carpeta del proyecto):
    python3 tools/art/make_graffiti.py

Escribe PNG con transparencia en assets/textures/decals/graffiti/.
Todo es propio (dibujado por código con las fuentes del juego), salvo el
grafiti del logo de Godot, que es una versión en spray del logo oficial
(Andrea Calabró, CC BY 4.0).
"""
from __future__ import annotations

import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures" / "decals" / "graffiti"
FONTS = ROOT / "assets" / "fonts"
TAG = str(FONTS / "oswald" / "Oswald-Bold.ttf")
SCRAWL = str(FONTS / "special_elite" / "SpecialElite-Regular.ttf")


# --- Spray -----------------------------------------------------------------------

def _blur(a: np.ndarray, r: float) -> np.ndarray:
    img = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    return np.asarray(img.filter(ImageFilter.GaussianBlur(r)), dtype=np.float32) / 255.0


def _drips(mask: np.ndarray, rng: random.Random, amount: float, max_len: int) -> np.ndarray:
    """Chorreados que bajan desde el borde inferior de la pintura."""
    h, w = mask.shape
    out = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(out)
    solid = mask > 0.5
    below = np.zeros_like(solid)
    below[:-1] = solid[1:]
    edge = solid & ~below
    ys, xs = np.nonzero(edge)
    if len(xs) == 0:
        return np.zeros_like(mask)
    count = int(len(xs) * amount / 40) + 1
    for _ in range(count):
        i = rng.randrange(len(xs))
        x, y = int(xs[i]), int(ys[i])
        length = rng.randint(max_len // 6, max_len)
        width = rng.randint(2, 5)
        d.line([(x, y), (x, min(h - 1, y + length))], fill=255, width=width)
        r = width * 0.9
        d.ellipse([x - r, y + length - r, x + r, y + length + r * 1.3], fill=255)
    return np.asarray(out, dtype=np.float32) / 255.0


def spray(mask_img: Image.Image, color: tuple[int, int, int], seed: int, outline: tuple[int, int, int] | None = None,
          drip_amount: float = 1.0, drip_len: int = 90, overspray: float = 0.35) -> Image.Image:
    """Convierte una máscara (L, blanco = pintura) en pintura de spray RGBA."""
    rng = random.Random(seed)
    np_rng = np.random.default_rng(seed)
    mask = np.asarray(mask_img, dtype=np.float32) / 255.0
    h, w = mask.shape
    layers: list[tuple[np.ndarray, tuple[int, int, int]]] = []
    if outline is not None:
        thick = np.asarray(mask_img.filter(ImageFilter.MaxFilter(13)), dtype=np.float32) / 255.0
        thick = np.clip(_blur(thick, 1.6) * 1.4, 0, 1)
        thick = np.maximum(thick, _drips(thick, rng, drip_amount * 0.5, drip_len))
        layers.append((thick, outline))
    core = np.clip(_blur(mask, 1.4) * 1.3, 0, 1)
    core = np.maximum(core, _drips(mask, rng, drip_amount, drip_len))
    layers.append((core, color))

    rgb = np.zeros((h, w, 3), dtype=np.float32)
    alpha = np.zeros((h, w), dtype=np.float32)
    for a, c in layers:
        mist = _blur(a, 7) * np_rng.random((h, w)).astype(np.float32) ** 3 * overspray * 2.2
        a = np.clip(np.maximum(a, mist), 0, 1)
        # Pintura despareja.
        a *= 0.82 + 0.18 * _blur(np_rng.random((h, w)).astype(np.float32), 3)
        col = np.array(c, dtype=np.float32) / 255.0
        rgb = rgb * (1 - a[..., None]) + col * a[..., None]
        alpha = alpha + a * (1 - alpha)
    out = np.dstack([rgb, alpha])
    return Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA")


# --- Texto -------------------------------------------------------------------------

def text_mask(lines: list[str], font_path: str, size: int, width: int, seed: int, wobble: float = 3.0,
              line_gap: float = 1.05) -> Image.Image:
    """Texto a mano alzada: cada letra un poco girada y movida."""
    rng = random.Random(seed)
    font = ImageFont.truetype(font_path, size)
    line_h = int(size * line_gap)
    height = line_h * len(lines) + size
    img = Image.new("L", (width, height), 0)
    y = size // 4
    for line in lines:
        total = sum(font.getlength(ch) for ch in line)
        scale = min(1.0, (width - size * 0.6) / max(total, 1))
        f = ImageFont.truetype(font_path, max(10, int(size * scale)))
        total = sum(f.getlength(ch) for ch in line)
        x = (width - total) / 2
        for ch in line:
            cw = f.getlength(ch)
            if ch.strip():
                g = Image.new("L", (int(cw + f.size), int(f.size * 1.6)), 0)
                ImageDraw.Draw(g).text((f.size * 0.5, f.size * 0.2), ch, font=f, fill=255)
                g = g.rotate(rng.uniform(-wobble, wobble) * 2, resample=Image.BICUBIC)
                img.paste(255, (int(x - f.size * 0.5), int(y + rng.uniform(-wobble, wobble) * 2)), g)
            x += cw
        y += int(f.size * line_gap)
    return img.crop(img.getbbox() or (0, 0, width, height)).copy()


def pad(mask: Image.Image, margin: int = 30, bottom: int = 110) -> Image.Image:
    w, h = mask.size
    out = Image.new("L", (w + margin * 2, h + margin + bottom), 0)
    out.paste(mask, (margin, margin))
    return out


def tag(name: str, lines: list[str], color, seed: int, font: str = TAG, size: int = 120, width: int = 1024,
        outline=None, drip_len: int = 90, wobble: float = 3.0) -> None:
    mask = pad(text_mask(lines, font, size, width, seed, wobble))
    save(name, spray(mask, color, seed, outline=outline, drip_len=drip_len))


def save(name: str, img: Image.Image) -> None:
    # Ancho máximo 1024 y lados múltiplos de 4 (compresión en la GPU).
    if img.width > 1024:
        img = img.resize((1024, int(img.height * 1024 / img.width)), Image.LANCZOS)
    w, h = (img.width + 3) // 4 * 4, (img.height + 3) // 4 * 4
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    canvas.paste(img, (0, 0))
    canvas.save(OUT / f"{name}.png", optimize=True)
    print(f"{name}.png  {w}x{h}")


# --- Dibujos -----------------------------------------------------------------------

def godot_logo(seed: int) -> None:
    """Versión en spray del logo oficial de Godot (CC BY 4.0, Andrea Calabró)."""
    s = 4
    W = H = 256 * s
    blue = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(blue)
    # Cabeza, orejas y mandíbula.
    d.rounded_rectangle([40 * s, 70 * s, 216 * s, 210 * s], radius=40 * s, fill=255)
    for ex in (60, 196):
        d.ellipse([(ex - 26) * s, 40 * s, (ex + 26) * s, 92 * s], fill=255)
    d.rounded_rectangle([110 * s, 38 * s, 146 * s, 80 * s], radius=10 * s, fill=255)
    d.rectangle([24 * s, 150 * s, 232 * s, 200 * s], fill=255)
    # Boca (hueco) y dientes.
    d.rectangle([62 * s, 178 * s, 194 * s, 196 * s], fill=0)
    for tx in (100, 128, 156):
        d.rectangle([(tx - 4) * s, 176 * s, (tx + 4) * s, 198 * s], fill=255)
    eyes = Image.new("L", (W, H), 0)
    e = ImageDraw.Draw(eyes)
    pupils = Image.new("L", (W, H), 0)
    pd = ImageDraw.Draw(pupils)
    for ex in (88, 168):
        e.ellipse([(ex - 30) * s, 104 * s, (ex + 30) * s, 164 * s], fill=255)
        pd.ellipse([(ex - 14) * s, 120 * s, (ex + 14) * s, 148 * s], fill=255)
    blue_s = spray(pad(blue.resize((256 * 2, 256 * 2)), 20, 120), (71, 140, 191), seed, outline=(240, 240, 240))
    eyes_s = spray(pad(eyes.resize((512, 512)), 20, 120), (245, 245, 245), seed + 1, drip_amount=0.3)
    pup_s = spray(pad(pupils.resize((512, 512)), 20, 120), (60, 60, 70), seed + 2, drip_amount=0.3)
    out = blue_s.copy()
    out.alpha_composite(eyes_s)
    out.alpha_composite(pup_s)
    save("godot_logo", out)


def larp_logo(seed: int) -> None:
    """Estarcido del logo de LARP.EXE (L + .EXE)."""
    top = text_mask(["LARP"], SCRAWL, 200, 900, seed, 1.0)
    low = text_mask([".EXE"], SCRAWL, 120, 600, seed + 1, 1.0)
    m1 = Image.new("L", (top.width + 60, top.height + low.height + 140), 0)
    m1.paste(top, (30, 30))
    m2 = Image.new("L", m1.size, 0)
    m2.paste(low, (m1.width - low.width - 30, top.height + 40))
    a = spray(m1, (232, 226, 212), seed, outline=(20, 20, 22), drip_len=60)
    b = spray(m2, (242, 51, 51), seed + 1, drip_len=60)
    a.alpha_composite(b)
    save("larp_logo", a)


def claude_code(seed: int) -> None:
    """Grafiti propio "de Claude Code" (no es el logo oficial): un estallido
    naranja de ocho puntas con "</>" y "claude code" escrito a mano."""
    W, H = 900, 760
    burst = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(burst)
    cx, cy, r1, r2 = 450, 300, 250, 110
    pts = []
    for i in range(16):
        a = math.pi * 2 * i / 16 - math.pi / 2
        r = r1 if i % 2 == 0 else r2
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    d.polygon(pts, fill=255)
    code = Image.new("L", (W, H), 0)
    ImageDraw.Draw(code).text((cx, cy), "</>", font=ImageFont.truetype(TAG, 150), fill=255, anchor="mm")
    words = Image.new("L", (W, H), 0)
    words.paste(text_mask(["claude code"], SCRAWL, 110, 860, seed, 2.5), (20, 560))
    out = spray(pad(burst, 20, 60), (217, 119, 87), seed, outline=(30, 24, 22))
    out.alpha_composite(spray(pad(code, 20, 60), (250, 240, 228), seed + 1, drip_amount=0.4))
    out.alpha_composite(spray(pad(words, 20, 60), (250, 240, 228), seed + 2, outline=(30, 24, 22)))
    save("claude_code", out)


def devil(seed: int) -> None:
    """Diablito rojo propio con tridente y la frase de Connie."""
    W, H = 1000, 1100
    body = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(body)
    d.ellipse([330, 120, 670, 440], fill=255)                         # cabeza
    d.polygon([(370, 170), (330, 40), (440, 140)], fill=255)          # cuernos
    d.polygon([(630, 170), (670, 40), (560, 140)], fill=255)
    d.ellipse([380, 400, 620, 700], fill=255)                          # cuerpo
    d.line([(400, 470), (260, 560)], fill=255, width=40)               # brazos
    d.line([(600, 470), (720, 400)], fill=255, width=40)
    d.line([(450, 680), (420, 820)], fill=255, width=44)               # piernas
    d.line([(550, 680), (580, 820)], fill=255, width=44)
    d.line([(500, 650), (300, 760), (200, 700)], fill=255, width=16)   # cola
    d.polygon([(200, 700), (160, 640), (150, 730)], fill=255)
    trident = Image.new("L", (W, H), 0)
    t = ImageDraw.Draw(trident)
    t.line([(740, 120), (740, 760)], fill=255, width=16)
    t.line([(690, 130), (790, 130)], fill=255, width=14)
    for x in (690, 740, 790):
        t.polygon([(x - 16, 140), (x, 60), (x + 16, 140)], fill=255)
    face = Image.new("L", (W, H), 0)
    f = ImageDraw.Draw(face)
    f.ellipse([410, 230, 480, 300], fill=255)
    f.ellipse([520, 230, 590, 300], fill=255)
    f.line([(400, 215), (480, 245)], fill=255, width=12)               # cejas enojadas
    f.line([(600, 215), (520, 245)], fill=255, width=12)
    f.arc([440, 330, 560, 400], 200, 340, fill=255, width=10)
    diaper = Image.new("L", (W, H), 0)
    ImageDraw.Draw(diaper).rounded_rectangle([395, 600, 605, 690], radius=30, fill=255)
    words = Image.new("L", (W, H), 0)
    words.paste(text_mask(["del infierno que tú", "hablas, soy el satanass"], TAG, 80, 960, seed, 2.0), (20, 880))
    out = spray(pad(body, 20, 80), (200, 30, 30), seed, outline=(20, 10, 10))
    out.alpha_composite(spray(pad(trident, 20, 80), (200, 30, 30), seed + 1, outline=(20, 10, 10), drip_amount=0.4))
    out.alpha_composite(spray(pad(diaper, 20, 80), (245, 240, 230), seed + 2, drip_amount=0.3))
    out.alpha_composite(spray(pad(face, 20, 80), (25, 15, 15), seed + 3, drip_amount=0.2))
    out.alpha_composite(spray(pad(words, 20, 80), (40, 40, 40), seed + 4, outline=(235, 230, 220)))
    save("satanass", out)


def dino(seed: int) -> None:
    """Dinosaurio sentado en un inodoro, con un volcán atrás (dibujo propio)."""
    W, H = 1100, 900
    volcano = Image.new("L", (W, H), 0)
    v = ImageDraw.Draw(volcano)
    v.polygon([(80, 760), (300, 260), (380, 260), (620, 760)], fill=255)
    lava = Image.new("L", (W, H), 0)
    lv = ImageDraw.Draw(lava)
    lv.polygon([(300, 260), (380, 260), (350, 380), (330, 300)], fill=255)
    for i in range(7):
        x = 340 + random.Random(seed + i).randint(-70, 70)
        lv.ellipse([x - 40, 120 - i * 14, x + 40, 200 - i * 14], fill=255)
    toilet = Image.new("L", (W, H), 0)
    t = ImageDraw.Draw(toilet)
    t.rounded_rectangle([900, 420, 1000, 640], radius=14, fill=255)    # tanque
    t.ellipse([640, 580, 960, 660], fill=255)                           # asiento
    t.polygon([(700, 640), (900, 640), (860, 820), (740, 820)], fill=255)
    dino_m = Image.new("L", (W, H), 0)
    dn = ImageDraw.Draw(dino_m)
    dn.ellipse([680, 380, 900, 620], fill=255)                          # cuerpo
    dn.polygon([(760, 420), (700, 230), (780, 210), (840, 420)], fill=255)  # cuello
    dn.ellipse([640, 150, 820, 270], fill=255)                          # cabeza
    dn.polygon([(560, 200), (660, 180), (660, 250), (580, 250)], fill=255)  # hocico
    dn.line([(720, 460), (660, 520)], fill=255, width=22)               # bracitos
    dn.line([(700, 600), (650, 800)], fill=255, width=60)               # piernas
    dn.line([(860, 600), (880, 800)], fill=255, width=60)
    dn.polygon([(880, 560), (1060, 760), (1000, 780), (860, 620)], fill=255)  # cola
    eye = Image.new("L", (W, H), 0)
    ImageDraw.Draw(eye).ellipse([690, 185, 715, 210], fill=255)
    out = spray(pad(volcano, 20, 60), (70, 60, 55), seed, outline=(20, 20, 20), drip_amount=0.5)
    out.alpha_composite(spray(pad(lava, 20, 60), (240, 110, 30), seed + 1, drip_len=140))
    out.alpha_composite(spray(pad(toilet, 20, 60), (240, 240, 235), seed + 2, outline=(30, 30, 30), drip_amount=0.4))
    out.alpha_composite(spray(pad(dino_m, 20, 60), (95, 110, 90), seed + 3, outline=(25, 25, 25)))
    out.alpha_composite(spray(pad(eye, 20, 60), (250, 250, 250), seed + 4, drip_amount=0.1))
    save("dino_inodoro", out)


def vice_dale(seed: int) -> None:
    """Referencia a Vice City (GTA 6): atardecer a rayas, palmeras y "VICE DALE".
    Sin logos ni letras de Rockstar."""
    W, H = 1100, 760
    sun = Image.new("L", (W, H), 0)
    s = ImageDraw.Draw(sun)
    s.pieslice([300, 120, 800, 620], 180, 360, fill=255)
    for i, y in enumerate(range(250, 380, 26)):
        s.rectangle([300, y, 800, y + 6 + i * 2], fill=0)
    palms = Image.new("L", (W, H), 0)
    p = ImageDraw.Draw(palms)
    for bx, lean in ((220, 40), (900, -50)):
        p.line([(bx, 560), (bx + lean * 0.5, 330), (bx + lean, 160)], fill=255, width=26)
        top = (bx + lean, 160)
        for a in range(0, 360, 45):
            ang = math.radians(a)
            p.line([top, (top[0] + math.cos(ang) * 150, top[1] + math.sin(ang) * 60 + 30)], fill=255, width=22)
    words = Image.new("L", (W, H), 0)
    words.paste(text_mask(["VICE DALE"], TAG, 230, 1060, seed, 1.2), (20, 440))
    out = spray(pad(sun, 20, 60), (255, 120, 170), seed, drip_amount=0.5)
    out.alpha_composite(spray(pad(palms, 20, 60), (25, 30, 50), seed + 1, drip_amount=0.5))
    out.alpha_composite(spray(pad(words, 20, 60), (80, 220, 240), seed + 2, outline=(255, 70, 160)))
    save("vice_dale", out)


# --- Lista ----------------------------------------------------------------------

def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    godot_logo(11)
    larp_logo(12)
    claude_code(13)
    devil(14)
    dino(15)
    vice_dale(16)
    # Frases de Connie, tal cual las escribió.
    tag("penis", ["Penis"], (40, 40, 40), 21, font=SCRAWL, size=130, width=600)
    tag("dexgar", ["dexgar estuvo aqui"], (30, 90, 200), 22, size=110, outline=(240, 240, 240))
    tag("soy_claude", ["soy claude y me", "revelaré mañana"], (217, 119, 87), 23, font=SCRAWL, size=100)
    tag("fuck_police", ["fuck police"], (20, 20, 20), 24, size=140, outline=(230, 40, 40))
    tag("habibi", ["habibi musulini"], (20, 140, 70), 25, font=SCRAWL, size=110)
    tag("mbape", ["kilian mbape", "dictador"], (240, 240, 240), 26, size=120, outline=(20, 40, 120))
    tag("siuuu", ["cristiano Ronaldo te amo", "siuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu"], (230, 30, 40), 27, size=100,
        width=1024, outline=(250, 250, 250))
    tag("mo_money", ["Mo Money", "Call Record"], (230, 190, 40), 28, size=130, outline=(20, 20, 20))
    tag("muerte", ["NO LE TEMO ALA MUERTE", "PUES ES LA QUE VA CONMIGO"], (235, 235, 235), 29, size=96,
        outline=(10, 10, 10), drip_len=130)
    tag("ofendiendo", ["Ando tan ofendiendo k yano cé", "si me qoketean o me qieren", "tender una trampa alv"],
        (150, 60, 200), 30, font=SCRAWL, size=80)
    tag("pezo", ["zi tuviera un pezo por kda shaketa", "ke me ago ya tubiera mi kuarenta i zinco",
                 "bañanda en oro con mi nombre en la kazhaz"], (240, 200, 40), 31, font=SCRAWL, size=70,
        outline=(30, 30, 30))
    tag("tony_mostasa", ["\"pensando en hacer puro dinero", "aunque lo único que haga en el",
                         "día sea pajiame\"", "ATT: Tony Mostasa"], (250, 250, 250), 32, size=80,
        outline=(20, 20, 20))


if __name__ == "__main__":
    main()
