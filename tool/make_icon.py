"""Gera assets/icon/*.png a partir de assets/icon/source.jpg. Uso: python tool/make_icon.py && dart run flutter_launcher_icons"""
from collections import deque
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
DIR = Path(__file__).resolve().parent.parent / "assets" / "icon"


def is_background(p) -> bool:
    """Roxo/azul saturado e não muito claro: o degradê atrás da pasta (e a sombra dela)."""
    r, g, b = p[:3]
    lum = 0.3 * r + 0.59 * g + 0.11 * b
    return b > 150 and b - g > 70 and lum < 150


def cut_folder(src: Image.Image, inside: Image.Image) -> Image.Image:
    """Remove o degradê ligado às bordas (BFS), deixando só a pasta. [inside] apaga os cantos brancos."""
    rgba = src.convert("RGBA")
    rgba.putalpha(inside)
    px = rgba.load()
    w, h = rgba.size
    seen = bytearray(w * h)
    q = deque()
    for t in range(int(w * 0.25), int(w * 0.75)):
        for x, y in ((t, 16), (t, h - 17), (16, t), (w - 17, t)):
            q.append((x, y))
    while q:
        x, y = q.popleft()
        if not (0 <= x < w and 0 <= y < h) or seen[y * w + x] or px[x, y][3] == 0:
            continue
        seen[y * w + x] = 1
        p = px[x, y]
        if not is_background(p):
            continue
        px[x, y] = (0, 0, 0, 0)
        q.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    # suaviza a borda do recorte
    a = rgba.getchannel("A").filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(1.2))
    rgba.putalpha(a)
    return rgba


def main() -> None:
    src = Image.open(DIR / "source.jpg").convert("RGB").resize((SIZE, SIZE), Image.LANCZOS)
    # Ícone comum (Windows, gaveta do app, Android antigo): cantos fora do quadrado arredondado transparentes.
    mask = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(mask).rounded_rectangle((6, 6, SIZE - 7, SIZE - 7), SIZE * 0.225, fill=255)
    icon = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    icon.paste(src, mask=mask)
    icon.save(DIR / "icon.png")
    # Adaptativo: fundo = miolo do degradê ampliado (sem os cantos brancos), frente = só a pasta.
    top, bottom = src.getpixel((SIZE // 2, 40)), src.getpixel((int(SIZE * 0.86), int(SIZE * 0.86)))
    bg = Image.new("RGB", (SIZE, SIZE))
    bp = bg.load()
    for y in range(SIZE):
        for x in range(SIZE):
            t = (x + y) / (2 * (SIZE - 1))
            bp[x, y] = tuple(round(a + (b - a) * t) for a, b in zip(top, bottom))
    bg.save(DIR / "background.png")
    folder = cut_folder(src, mask)
    bbox = folder.getbbox()
    folder = folder.crop(bbox)
    # pasta dentro da zona segura (66% do lado), com folga
    scale = SIZE * 0.6 / max(folder.size)
    folder = folder.resize((round(folder.width * scale), round(folder.height * scale)), Image.LANCZOS)
    fg = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    fg.paste(folder, ((SIZE - folder.width) // 2, (SIZE - folder.height) // 2), folder)
    fg.save(DIR / "foreground.png")


if __name__ == "__main__":
    main()
