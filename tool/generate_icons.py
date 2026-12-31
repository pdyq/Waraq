"""Regenerate app icons and launch images from Waraq.svg.

The icon is flat and theme-matched: warm Daylight paper, ink, and the gold
Waraq word, with a dark Evening variant and transparent launch/monochrome art.
No gradients or filters are used.

Usage: python3 tool/generate_icons.py
Requires Google Chrome (headless SVG rendering) and Pillow.
"""

import os
import re
import subprocess

from PIL import Image, ImageOps

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TMP = os.path.join(ROOT, '.cache', 'iconwork')
os.makedirs(TMP, exist_ok=True)
CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
src = open(os.path.join(ROOT, 'Waraq.svg')).read()

bg_rect_re = re.compile(
    r'<rect[^>]*fill="#ffffff"[^>]*/>\s*<rect[^>]*fill="#fffdf7"[^>]*/>'
)
m = bg_rect_re.search(src)
assert m, 'background rects not found'
head = src[:m.start()]
art_inner = src[m.end():]
assert art_inner.endswith('</svg>')
art_inner = art_inner[:-len('</svg>')]
assert head.endswith('</defs>')

CENTER_Y = 365.25
TEXT_TAG = '<g transform="matrix(1, 0, 0, 1, 151, 353)">'

# App palette (matches the site: Daylight paper, ink and gold).
LIGHT_BG = '#FFFCF0'
LIGHT_INK = '#100F0F'
LIGHT_GOLD = '#AD8301'
DARK_BG = '#282828'
DARK_INK = '#EBDBB2'
DARK_GOLD = '#D5A94E'


def styled_art(ink, gold):
    body = art_inner.replace('fill="#c9a227" fill-opacity="1"', '')
    body = body.replace('fill="#231f20"', f'fill="{ink}"')
    body = body.replace(TEXT_TAG, f'<g fill="{gold}">{TEXT_TAG}')
    body += '</g>'
    return body


def full_icon_svg(bg, ink, gold):
    art = styled_art(ink, gold)
    return (head + f'<rect x="0" y="0" width="768" height="768" fill="{bg}"/>'
            f'<g transform="translate(0 5)">{art}</g></svg>')


def plain_svg(color):
    return (head + f'<rect x="0" y="0" width="768" height="768" fill="{color}"/>'
            '</svg>')


def art_layer_svg(ink, gold, scale):
    art = styled_art(ink, gold)
    wrap = (f'<g transform="translate(384 384) scale({scale}) '
            f'translate(-384 -{CENTER_Y})">')
    return head + wrap + art + '</g></svg>'


def render(name, svg):
    sp = os.path.join(TMP, f'{name}.svg')
    pp = os.path.join(TMP, f'{name}.png')
    open(sp, 'w').write(svg)
    subprocess.run([
        CHROME, '--headless', '--disable-gpu', '--hide-scrollbars',
        '--default-background-color=00000000',
        f'--screenshot={pp}', '--window-size=1024,1024', f'file://{sp}',
    ], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return Image.open(pp)


def save_opaque(im, path, size):
    im.convert('RGB').resize((size, size), Image.LANCZOS).save(path, 'PNG')


def save_rgba(im, path, size):
    im.convert('RGBA').resize((size, size), Image.LANCZOS).save(path, 'PNG')


rendered = {
    'light': render('light', full_icon_svg(LIGHT_BG, LIGHT_INK, LIGHT_GOLD)),
    'dark': render('dark', full_icon_svg(DARK_BG, DARK_INK, DARK_GOLD)),
    'bg': render('bg', plain_svg(LIGHT_BG)),
    'foreground': render(
        'foreground', art_layer_svg(LIGHT_INK, LIGHT_GOLD, 0.7245)),
    'monochrome': render(
        'monochrome', art_layer_svg('#FFFFFF', '#FFFFFF', 0.7245)),
    'launch_light': render(
        'launch_light', art_layer_svg(LIGHT_INK, LIGHT_GOLD, 0.86)),
    'launch_dark': render(
        'launch_dark', art_layer_svg(DARK_INK, DARK_GOLD, 0.86)),
}
rendered['tinted'] = ImageOps.grayscale(rendered['light']).convert('RGB')
rendered['stat'] = render(
    'stat', art_layer_svg('#FFFFFF', '#FFFFFF', 0.92))

appicon = os.path.join(ROOT, 'ios/Runner/Assets.xcassets/AppIcon.appiconset')
save_opaque(rendered['light'], os.path.join(appicon, 'AppIcon.png'), 1024)
save_opaque(rendered['dark'], os.path.join(appicon, 'AppIcon-dark.png'), 1024)
save_opaque(rendered['tinted'], os.path.join(appicon, 'AppIcon-tinted.png'), 1024)

launch = os.path.join(ROOT, 'ios/Runner/Assets.xcassets/LaunchImage.imageset')
for suffix, size in [('', 168), ('@2x', 336), ('@3x', 504)]:
    save_rgba(rendered['launch_light'], os.path.join(launch, f'LaunchImage{suffix}.png'), size)
    save_rgba(rendered['launch_dark'], os.path.join(launch, f'LaunchImage-dark{suffix}.png'), size)

res = os.path.join(ROOT, 'android/app/src/main/res')
density = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
fg_height = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}
bg_size = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}
for d, s in density.items():
    p = os.path.join(res, 'mipmap-' + d)
    save_opaque(rendered['light'], os.path.join(p, 'ic_launcher.png'), s)
    save_rgba(rendered['foreground'], os.path.join(p, 'ic_launcher_foreground.png'), fg_height[d])
    save_rgba(rendered['monochrome'], os.path.join(p, 'ic_launcher_monochrome.png'), fg_height[d])
    save_opaque(rendered['bg'], os.path.join(p, 'ic_launcher_background.png'), bg_size[d])

images = os.path.join(ROOT, 'assets/images')
os.makedirs(images, exist_ok=True)
save_opaque(rendered['light'], os.path.join(images, 'cover.png'), 1024)

stat_sizes = {'mdpi': 24, 'hdpi': 36, 'xhdpi': 48, 'xxhdpi': 72, 'xxxhdpi': 96}
for d, size in stat_sizes.items():
    folder = os.path.join(res, 'drawable-' + d)
    os.makedirs(folder, exist_ok=True)
    save_rgba(rendered['stat'], os.path.join(folder, 'ic_stat_waraq.png'), size)

print('icons regenerated')
