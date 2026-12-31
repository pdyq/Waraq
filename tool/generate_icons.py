"""Regenerate app icons and launch images from Waraq.svg.

The icon is a flat Waraq badge with no gradients. Sunset is the default icon
(matching the app's warm identity); Daylight, Evening and Midnight are iOS
alternate icons that users can choose in Settings. Android keeps the Sunset
adaptive icon plus the monochrome layer for system-themed icons.

Usage: python3 tool/generate_icons.py
Requires Google Chrome (headless SVG rendering) and Pillow.
"""

import json
import os
import re
import subprocess

from PIL import Image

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

# (background, book ink, word gold) for each paper theme.
THEMES = {
    'sunset': ('#FBF1C7', '#3C3836', '#9A6B22'),
    'daylight': ('#FFFCF0', '#100F0F', '#AD8301'),
    'evening': ('#282828', '#EBDBB2', '#D5A94E'),
    'midnight': ('#000000', '#CECDC3', '#D0A64A'),
}
DEFAULT_ICON = 'sunset'
ALTERNATE_ICONS = {
    'daylight': 'AppIconDaylight',
    'evening': 'AppIconEvening',
    'midnight': 'AppIconMidnight',
}


def styled_art(ink, gold):
    body = art_inner.replace('fill="#c9a227" fill-opacity="1"', '')
    body = body.replace('fill="#231f20"', f'fill="{ink}"')
    body = body.replace(TEXT_TAG, f'<g fill="{gold}">{TEXT_TAG}')
    body += '</g>'
    return body


def full_icon_svg(theme):
    bg, ink, gold = THEMES[theme]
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


def write_appicon_set(folder, filename, rendered):
    os.makedirs(folder, exist_ok=True)
    save_opaque(rendered, os.path.join(folder, filename), 1024)
    contents = {
        'images': [
            {
                'filename': filename,
                'idiom': 'universal',
                'platform': 'ios',
                'size': '1024x1024',
            }
        ],
        'info': {'author': 'xcode', 'version': 1},
    }
    with open(os.path.join(folder, 'Contents.json'), 'w') as f:
        json.dump(contents, f, indent=2)
        f.write('\n')


rendered = {
    theme: render(f'icon_{theme}', full_icon_svg(theme))
    for theme in THEMES
}
background = render('bg', plain_svg(THEMES[DEFAULT_ICON][0]))
launch_light = render(
    'launch_light',
    art_layer_svg(THEMES['daylight'][1], THEMES['daylight'][2], 0.86),
)
launch_dark = render(
    'launch_dark',
    art_layer_svg(THEMES['midnight'][1], THEMES['midnight'][2], 0.86),
)

# iOS: AppIcon is Sunset; the other three paper themes are user-selectable.
assets = os.path.join(ROOT, 'ios/Runner/Assets.xcassets')
appicon = os.path.join(assets, 'AppIcon.appiconset')
write_appicon_set(appicon, 'AppIcon.png', rendered[DEFAULT_ICON])
for stale in ('AppIcon-dark.png', 'AppIcon-tinted.png'):
    stale_path = os.path.join(appicon, stale)
    if os.path.exists(stale_path):
        os.remove(stale_path)
for theme, set_name in ALTERNATE_ICONS.items():
    folder = os.path.join(assets, f'{set_name}.appiconset')
    write_appicon_set(folder, f'{set_name}.png', rendered[theme])

launch = os.path.join(assets, 'LaunchImage.imageset')
for suffix, size in [('', 168), ('@2x', 336), ('@3x', 504)]:
    save_rgba(launch_light, os.path.join(launch, f'LaunchImage{suffix}.png'), size)
    save_rgba(launch_dark, os.path.join(launch, f'LaunchImage-dark{suffix}.png'), size)

# Android: Sunset default adaptive + legacy icons, white monochrome/stat art.
res = os.path.join(ROOT, 'android/app/src/main/res')
density = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
fg_height = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}
bg_size = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}
foreground = render(
    'foreground',
    art_layer_svg(THEMES[DEFAULT_ICON][1], THEMES[DEFAULT_ICON][2], 0.7245),
)
monochrome = render(
    'monochrome', art_layer_svg('#FFFFFF', '#FFFFFF', 0.7245))
for d, s in density.items():
    p = os.path.join(res, 'mipmap-' + d)
    save_opaque(rendered[DEFAULT_ICON], os.path.join(p, 'ic_launcher.png'), s)
    save_rgba(foreground, os.path.join(p, 'ic_launcher_foreground.png'), fg_height[d])
    save_rgba(monochrome, os.path.join(p, 'ic_launcher_monochrome.png'), fg_height[d])
    save_opaque(background, os.path.join(p, 'ic_launcher_background.png'), bg_size[d])

images = os.path.join(ROOT, 'assets/images')
os.makedirs(images, exist_ok=True)
save_opaque(rendered[DEFAULT_ICON], os.path.join(images, 'cover.png'), 1024)
previews = os.path.join(images, 'app_icons')
os.makedirs(previews, exist_ok=True)
for theme, image in rendered.items():
    save_opaque(image, os.path.join(previews, f'{theme}.png'), 128)

stat = render('stat', art_layer_svg('#FFFFFF', '#FFFFFF', 0.92))
stat_sizes = {'mdpi': 24, 'hdpi': 36, 'xhdpi': 48, 'xxhdpi': 72, 'xxxhdpi': 96}
for d, size in stat_sizes.items():
    folder = os.path.join(res, 'drawable-' + d)
    os.makedirs(folder, exist_ok=True)
    save_rgba(stat, os.path.join(folder, 'ic_stat_waraq.png'), size)

print('icons regenerated')
