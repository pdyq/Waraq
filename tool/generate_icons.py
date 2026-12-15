"""Regenerate app icons and launch images from Waraq.svg.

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

EMERALD = dict(
    bg=('#266F53', '#0F4434', '#06241B'),
    glow=('255,224,150', 0.22),
    book=('#FFF8E7', '#E7D4A9'),
    gold=('#FCECAF', '#E5C068', '#B68B2C', '#8A6618'),
    grain_op=0.05,
    shadow=0.40,
    frame='rgba(245,214,140,0.32)',
)
EMERALD_DARK = dict(
    EMERALD,
    bg=('#164A38', '#0A2A20', '#04120D'),
    glow=('255,220,150', 0.16),
    shadow=0.45,
    frame='rgba(245,214,140,0.22)',
)
LAUNCH_LIGHT = dict(
    bg=None,
    glow=None,
    book=('#2B2422', '#141111'),
    gold=('#F2D582', '#D2AA3A', '#A67F1E', '#7E5F12'),
    grain_op=0,
    shadow=0.10,
    frame=None,
)
LAUNCH_DARK = dict(
    bg=None,
    glow=None,
    book=('#F4F1EA', '#DAD5CB'),
    gold=('#FBEAAD', '#E2BC62', '#B58A2E', '#8A6618'),
    grain_op=0,
    shadow=0.40,
    frame=None,
)


def defs_for(t, grain=True):
    parts = []
    if t.get('bg'):
        c1, c2, c3 = t['bg']
        gcol, gop = t['glow']
        parts.append(f'''<radialGradient id="bg" cx="50%" cy="40%" r="82%">
  <stop offset="0" stop-color="{c1}"/><stop offset="0.55" stop-color="{c2}"/><stop offset="1" stop-color="{c3}"/>
</radialGradient>
<radialGradient id="glow" cx="50%" cy="47%" r="42%">
  <stop offset="0" stop-color="rgb({gcol})" stop-opacity="{gop}"/><stop offset="1" stop-color="rgb({gcol})" stop-opacity="0"/>
</radialGradient>''')
    b1, b2 = t['book']
    gold_stops = ''.join(
        f'<stop offset="{o}" stop-color="{c}"/>'
        for o, c in zip((0, 35, 70, 100), t['gold']))
    parts.append(f'''<linearGradient id="gold" x1="0" y1="0" x2="0" y2="1">{gold_stops}</linearGradient>
<linearGradient id="book" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="{b1}"/><stop offset="1" stop-color="{b2}"/>
</linearGradient>
<filter id="shadow" x="-20%" y="-20%" width="140%" height="140%">
  <feDropShadow dx="0" dy="16" stdDeviation="20" flood-color="#000" flood-opacity="{t['shadow']}"/>
</filter>''')
    if grain and t.get('grain_op'):
        parts.append('''<filter id="grain" x="0" y="0" width="100%" height="100%">
  <feTurbulence type="fractalNoise" baseFrequency="0.85" numOctaves="3" seed="11" stitchTiles="stitch" result="n"/>
  <feColorMatrix in="n" type="matrix" values="0 0 0 0 1  0 0 0 0 1  0 0 0 0 1  0.4 0.4 0.4 0 -0.35" result="a"/>
  <feColorMatrix in="a" type="matrix" values="0 0 0 0 1  0 0 0 0 1  0 0 0 0 1  0 0 0 1 0"/>
</filter>''')
    return '<defs>' + '\n'.join(parts) + '</defs>'


def styled_art(t, mono=None, shadow=True):
    body = art_inner
    text_tag = '<g transform="matrix(1, 0, 0, 1, 151, 353)">'
    body = body.replace('fill="#c9a227" fill-opacity="1"', '')
    if mono:
        body = body.replace('fill="#231f20"', f'fill="{mono}"')
        body = body.replace(text_tag, f'<g fill="{mono}">{text_tag}')
    else:
        body = body.replace('fill="#231f20"', 'fill="url(#book)"')
        body = body.replace(text_tag, f'<g fill="url(#gold)">{text_tag}')
    body += '</g>'
    if shadow:
        body = '<g filter="url(#shadow)">' + body + '</g>'
    return body


def frame_for(t):
    c = t.get('frame')
    if not c:
        return ''
    return (f'<rect x="46" y="46" width="676" height="676" rx="150" fill="none" '
            f'stroke="{c}" stroke-width="2.5"/>'
            f'<rect x="58" y="58" width="652" height="652" rx="138" fill="none" '
            f'stroke="{c}" stroke-width="1" opacity="0.6"/>')


def grain_for(t):
    if not t.get('grain_op'):
        return ''
    return (f'<rect x="0" y="0" width="768" height="768" filter="url(#grain)" '
            f'opacity="{t["grain_op"]}" style="mix-blend-mode:soft-light"/>')


def full_icon_svg(t, frame=True, art=True):
    d = defs_for(t, grain=True)
    bg = ''
    if t.get('bg'):
        bg = ('<rect x="-76.8" y="-76.8" width="921.6" height="921.6" fill="url(#bg)"/>'
              '<rect x="-76.8" y="-76.8" width="921.6" height="921.6" fill="url(#glow)"/>')
    body = styled_art(t) if art else ''
    return (head[:-len('</defs>')] + d + '</defs>' + bg + body
            + frame_for(t) + grain_for(t) + '</svg>')


def art_layer_svg(t, scale, mono=None, shadow=True):
    wrap = (f'<g transform="translate(384 384) scale({scale}) '
            f'translate(-384 -{CENTER_Y})">')
    return (head[:-len('</defs>')] + defs_for(t, grain=False) + '</defs>'
            + wrap + styled_art(t, mono=mono, shadow=shadow) + '</g></svg>')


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
    'light': render('light', full_icon_svg(EMERALD)),
    'dark': render('dark', full_icon_svg(EMERALD_DARK)),
    'bg': render('bg', full_icon_svg(EMERALD, frame=False, art=False)),
    'foreground': render('foreground', art_layer_svg(EMERALD, 0.7245)),
    'monochrome': render('monochrome', art_layer_svg(EMERALD, 0.7245, mono='#ffffff', shadow=False)),
    'launch_light': render('launch_light', art_layer_svg(LAUNCH_LIGHT, 0.86)),
    'launch_dark': render('launch_dark', art_layer_svg(LAUNCH_DARK, 0.86)),
}
rendered['tinted'] = ImageOps.grayscale(rendered['light']).convert('RGB')
rendered['stat'] = render(
    'stat', art_layer_svg(EMERALD, 0.92, mono='#ffffff', shadow=False))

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
