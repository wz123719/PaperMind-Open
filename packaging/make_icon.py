"""Generate PaperMind Apple Liquid Glass style multi-size Windows .ico icon."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parent / 'PaperMind.ico'


def render_icon(size: int = 256) -> Image.Image:
    img = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    margin = int(size * 0.06)
    radius = int(size * 0.23)

    # Vertical Apple Blue Liquid Glass gradient inside rounded square mask
    mask = Image.new('L', (size, size), 0)
    mdraw = ImageDraw.Draw(mask)
    mdraw.rounded_rectangle([margin, margin, size - margin, size - margin], radius=radius, fill=255)

    grad = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    gpx = grad.load()
    top_rgb = (48, 162, 255)
    mid_rgb = (0, 122, 255)
    bot_rgb = (0, 82, 204)
    for y in range(size):
        t = y / max(1, size - 1)
        if t < 0.5:
            u = t * 2
            r = int(top_rgb[0] + (mid_rgb[0] - top_rgb[0]) * u)
            g = int(top_rgb[1] + (mid_rgb[1] - top_rgb[1]) * u)
            b = int(top_rgb[2] + (mid_rgb[2] - top_rgb[2]) * u)
        else:
            u = (t - 0.5) * 2
            r = int(mid_rgb[0] + (bot_rgb[0] - mid_rgb[0]) * u)
            g = int(mid_rgb[1] + (bot_rgb[1] - mid_rgb[1]) * u)
            b = int(mid_rgb[2] + (bot_rgb[2] - mid_rgb[2]) * u)
        for x in range(size):
            gpx[x, y] = (r, g, b, 255)

    img.paste(grad, (0, 0), mask)

    # Subtle top specular glass sheen
    sheen = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(sheen)
    sdraw.ellipse(
        [int(size * 0.05), int(-size * 0.28), int(size * 0.95), int(size * 0.52)],
        fill=(255, 255, 255, 58),
    )
    img.alpha_composite(Image.composite(sheen, Image.new('RGBA', (size, size), (0, 0, 0, 0)), mask))

    # Crisp inner glass rim
    draw.rounded_rectangle(
        [margin + 1, margin + 1, size - margin - 1, size - margin - 1],
        radius=radius,
        outline=(255, 255, 255, 115),
        width=max(2, size // 64),
    )

    # Bold centered white 'P' monogram
    font = None
    for candidate in (
        r'C:\Windows\Fonts\segoeuib.ttf',
        r'C:\Windows\Fonts\arialbd.ttf',
        r'C:\Windows\Fonts\calibrib.ttf',
    ):
        if Path(candidate).is_file():
            font = ImageFont.truetype(candidate, int(size * 0.58))
            break
    if font is None:
        font = ImageFont.load_default()

    bbox = draw.textbbox((0, 0), 'P', font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = (size - tw) / 2 - bbox[0]
    ty = (size - th) / 2 - bbox[1] - size * 0.015

    # Soft shadow under monogram
    shadow = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).text((tx, ty + max(2, size // 50)), 'P', font=font, fill=(0, 40, 110, 95))
    img.alpha_composite(shadow)
    draw.text((tx, ty), 'P', font=font, fill=(255, 255, 255, 255))
    return img


def main() -> None:
    base = render_icon(256)
    base.save(OUT, format='ICO', sizes=[(256, 256), (128, 128), (64, 64), (48, 48), (32, 32), (16, 16)])
    print(f'Generated icon: {OUT}')


if __name__ == '__main__':
    main()
