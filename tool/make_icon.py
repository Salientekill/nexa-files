"""Gera assets/icon/*.png (ícone do app). Uso: python tool/make_icon.py  (requer Pillow)."""
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 1024
OUT = Path(__file__).resolve().parent.parent / "assets" / "icon"
TOP, BOTTOM = (61, 90, 254), (124, 77, 255)  # índigo -> violeta (cor-semente do tema)


def gradient(size: int) -> Image.Image:
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            t = (x + y) / (2 * (size - 1))
            px[x, y] = tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM))
    return img


def folder(size: int, scale: float) -> Image.Image:
    """Pasta branca centralizada; scale = fração do lado ocupada pela pasta."""
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    w = size * scale
    h = w * 0.78
    x0, y0 = (size - w) / 2, (size - h) / 2 + size * 0.02
    r = w * 0.09
    d.rounded_rectangle((x0, y0, x0 + w * 0.45, y0 + h * 0.3), r, fill=(255, 255, 255, 200))  # aba
    d.rounded_rectangle((x0, y0 + h * 0.14, x0 + w, y0 + h), r, fill=(255, 255, 255, 255))  # corpo
    # Faixa de "uso" no corpo da pasta: remete à análise de armazenamento.
    by = y0 + h * 0.68
    d.rounded_rectangle((x0 + w * 0.14, by, x0 + w * 0.86, by + h * 0.1), h * 0.05, fill=(61, 90, 254, 60))
    d.rounded_rectangle((x0 + w * 0.14, by, x0 + w * 0.6, by + h * 0.1), h * 0.05, fill=(61, 90, 254, 255))
    return layer


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    full = gradient(SIZE).convert("RGBA")
    mask = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, SIZE - 1, SIZE - 1), SIZE * 0.23, fill=255)
    rounded = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    rounded.paste(Image.alpha_composite(full, folder(SIZE, 0.56)), mask=mask)
    rounded.save(OUT / "icon.png")
    # Ícone adaptativo do Android: o sistema recorta o círculo/forma; conteúdo na zona segura (66%).
    gradient(SIZE).save(OUT / "background.png")
    folder(SIZE, 0.42).save(OUT / "foreground.png")


if __name__ == "__main__":
    main()
