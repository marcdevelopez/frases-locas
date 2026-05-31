from PIL import Image, ImageDraw, ImageFont

SIZE = 1024
BG_TOP = (58, 0, 120)
BG_BOTTOM = (106, 20, 210)
LETTER_PURPLE = (90, 16, 190, 255)


def linear_gradient(size, top, bottom):
    w, h = size
    img = Image.new('RGBA', (w, h))
    pix = img.load()
    for y in range(h):
        t = y / (h - 1)
        r = int(top[0] * (1 - t) + bottom[0] * t)
        g = int(top[1] * (1 - t) + bottom[1] * t)
        b = int(top[2] * (1 - t) + bottom[2] * t)
        for x in range(w):
            pix[x, y] = (r, g, b, 255)
    return img


def get_font(px):
    candidates = [
        '/System/Library/Fonts/Supplemental/Arial Bold.ttf',
        '/System/Library/Fonts/Supplemental/Arial Rounded Bold.ttf',
        '/System/Library/Fonts/Supplemental/Helvetica.ttc',
        '/System/Library/Fonts/Supplemental/Impact.ttf',
    ]
    for path in candidates:
        try:
            return ImageFont.truetype(path, px)
        except Exception:
            continue
    return ImageFont.load_default()


def draw_logo(draw):
    # White speech bubble with safe margins so adaptive masks do not crop it.
    draw.ellipse((140, 200, 900, 920), fill=(255, 255, 255, 255))
    draw.polygon([(265, 845), (190, 980), (365, 905)], fill=(255, 255, 255, 255))

    # Purple FL text centered on the bubble.
    font = get_font(360)
    text = 'FL'
    bbox = draw.textbbox((0, 0), text, font=font)
    tw = bbox[2] - bbox[0]
    th = bbox[3] - bbox[1]
    tx = (SIZE - tw) // 2
    ty = 390
    draw.text((tx, ty), text, font=font, fill=LETTER_PURPLE)


def build_full_icon(path):
    base = linear_gradient((SIZE, SIZE), BG_TOP, BG_BOTTOM)
    draw = ImageDraw.Draw(base)
    draw_logo(draw)
    base.save(path)


def build_foreground(path):
    fg = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(fg)
    draw_logo(draw)
    fg.save(path)


def build_splash(path):
    splash = Image.new('RGBA', (1152, 1152), (0, 0, 0, 0))
    logo = Image.open('assets/icon/app_icon_foreground.png').convert('RGBA')
    # 768 circle safe zone for Android 12 without background icon.
    target = logo.resize((768, 768), Image.LANCZOS)
    splash.alpha_composite(target, ((1152 - 768) // 2, (1152 - 768) // 2))
    splash.save(path)


if __name__ == '__main__':
    build_full_icon('assets/icon/app_icon.png')
    build_foreground('assets/icon/app_icon_foreground.png')
    build_splash('assets/icon/app_icon_splash.png')
