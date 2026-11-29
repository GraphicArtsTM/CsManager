"""Рендер дерева UI из эмулятора Roblox в PNG (приблизительная вёрстка).
Использование: python3 -I tests/render_harness.py tests/test_screens.lua <папка_вывода>"""
import os
import sys

import lupa.lua51 as L
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import harness  # noqa: E402

OUT = sys.argv[2] if len(sys.argv) > 2 else 'screens'
FONT_REG = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
FONT_BOLD = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
_fonts = {}
SCALE = 1


def font(size, bold):
    key = (int(size), bold)
    if key not in _fonts:
        _fonts[key] = ImageFont.truetype(FONT_BOLD if bold else FONT_REG, max(6, int(size * 0.92)))
    return _fonts[key]


EMOJI_FONT = '/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf'
_emoji_font = None
_emoji_cache = {}


def is_emoji(ch):
    cp = ord(ch)
    return cp >= 0x1F000 or cp in (0xFE0F, 0x200D, 0x2694, 0x26A1, 0x2B50, 0x2604, 0x2744, 0x270A, 0x2708, 0x2615, 0x2699, 0x265F, 0x2709, 0x26FA, 0x26A0)


def emoji_img(cluster, size):
    global _emoji_font
    key = (cluster, int(size))
    if key in _emoji_cache:
        return _emoji_cache[key]
    if _emoji_font is None:
        _emoji_font = ImageFont.truetype(EMOJI_FONT, 109)
    im = Image.new('RGBA', (136, 128), (0, 0, 0, 0))
    try:
        ImageDraw.Draw(im).text((0, 0), cluster, font=_emoji_font, embedded_color=True)
    except Exception:
        pass
    bbox = im.getbbox()
    if bbox:
        im = im.crop(bbox)
    sz = max(4, int(size))
    im = im.resize((sz, sz), Image.LANCZOS)
    _emoji_cache[key] = im
    return im


def split_runs(text):
    runs, cur, emo = [], '', None
    for ch in text:
        e = is_emoji(ch)
        if ch in ('\ufe0f', '\u200d') and emo:
            cur += ch
            continue
        if emo is None or e == emo:
            cur += ch
            emo = e
        else:
            runs.append((cur, emo))
            cur, emo = ch, e
    if cur:
        runs.append((cur, emo))
    return runs


def draw_text_runs(layer, x, y, text, f, fill, size):
    d = ImageDraw.Draw(layer)
    for run, emo in split_runs(text):
        if emo:
            # каждый символ-эмодзи (с модификаторами) отдельно
            clusters, cur = [], ''
            for ch in run:
                if ch in ('\ufe0f', '\u200d') or (cur and cur[-1] == '\u200d'):
                    cur += ch
                else:
                    if cur:
                        clusters.append(cur)
                    cur = ch
            if cur:
                clusters.append(cur)
            for cl in clusters:
                im = emoji_img(cl, size)
                layer.alpha_composite(im, (int(x), int(y + size * 0.08)))
                x += size * 1.1
        else:
            d.text((x, y), run, font=f, fill=fill)
            x += d.textlength(run, font=f)


def text_width(draw, text, f, size):
    w = 0
    for run, emo in split_runs(text):
        w += (len([c for c in run if c not in ('\ufe0f', '\u200d')]) * size * 1.1) if emo else draw.textlength(run, font=f)
    return w


def prop(node, name, default=None):
    v = node['props'][name] if name in node['props'] else None
    return default if v is None else v


def color(c, default=(163, 162, 165)):
    if c is None:
        return default
    return (int(c['R'] * 255), int(c['G'] * 255), int(c['B'] * 255))


def udim2(u):
    if u is None:
        return (0, 0, 0, 0)
    return (u['xs'], u['xo'], u['ys'], u['yo'])


def child_of(node, cls):
    for c in node['children']:
        if c['class'] == cls and c['props'].get('Enabled', True) is not False:
            return c
    return None


