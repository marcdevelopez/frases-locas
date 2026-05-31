from collections import deque
from PIL import Image

SRC = 'app-icon.png'
OUT_MAIN = 'assets/icon/app_icon.png'
OUT_FG = 'assets/icon/app_icon_foreground.png'
OUT_SPLASH = 'assets/icon/app_icon_splash.png'

# Adaptive icon foreground stays full-size; launcher insets handle safe margin.
ADAPTIVE_FG_SIZE = 1024
# Android 12+ splash recommendation (no icon background): fit inside ~768 circle.
SPLASH_LOGO_SIZE = 760
SPLASH_CANVAS_SIZE = 1152


def resize_square(img, size):
    return img.resize((size, size), Image.LANCZOS)


def build_hole_filled_mask(white_mask):
    h = len(white_mask)
    w = len(white_mask[0])
    inv = [[not white_mask[y][x] for x in range(w)] for y in range(h)]
    outside = [[False for _ in range(w)] for _ in range(h)]
    q = deque()

    def push(x, y):
        if 0 <= x < w and 0 <= y < h and inv[y][x] and not outside[y][x]:
            outside[y][x] = True
            q.append((x, y))

    for x in range(w):
        push(x, 0)
        push(x, h - 1)
    for y in range(h):
        push(0, y)
        push(w - 1, y)

    while q:
        x, y = q.popleft()
        push(x + 1, y)
        push(x - 1, y)
        push(x, y + 1)
        push(x, y - 1)

    bubble = [[white_mask[y][x] for x in range(w)] for y in range(h)]
    for y in range(h):
        for x in range(w):
            if inv[y][x] and not outside[y][x]:
                # Hole enclosed by the white bubble (e.g. purple letters)
                bubble[y][x] = True
    return bubble


def extract_foreground(source_1024):
    rgba = source_1024.convert('RGBA')
    px = rgba.load()
    w, h = rgba.size

    white_mask = [[False for _ in range(w)] for _ in range(h)]
    for y in range(h):
        for x in range(w):
            r, g, b, _ = px[x, y]
            # Detect the white speech bubble area.
            if r > 220 and g > 220 and b > 220:
                white_mask[y][x] = True

    bubble_mask = build_hole_filled_mask(white_mask)

    fg = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    out = fg.load()
    for y in range(h):
        for x in range(w):
            if bubble_mask[y][x]:
                out[x, y] = px[x, y]

    # Foreground layer without background. Insets are applied by launcher config.
    safe = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    fg_small = fg.resize((ADAPTIVE_FG_SIZE, ADAPTIVE_FG_SIZE), Image.LANCZOS)
    ox = (w - ADAPTIVE_FG_SIZE) // 2
    oy = (h - ADAPTIVE_FG_SIZE) // 2
    safe.alpha_composite(fg_small, (ox, oy))
    return safe


def build_splash(icon_shape_1024):
    # Keep full outer frame (1152x1152), but scale only the logo shape.
    canvas = Image.new('RGBA', (SPLASH_CANVAS_SIZE, SPLASH_CANVAS_SIZE), (0, 0, 0, 0))
    icon = icon_shape_1024.resize((SPLASH_LOGO_SIZE, SPLASH_LOGO_SIZE), Image.LANCZOS)
    ox = (SPLASH_CANVAS_SIZE - SPLASH_LOGO_SIZE) // 2
    oy = (SPLASH_CANVAS_SIZE - SPLASH_LOGO_SIZE) // 2
    canvas.alpha_composite(icon, (ox, oy))
    return canvas


def main():
    src = Image.open(SRC).convert('RGBA')
    base = resize_square(src, 1024)
    base.save(OUT_MAIN)

    fg = extract_foreground(base)
    fg.save(OUT_FG)

    splash = build_splash(fg)
    splash.save(OUT_SPLASH)


if __name__ == '__main__':
    main()
