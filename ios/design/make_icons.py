# Иконки Dália для iOS: 5 вариантов по эскизам «Иконки Dália» (Розетта, Эмаль, Арка, Кобальт, Шафран).
# Рисуются векторно, затем rsvg-convert → PNG 1024×1024 без прозрачности.
import math, subprocess, sys, os
S = 1024; C = S / 2
def rot(deg): return f'rotate({deg} {C} {C})'
def leaf(cx, top, bottom, w):
    # миндалевидный лепесток от bottom (ближе к центру) до top
    mid = (top + bottom) / 2
    return (f'M{cx},{bottom} C{cx-w},{mid+(bottom-mid)*0.35} {cx-w},{mid-(mid-top)*0.35} {cx},{top} '
            f'C{cx+w},{mid-(mid-top)*0.35} {cx+w},{mid+(bottom-mid)*0.35} {cx},{bottom} Z')
def star(n, r1, r2, cx=C, cy=C, a0=-90):
    pts = []
    for i in range(2 * n):
        r = r1 if i % 2 == 0 else r2
        a = math.radians(a0 + i * 180 / n)
        pts.append(f'{cx + r*math.cos(a):.1f},{cy + r*math.sin(a):.1f}')
    return 'M' + ' L'.join(pts) + ' Z'
def svg(body, defs=''):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}"><defs>{defs}</defs>{body}</svg>'
def grad(id, a, b):
    return f'<linearGradient id="{id}" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>'

G, MINT, GOLD = '#2F6252', '#B2D3C0', '#ECC77D'
icons = {}

# 1. Розетта (основная)
b = f'<rect width="{S}" height="{S}" fill="url(#bg)"/>'
b += ''.join(f'<circle cx="{C}" cy="{C-250}" r="92" fill="{MINT}" opacity=".45" transform="{rot(22.5+45*i)}"/>' for i in range(8))
for i in range(8):
    b += f'<path d="{leaf(C, C-330, C-78, 92)} {leaf(C, C-282, C-128, 44)}" fill="{G}" fill-rule="evenodd" transform="{rot(45*i)}"/>'
b += f'<path d="{star(8, 92, 62)}" fill="{GOLD}"/><path d="{star(8, 92, 62)}" fill="none" stroke="#D2A85A" stroke-width="6"/>'
icons['AppIcon'] = svg(b, grad('bg', '#FDFBF6', '#F0E9DB'))

# 2. Эмаль
b = f'<rect width="{S}" height="{S}" fill="url(#bg)"/>'
outer = star(8, 330, 210)
b += f'<path d="{outer}" fill="#1F4A3D" stroke="{GOLD}" stroke-width="18" stroke-linejoin="round"/>'
shades = ['#7FC3A8', '#B2D3C0', '#5FA88C', '#9CCFB8']
for i in range(8):
    a = math.radians(-90 + 45 * i); a2 = math.radians(-90 + 45 * i + 22.5); a3 = math.radians(-90 + 45 * i - 22.5)
    p = [(C + 300*math.cos(a), C + 300*math.sin(a)), (C + 175*math.cos(a2), C + 175*math.sin(a2)), (C + 95*math.cos(a), C + 95*math.sin(a)), (C + 175*math.cos(a3), C + 175*math.sin(a3))]
    b += '<path d="M' + ' L'.join(f'{x:.1f},{y:.1f}' for x, y in p) + f' Z" fill="{shades[i%4]}" stroke="#E7F2EC" stroke-width="5" stroke-linejoin="round"/>'
b += f'<path d="{star(4, 120, 38, a0=-90)}" fill="#F6E2B3"/><path d="{star(4, 80, 26, a0=-45)}" fill="{GOLD}" opacity=".85"/>'
icons['Enamel'] = svg(b, grad('bg', '#2F6252', '#163A2F'))

