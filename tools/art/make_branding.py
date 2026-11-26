"""Genera el logo y el ícono de LARP.EXE (0.1.22, D-027).

Todo es propio: texto en Special Elite (Apache 2.0, ya en el repo) con
desgaste generado por ruido. Colores de la guía de arte: negro carbón, rojo
señal, rojo sangre y blanco hueso. El desgaste usa ruido al azar, así que
cada ejecución sale un poco distinta: si te gusta una, no la vuelvas a generar.

Uso (desde la carpeta del proyecto):
    python3 tools/art/make_branding.py                 # logo e ícono
    python3 tools/art/make_branding.py --fondo cap.png # fondo del menú

El fondo del menú sale de una captura del mapa (con el filtro retro, como pide
la guía de arte) pasada a duotono negro y rojo con grano y líneas de barrido.
"""

import os
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FONT = os.path.join(ROOT, "assets/fonts/special_elite/SpecialElite-Regular.ttf")
OUT = os.path.join(ROOT, "assets/branding")

BLACK = (11, 11, 12)
ASPHALT = (42, 42, 45)
BONE = (232, 226, 212)
SIGNAL = (242, 51, 51)
BLOOD = (179, 13, 13)

SEED = 1410


def distress(mask, rng, amount=0.18, speck=3):
    """Come bordes y pone motas en una máscara, como tinta gastada."""
    w, h = mask.size
    noise = Image.effect_noise((w // speck, h // speck), 90).resize((w, h), Image.BILINEAR)
    grain = Image.effect_noise((w, h), 70)
    noise = ImageChops.add(noise, grain, scale=2.0)
    cut = noise.point(lambda v: 0 if v < 255 * amount else 255)
    worn = ImageChops.multiply(mask, cut)
    # Rayones horizontales finos, como papel que pasó por una fotocopiadora.
    draw = ImageDraw.Draw(worn)
    for _ in range(int(h / 6)):
        y = rng.randrange(h)
        x = rng.randrange(w)
        draw.line((x, y, x + rng.randrange(w // 12, w // 3), y), fill=0, width=1)
    return worn


def text_mask(text, size, font):
    left, top, right, bottom = font.getbbox(text)
    mask = Image.new("L", (right - left + 8, bottom - top + 8), 0)
    ImageDraw.Draw(mask).text((4 - left, 4 - top), text, font=font, fill=255)
    return mask


def make_logo(rng, height=320):
    font = ImageFont.truetype(FONT, height)
    larp = text_mask("LARP", height, font)
    exe = text_mask(".EXE", height, font)
    gap = height // 30
    pad = height // 6
    w = larp.width + gap + exe.width + pad * 2
    h = max(larp.height, exe.height) + pad * 2
    logo = Image.new("RGBA", (w, h), (0, 0, 0, 0))

    # Brochazo de rojo sangre, inclinado, por debajo de ".EXE".
    smear = Image.new("L", (w, h), 0)
    sx = pad + larp.width + gap - height // 8
    ex = w - pad // 3
    y0 = pad + height * 0.62
    ImageDraw.Draw(smear).polygon([(sx, y0 + height * 0.08), (ex, y0 - height * 0.06),
                                   (ex - height * 0.05, y0 + height * 0.26), (sx + height * 0.04, y0 + height * 0.36)], fill=255)
    smear = distress(smear.filter(ImageFilter.GaussianBlur(3)), rng, amount=0.3, speck=5)
    logo.paste(Image.new("RGBA", (w, h), BLOOD + (255,)), (0, 0), smear.point(lambda v: int(v * 0.8)))

    for mask, color, x in ((larp, BONE, pad), (exe, SIGNAL, pad + larp.width + gap)):
        worn = distress(mask, rng)
        layer = Image.new("RGBA", mask.size, color + (255,))
        # Sombra dura de 1/40 de la altura, gris asfalto, como en el HUD.
        shadow = Image.new("RGBA", mask.size, ASPHALT + (255,))
        off = max(2, height // 40)
        logo.paste(shadow, (x + off, pad + off), worn)
        logo.paste(layer, (x, pad), worn)
    return logo.crop(logo.getbbox())


def make_icon(rng, size=512):
    icon = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(icon)
    r = size // 8
    draw.rounded_rectangle((0, 0, size - 1, size - 1), radius=r, fill=BLACK + (255,))
    # Borde rojo señal gastado.
    border = Image.new("L", (size, size), 0)
    ImageDraw.Draw(border).rounded_rectangle((size // 32, size // 32, size - size // 32, size - size // 32),
                                             radius=r - size // 32, outline=255, width=size // 24)
    icon.paste(Image.new("RGBA", (size, size), SIGNAL + (255,)), (0, 0), distress(border, rng, 0.22, 4))
    # Una L grande en blanco hueso y ".EXE" chico en rojo debajo.
    font = ImageFont.truetype(FONT, int(size * 0.62))
    letter = distress(text_mask("L", 0, font), rng, 0.12)
    lx = (size - letter.width) // 2 + size // 40
    icon.paste(Image.new("RGBA", letter.size, BONE + (255,)), (lx, int(size * 0.12)), letter)
    small = ImageFont.truetype(FONT, int(size * 0.2))
    exe = distress(text_mask(".EXE", 0, small), rng, 0.1)
    icon.paste(Image.new("RGBA", exe.size, SIGNAL + (255,)), ((size - exe.width) // 2, int(size * 0.68)), exe)
    return icon


def make_background(src):
    from PIL import ImageEnhance, ImageOps
    im = Image.open(src).convert("L").resize((1280, 720), Image.LANCZOS)
    im = ImageOps.autocontrast(ImageEnhance.Contrast(im).enhance(1.8), cutoff=2)
    tone = ImageOps.colorize(im, black=BLACK, white=(120, 24, 24), mid=(42, 20, 22))
    noise = ImageOps.colorize(Image.effect_noise(im.size, 60).convert("L"), (0, 0, 0), (80, 80, 80))
    tone = Image.blend(tone, noise, 0.12)
    draw = ImageDraw.Draw(tone)
    for y in range(0, im.height, 3):
        draw.line((0, y, im.width, y), fill=(0, 0, 0), width=1)
    tone = Image.blend(tone, Image.new("RGB", im.size, BLACK), 0.25)
    tone.save(os.path.join(OUT, "menu_background.jpg"), quality=90)
    print("Fondo guardado en", OUT)


def main():
    if len(sys.argv) == 3 and sys.argv[1] == "--fondo":
        make_background(sys.argv[2])
        return
    os.makedirs(OUT, exist_ok=True)
    rng = random.Random(SEED)
    random.seed(SEED)
    logo = make_logo(rng)
    logo.save(os.path.join(OUT, "logo.png"))
    # Versión sobre negro, para Itch.io y Discord.
    card = Image.new("RGBA", (logo.width + 160, logo.height + 160), BLACK + (255,))
    card.paste(logo, (80, 80), logo)
    card.convert("RGB").save(os.path.join(OUT, "logo_fondo_negro.png"))
    icon = make_icon(rng)
    icon.save(os.path.join(OUT, "icon.png"))
    icon.save(os.path.join(OUT, "icon.ico"), sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print("Logo e ícono guardados en", OUT)


if __name__ == "__main__":
    main()
