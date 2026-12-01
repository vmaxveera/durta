"""Makes the Android launcher icons for both apps from the web app icon (run once, here; the PNGs are committed)."""
import os
import numpy as np
from PIL import Image, ImageDraw

SRC = '/home/claude/vybe-cabs/backend/web/appicons/icon-512.png'
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'icons')
DARK, WHITE, YELLOW = np.array([20, 19, 26.]), np.array([255, 255, 255.]), np.array([255, 184, 0.])

src = np.asarray(Image.open(SRC).convert('RGB'), dtype=float)
# each pixel as a mix of the three brand colours (keeps the smooth letter edges)
M = np.stack([DARK, WHITE, YELLOW], axis=1)            # 3x3
A = np.vstack([M, np.ones(3)])                           # 4x3, weights add up to 1
px = src.reshape(-1, 3)
rhs = np.hstack([px, np.ones((px.shape[0], 1))])
w, *_ = np.linalg.lstsq(A, rhs.T, rcond=None)            # 3 x N
w = np.clip(w, 0, 1)
w /= w.sum(axis=0, keepdims=True)
w = w.T.reshape(src.shape[0], src.shape[1], 3)           # dark, white, yellow

# both apps: letters on a dark tile; the driver app swaps to letters on a yellow tile
STYLES = {
    'rider': {'bg': DARK, 'white': WHITE, 'yellow': YELLOW, 'hex': '#14131A'},
    'driver': {'bg': YELLOW, 'white': DARK, 'yellow': WHITE, 'hex': '#FFB800'},
}
LEGACY = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
FORE = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}

for app, s in STYLES.items():
    full = w[..., 0:1] * s['bg'] + w[..., 1:2] * s['white'] + w[..., 2:3] * s['yellow']
    tile = Image.fromarray(np.uint8(np.round(full)), 'RGB')
    # letters only, on transparent, for the adaptive icon foreground
    ink = w[..., 1:2] * s['white'] + w[..., 2:3] * s['yellow']
    alpha = 1 - w[..., 0:1]
    rgb = np.where(alpha > 0.001, ink / np.maximum(alpha, 0.001), 0)
    letters = Image.fromarray(np.uint8(np.round(np.dstack([rgb, alpha * 255]))), 'RGBA')
    res = os.path.join(OUT, app, 'res')
    for dpi, size in LEGACY.items():
        d = os.path.join(res, f'mipmap-{dpi}')
        os.makedirs(d, exist_ok=True)
        t = tile.resize((size, size), Image.LANCZOS)
        mask = Image.new('L', (size * 4, size * 4), 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, size * 4 - 1, size * 4 - 1], radius=size * 4 // 6, fill=255)
        out = Image.new('RGBA', (size, size), (0, 0, 0, 0))
        out.paste(t, (0, 0), mask.resize((size, size), Image.LANCZOS))
        out.save(os.path.join(d, 'ic_launcher.png'), optimize=True)
        # adaptive foreground: 108dp canvas, the letters inside the 66dp safe circle
        fs = FORE[dpi]
        fg = Image.new('RGBA', (fs, fs), (0, 0, 0, 0))
        inner = round(fs * 0.70)
        fg.alpha_composite(letters.resize((inner, inner), Image.LANCZOS), ((fs - inner) // 2, (fs - inner) // 2))
        fg.save(os.path.join(d, 'ic_launcher_foreground.png'), optimize=True)
    os.makedirs(os.path.join(res, 'mipmap-anydpi-v26'), exist_ok=True)
    open(os.path.join(res, 'mipmap-anydpi-v26', 'ic_launcher.xml'), 'w').write(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        '</adaptive-icon>\n')
    os.makedirs(os.path.join(res, 'values'), exist_ok=True)
    open(os.path.join(res, 'values', 'ic_launcher_background.xml'), 'w').write(
        f'<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="ic_launcher_background">{s["hex"]}</color>\n</resources>\n')
    tile.resize((192, 192), Image.LANCZOS).save(f'/tmp/icon-{app}.png')
print('done')