# 3. Арка
b = f'<rect width="{S}" height="{S}" fill="url(#bg)"/>'
arch = f'M{C-260},{C+300} L{C-260},{C-40} C{C-260},{C-200} {C-120},{C-280} {C},{C-360} C{C+120},{C-280} {C+260},{C-200} {C+260},{C-40} L{C+260},{C+300} Z'
inner = f'M{C-200},{C+250} L{C-200},{C-30} C{C-200},{C-160} {C-90},{C-230} {C},{C-290} C{C+90},{C-230} {C+200},{C-160} {C+200},{C-30} L{C+200},{C+250} Z'
b += f'<path d="{arch}" fill="{G}"/><path d="{inner}" fill="#F7F5E6"/>'
b += f'<clipPath id="ci"><path d="{inner}"/></clipPath>'
b += f'<g clip-path="url(#ci)"><path d="M{C-220},{C+260} L{C-220},{C+150} Q{C-90},{C+60} {C},{C+170} Q{C+90},{C+60} {C+220},{C+150} L{C+220},{C+260} Z" fill="{MINT}"/>'
b += f'<path d="M{C-110},{C+260} L{C},{C+190} L{C+110},{C+260} Z" fill="#F7F5E6"/></g>'
b += f'<path d="{star(4, 112, 26, cy=C-40)}" fill="#D9A94E"/>'
icons['Arch'] = svg(b, grad('bg', '#F8F6E4', '#E4EAD2'))

# 4. Кобальт
b = f'<rect width="{S}" height="{S}" fill="url(#bg)"/>'
for i in range(4):
    b += f'<path d="{leaf(C, C-110, C-330, 0)}" fill="none" transform="{rot(45+90*i)}"/>'
    b += f'<g transform="{rot(45+90*i)}"><path d="M{C-48},{C-118} C{C-110},{C-170} {C-60},{C-232} {C},{C-196} C{C+60},{C-232} {C+110},{C-170} {C+48},{C-118} Z" fill="#8FB8D8"/><circle cx="{C}" cy="{C-176}" r="20" fill="#24476F"/></g>'
for i in range(4):
    b += f'<path d="{leaf(C, C-345, C-62, 92)} {leaf(C, C-285, C-130, 40)}" fill="#F6EFDF" fill-rule="evenodd" transform="{rot(90*i)}"/>'
    b += f'<path d="{leaf(C, C-285, C-130, 40)}" fill="#6E9CC8" transform="{rot(90*i)}"/>'
b += f'<circle cx="{C}" cy="{C}" r="46" fill="#F6EFDF"/><circle cx="{C}" cy="{C}" r="30" fill="{GOLD}"/>'
icons['Cobalt'] = svg(b, grad('bg', '#4677AC', '#1E3F6B'))

# 5. Шафран
b = f'<rect width="{S}" height="{S}" fill="url(#bg)"/>'
for i in range(6):
    b += f'<path d="{leaf(C, C-345, C-40, 165)}" fill="#B9493B" transform="{rot(60*i)}"/>'
for i in range(6):
    b += f'<path d="{leaf(C, C-300, C-70, 92)}" fill="#E8A863" transform="{rot(60*i+30)}" opacity=".95"/>'
    b += f'<path d="{leaf(C, C-290, C-120, 52)}" fill="#F3C98C" transform="{rot(60*i)}"/>'
b += f'<circle cx="{C}" cy="{C}" r="62" fill="#F6E3C6"/><circle cx="{C}" cy="{C}" r="46" fill="{G}"/><circle cx="{C}" cy="{C}" r="22" fill="#F3D9A4"/>'
icons['Saffron'] = svg(b, grad('bg', '#FCE7D2', '#EDB38D'))

os.makedirs('icons', exist_ok=True)
for name, s in icons.items():
    open(f'icons/{name}.svg', 'w').write(s)
    subprocess.run(['rsvg-convert', '-w', '1024', '-h', '1024', f'icons/{name}.svg', '-o', f'icons/{name}-a.png'], check=True)
    subprocess.run(['convert', f'icons/{name}-a.png', '-background', 'white', '-alpha', 'remove', '-alpha', 'off', f'icons/{name}.png'], check=True)
    os.remove(f'icons/{name}-a.png')
print('ok')