def fill_shape(img, rect, vis, rgb, alpha, node):
    """Фон с учётом UICorner, UIGradient и UIStroke."""
    x1, y1, x2, y2 = rect
    w, h = int(round(x2 - x1)), int(round(y2 - y1))
    if w <= 0 or h <= 0:
        return
    corner = child_of(node, 'UICorner')
    grad = child_of(node, 'UIGradient')
    stroke = child_of(node, 'UIStroke')
    if stroke and node['class'] != 'Frame' and 'Border' not in str(stroke['props'].get('ApplyStrokeMode', '')):
        stroke = None  # у текстовых элементов обводка по умолчанию обводит текст
    if not corner and not grad and not stroke:
        blend(img, vis, rgb, alpha)
        return
    radius = 0
    if corner:
        cr = corner['props'].get('CornerRadius') or {'Scale': 0, 'Offset': 8}
        radius = int(min(w, h) * (cr.get('Scale') or 0) + (cr.get('Offset') or 0))
        radius = max(0, min(radius, min(w, h) // 2))
    layer = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    mask = Image.new('L', (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, w - 1, h - 1], radius=radius, fill=255)
    if alpha > 0:
        if grad and (isinstance(grad['props'].get('Color'), dict) or isinstance(grad['props'].get('Transparency'), dict)):
            seq = grad['props'].get('Color') if isinstance(grad['props'].get('Color'), dict) else {}
            c0 = color(seq.get('c0'), (255, 255, 255))
            c1 = color(seq.get('c1'), c0)
            rot = (grad['props'].get('Rotation') or 0) % 360
            tseq = grad['props'].get('Transparency')
            t0 = t1 = 0
            if isinstance(tseq, dict):
                t0, t1 = tseq.get('n0') or 0, tseq.get('n1') or 0
            # градиент умножается на цвет фона (как в Roblox)
            gimg = Image.new('RGBA', (w, h))
            vertical = 45 < rot < 135 or 225 < rot < 315
            n = h if vertical else w
            rev = 135 <= rot < 315
            px = gimg.load()
            for i in range(n):
                t = i / max(1, n - 1)
                if rev:
                    t = 1 - t
                c = tuple(int(rgb[k] * (c0[k] + (c1[k] - c0[k]) * t) / 255) for k in range(3))
                a = int(255 * alpha * (1 - (t0 + (t1 - t0) * t)))
                if vertical:
                    for x in range(w):
                        px[x, i] = c + (a,)
                else:
                    for y in range(h):
                        px[i, y] = c + (a,)
            layer.paste(gimg, (0, 0), mask)
        else:
            solid = Image.new('RGBA', (w, h), rgb + (int(255 * alpha),))
            layer.paste(solid, (0, 0), mask)
    if stroke:
        sp = stroke['props']
        sc = color(sp.get('Color'), (0, 0, 0))
        st = sp.get('Transparency') or 0
        th = max(1, int(round(sp.get('Thickness') or 1)))
        ImageDraw.Draw(layer).rounded_rectangle([0, 0, w - 1, h - 1], radius=radius, outline=sc + (int(255 * (1 - st)),), width=th)
    # обрезка по видимой области
    vx1, vy1, vx2, vy2 = [int(round(v)) for v in vis]
    ox, oy = int(round(x1)), int(round(y1))
    if vx2 <= vx1 or vy2 <= vy1:
        return
    crop = layer.crop((vx1 - ox, vy1 - oy, vx2 - ox, vy2 - oy))
    img.alpha_composite(crop, (max(0, vx1), max(0, vy1)))


def blend(img, rect, rgb, alpha):
    x1, y1, x2, y2 = [int(round(v)) for v in rect]
    if x2 <= x1 or y2 <= y1:
        return
    overlay = Image.new('RGBA', (x2 - x1, y2 - y1), rgb + (int(255 * alpha),))
    img.alpha_composite(overlay, (max(0, x1), max(0, y1)) if x1 >= 0 and y1 >= 0 else (0, 0))


def wrap(draw, text, f, width):
    lines = []
    for para in text.split('\n'):
        words = para.split(' ')
        cur = ''
        for w in words:
            t = (cur + ' ' + w).strip()
            if draw.textlength(t, font=f) <= width or not cur:
                cur = t
            else:
                lines.append(cur)
                cur = w
        lines.append(cur)
    return lines


def render_node(img, draw, node, rect, clip):
    cls = node['class']
    if prop(node, 'Visible', True) is False:
        return
    x1, y1, x2, y2 = rect
    cx1, cy1, cx2, cy2 = clip
    vis = (max(x1, cx1), max(y1, cy1), min(x2, cx2), min(y2, cy2))
    if cls in ('Frame', 'TextLabel', 'TextButton', 'TextBox', 'ScrollingFrame', 'ImageLabel'):
        tr = prop(node, 'BackgroundTransparency', 0)
        if vis[2] > vis[0] and vis[3] > vis[1] and (tr < 1 or child_of(node, 'UIStroke')):
            rgb = color(prop(node, 'BackgroundColor3'))
            rot = prop(node, 'Rotation', 0) or 0
            if abs(rot) > 1 and (y2 - y1) <= 4:
                import math
                cxm, cym = (x1 + x2) / 2, (y1 + y2) / 2
                ln = (x2 - x1) / 2
                dx, dy = math.cos(math.radians(rot)) * ln, math.sin(math.radians(rot)) * ln
                draw.line([(cxm - dx, cym - dy), (cxm + dx, cym + dy)], fill=rgb, width=2)
            else:
                fill_shape(img, rect, vis, rgb, 1 - tr, node)
        text = prop(node, 'Text', '')
        if cls in ('TextLabel', 'TextButton', 'TextBox') and text:
            if prop(node, 'RichText', False):
                import re
                text = re.sub(r'<[^>]+>', '', text)
            ttr = prop(node, 'TextTransparency', 0) or 0
            if ttr < 1:
                size = prop(node, 'TextSize', 14) or 14
                if prop(node, 'TextScaled', False):
                    lim = child_of(node, 'UITextSizeConstraint')
                    mx = (lim['props'].get('MaxTextSize') if lim else None) or 100
                    size = max(6, min(mx, (y2 - y1) * 0.8, (x2 - x1) / max(1, len(text)) * 1.6))
                bold = 'Bold' in str(prop(node, 'Font', ''))
                f = font(size, bold)
                tc = color(prop(node, 'TextColor3'), (27, 42, 53))
                xa = str(prop(node, 'TextXAlignment', 'Center'))
                ya = str(prop(node, 'TextYAlignment', 'Center'))
                if cls == 'TextButton' and prop(node, 'TextXAlignment') is None:
                    xa = 'Center'
                w = max(1, x2 - x1)
                lines = wrap(draw, text, f, w) if prop(node, 'TextWrapped', False) else [text]
                lh = size * 1.15
                th = lh * len(lines)
                if 'Top' in ya:
                    ty = y1
                elif 'Bottom' in ya:
                    ty = y2 - th
                else:
                    ty = y1 + (y2 - y1 - th) / 2
                for i, line in enumerate(lines):
                    if not prop(node, 'TextWrapped', False):
                        while line and draw.textlength(line, font=f) > w + 2 and len(line) > 1:
                            line = line[:-2] + '…'
                    tw = text_width(draw, line, f, size)
                    if 'Left' in xa:
                        tx = x1
                    elif 'Right' in xa:
                        tx = x2 - tw
                    else:
                        tx = x1 + (w - tw) / 2
                    yy = ty + i * lh
                    if yy + lh < cy1 or yy > cy2:
                        continue
                    # обрезка по клипу
                    layer = Image.new('RGBA', img.size, (0, 0, 0, 0))
                    draw_text_runs(layer, tx, yy, line, f, tc + (int(255 * (1 - ttr)),), size)
                    if cx1 > 0 or cy1 > 0 or cx2 < img.size[0] or cy2 < img.size[1]:
                        mask = Image.new('L', img.size, 0)
                        ImageDraw.Draw(mask).rectangle([cx1, cy1, cx2, cy2], fill=255)
                        layer.putalpha(Image.composite(layer.getchannel('A'), Image.new('L', img.size, 0), mask))
                    img.alpha_composite(layer)
    newclip = clip
    if cls == 'ScrollingFrame' or prop(node, 'ClipsDescendants', False):
        newclip = vis
    layout_children(img, draw, node, rect, newclip)


def child_rect(child, rect):
    x1, y1, x2, y2 = rect
    pw, ph = x2 - x1, y2 - y1
    xs, xo, ys, yo = udim2(prop(child, 'Size'))
    w, h = xs * pw + xo, ys * ph + yo
    pxs, pxo, pys, pyo = udim2(prop(child, 'Position'))
    ax = ay = 0
    ap = prop(child, 'AnchorPoint')
    if ap:
        ax, ay = ap['X'], ap['Y']
    x = x1 + pxs * pw + pxo - ax * w
    y = y1 + pys * ph + pyo - ay * h
    return (x, y, x + w, y + h)


def layout_children(img, draw, node, rect, clip):
    children = [c for c in node['children'] if c['class'] not in ('UICorner', 'UIStroke', 'UIPadding', 'UIGradient', 'UIScale', 'UITextSizeConstraint')]
    pad = [c for c in node['children'] if c['class'] == 'UIPadding']
    if pad:
        p = pad[0]['props']
        def off(n):
            u = p.get(n)
            return u['Offset'] if u else 0
        rect = (rect[0] + off('PaddingLeft'), rect[1] + off('PaddingTop'), rect[2] - off('PaddingRight'), rect[3] - off('PaddingBottom'))
    lay = [c for c in children if c['class'] == 'UIListLayout']
    items = [c for c in children if c['class'] != 'UIListLayout']
    if lay:
        padding = (lay[0]['props'].get('Padding') or {'Offset': 0})['Offset']
        horizontal = 'Horizontal' in str(lay[0]['props'].get('FillDirection', ''))
        right = 'Right' in str(lay[0]['props'].get('HorizontalAlignment', ''))
        items = [c for c in items if prop(c, 'Visible', True) is not False]
        items.sort(key=lambda c: (prop(c, 'LayoutOrder', 0) or 0, c['idx']))
        y = rect[1]
        for c in items:
            r = child_rect(c, rect)
            h = r[3] - r[1]
            w = r[2] - r[0]
            if prop(c, 'AutomaticSize') and 'X' in str(prop(c, 'AutomaticSize')) and w < 5:
                w = 220
            if prop(c, 'AutomaticSize') and 'Y' in str(prop(c, 'AutomaticSize')):
                t = prop(c, 'Text', '') or ''
                size = prop(c, 'TextSize', 14) or 14
                lines = max(1, len(wrap(draw, t, font(size, False), max(1, w))))
                h = max(h, lines * size * 1.15)
            x = rect[2] - w if right else rect[0]
            render_node(img, draw, c, (x, y, x + w, y + h), clip)
            y += h + padding
    else:
        items.sort(key=lambda c: (prop(c, 'ZIndex', 1) or 1, c['idx']))
        for c in items:
            render_node(img, draw, c, child_rect(c, rect), clip)


def render(tree, path):
    tree = convert(tree)
    img = Image.new('RGBA', (1280, 720), (12, 14, 18, 255))
    draw = ImageDraw.Draw(img)
    # tree = PlayerGui -> ScreenGui -> [backdrop, stage]
    for gui in tree['children']:
        for c in sorted(gui['children'], key=lambda c: c['idx']):
            if c['class'] in ('Frame',):
                xs, xo, ys, yo = udim2(prop(c, 'Size'))
                if xo == 1280 and yo == 720:
                    render_node(img, draw, c, (0, 0, 1280, 720), (0, 0, 1280, 720))
                else:
                    render_node(img, draw, c, (0, 0, 1280, 720), (0, 0, 1280, 720))
    os.makedirs(os.path.dirname(path) or '.', exist_ok=True)
    img.convert('RGB').save(path)
    return path


def convert(t):
    """Lua-таблица -> python dict"""
    if t is None:
        return None
    if L.lua_type(t) != 'table':
        return t
    d = {}
    for k, v in t.items():
        d[k] = convert(v)
    if 'children' in d and isinstance(d['children'], dict):
        d['children'] = [d['children'][i] for i in sorted(d['children'])]
    elif 'children' in d and d['children'] is None:
        d['children'] = []
    return d


def main():
    lua = L.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(harness.PRELUDE, harness.find)
    g = lua.globals()
    g.render_png = lambda tree, name: render(tree, os.path.join(OUT, name))
    code = open(sys.argv[1], encoding='utf-8').read()
    lua.execute(code)


if __name__ == '__main__':
    main()
