"""Genera los íconos de la app (Android, iOS, macOS y web) dibujados por código.

El ícono es el personaje del juego cuando "la lleva": cuerpo rojo, ojos
mirando hacia adelante, pies y el anillo de perseguidor, sobre el verde de
la cancha.

Uso: python3 tool/generate_icons.py   (requiere Pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
MASTER = 1024
SS = 4  # supersampling para bordes suaves

GREEN_DARK = (27, 58, 31)
GREEN = (46, 125, 50)
RED = (229, 57, 53)
RED_RING = (255, 82, 82)
WHITE = (255, 255, 255)
BLACK = (20, 20, 20)
YELLOW = (255, 235, 59)
SHADOW = (0, 0, 0, 70)


def background(size):
    """Degradé radial verde, sin transparencia."""
    img = Image.new("RGB", (size, size), GREEN_DARK)
    draw = ImageDraw.Draw(img)
    steps = 60
    for i in range(steps):
        t = i / steps
        r = size * 0.75 * (1 - t)
        c = tuple(int(GREEN_DARK[k] + (GREEN[k] - GREEN_DARK[k]) * t) for k in range(3))
        cx, cy = size / 2, size * 0.45
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=c)
    return img


def character(size, scale):
    """El personaje, centrado, ocupando `scale` del lado. Fondo transparente."""
    s = size * SS
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    u = s * scale / 2  # radio de referencia
    cx, cy = s / 2, s / 2

    def circle(x, y, r, fill=None, outline=None, width=0):
        d.ellipse([x - r, y - r, x + r, y + r], fill=fill, outline=outline, width=int(width))

    body = u * 0.56
    # Sombra.
    d.ellipse(
        [cx - body * 0.95, cy + body * 0.78, cx + body * 0.95, cy + body * 1.12],
        fill=SHADOW,
    )
    # Anillo de "la lleva".
    circle(cx, cy, u * 0.93, outline=RED_RING + (200,), width=u * 0.1)
    # Pies.
    for dx, dy in ((-0.38, 0.88), (0.38, 0.80)):
        circle(cx + body * dx, cy + body * dy, body * 0.26, fill=BLACK)
    # Manos.
    circle(cx - body * 1.08, cy + body * 0.08, body * 0.27, fill=RED)
    circle(cx + body * 1.08, cy - body * 0.12, body * 0.27, fill=RED)
    # Cuerpo.
    circle(cx, cy, body, fill=RED)
    # Ojos mirando hacia la derecha.
    ex, ey = cx + body * 0.22, cy - body * 0.22
    for side in (-1, 1):
        x = ex + side * body * 0.27
        circle(x, ey, body * 0.22, fill=WHITE)
        circle(x + body * 0.08, ey + body * 0.02, body * 0.11, fill=BLACK)
    # Brillo: en una capa aparte para que se mezcle con el rojo.
    shine = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    ImageDraw.Draw(shine).ellipse(
        [cx - body * 0.62, cy - body * 0.68, cx - body * 0.32, cy - body * 0.38],
        fill=(255, 255, 255, 110),
    )
    img.alpha_composite(shine)
    # Rayitas de velocidad detrás, con puntas redondas.
    w = body * 0.13
    for k, dy in enumerate((-0.4, 0.0, 0.4)):
        y = cy + body * dy
        x0 = cx - body * (1.5 + 0.12 * (k % 2))
        x1 = x0 - body * 0.4
        d.line([x0, y, x1, y], fill=YELLOW, width=int(w))
        circle(x0, y, w / 2, fill=YELLOW)
        circle(x1, y, w / 2, fill=YELLOW)

    return img.resize((size, size), Image.LANCZOS)


def full_icon(size, scale=0.78):
    base = background(size).convert("RGBA")
    base.alpha_composite(character(size, scale))
    return base.convert("RGB")


def save(img, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, optimize=True)
    print("  ", path.relative_to(ROOT), img.size[0])


def resized(master, size):
    return master.resize((size, size), Image.LANCZOS)


def main():
    master = full_icon(MASTER)
    # Android adaptativo y web maskable: el contenido debe caber en la zona
    # segura (66 % y 80 %), así que el personaje va más chico.
    master_maskable = full_icon(MASTER, scale=0.62)
    foreground = character(MASTER, scale=0.5)

    print("Android")
    res = ROOT / "android/app/src/main/res"
    for folder, px in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
        save(resized(master, px), res / f"mipmap-{folder}/ic_launcher.png")
        fg_px = px * 108 // 48
        save(foreground.resize((fg_px, fg_px), Image.LANCZOS), res / f"mipmap-{folder}/ic_launcher_foreground.png")

    print("iOS")
    ios = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for f in sorted(ios.glob("Icon-App-*.png")):
        # Icon-App-83.5x83.5@2x.png -> 83.5 * 2
        dims, mult = f.stem.removeprefix("Icon-App-").split("@")
        px = round(float(dims.split("x")[0]) * int(mult.removesuffix("x")))
        save(resized(master, px), f)

    print("macOS")
    mac = ROOT / "macos/Runner/Assets.xcassets/AppIcon.appiconset"
    for f in sorted(mac.glob("app_icon_*.png")):
        save(resized(master, int(f.stem.removeprefix("app_icon_"))), f)

    print("Web")
    web = ROOT / "web"
    save(resized(master, 32), web / "favicon.png")
    save(resized(master, 192), web / "icons/Icon-192.png")
    save(resized(master, 512), web / "icons/Icon-512.png")
    save(resized(master_maskable, 192), web / "icons/Icon-maskable-192.png")
    save(resized(master_maskable, 512), web / "icons/Icon-maskable-512.png")


if __name__ == "__main__":
    main()
