# Дополнительные иконки Dália: в пару к цветовым темам + «Полумесяц» и «Каллиграфия».
import math, subprocess, os
exec(open('make_icons.py').read().split("G, MINT, GOLD")[0])  # общие функции: leaf, star, svg, grad, rot

def rosette(bg1, bg2, halo, petal, center, ring, name):
    b = f'<rect width="{S}" height="{S}" fill="url(#bg)"/>'
    b += ''.join(f'<circle cx="{C}" cy="{C-250}" r="92" fill="{halo}" opacity=".45" transform="{rot(22.5+45*i)}"/>' for i in range(8))
    for i in range(8):
        b += f'<path d="{leaf(C, C-330, C-78, 92)} {leaf(C, C-282, C-128, 44)}" fill="{petal}" fill-rule="evenodd" transform="{rot(45*i)}"/>'
    b += f'<path d="{star(8, 92, 62)}" fill="{center}"/><path d="{star(8, 92, 62)}" fill="none" stroke="{ring}" stroke-width="6"/>'
    return svg(b, grad('bg', bg1, bg2))

icons = {
 'Sage':   rosette('#F1F4EC', '#DCE5D3', '#C9D8C2', '#5E7D63', '#E3B96B', '#C99E4F', 'Sage'),
 'Sand':   rosette('#FBF3E7', '#EBD8BC', '#E8D5B5', '#8A5A3B', '#D9A955', '#B98A3C', 'Sand'),
 'Rose':   rosette('#FBF1F3', '#EBD3D9', '#E6CCD3', '#6E4A5E', '#E5BF84', '#C49A5C', 'Rose'),
 'Olive':  rosette('#F6F6EA', '#E1E3C6', '#D6D9B5', '#5B6237', '#D9A441', '#B5852D', 'Olive'),
 'Night':  rosette('#20323D', '#0F1B22', '#2E5266', '#E6C27A', '#B9D2DB', '#8FB3C0', 'Night'),
}
# Полумесяц
b = '<rect width="1024" height="1024" fill="url(#bg)"/>'
b += f'<circle cx="{C-30}" cy="{C}" r="300" fill="#ECC77D"/><circle cx="{C+70}" cy="{C-40}" r="270" fill="url(#bg2)"/>'
b += f'<path d="{star(8, 110, 52, cx=C+150, cy=C+20)}" fill="#ECC77D"/>'
icons['Crescent'] = svg(b, grad('bg', '#2F6252', '#163A2F') + '<linearGradient id="bg2" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#2C5D4E"/><stop offset="1" stop-color="#1A4135"/></linearGradient>')
# Каллиграфия: «داليا»
b = '<rect width="1024" height="1024" fill="url(#bg)"/>'
b += f'<circle cx="{C}" cy="{C}" r="390" fill="none" stroke="#B2D3C0" stroke-width="10"/>'
b += f'<circle cx="{C}" cy="{C}" r="360" fill="none" stroke="#ECC77D" stroke-width="4" stroke-dasharray="6 18"/>'
b += f'<text x="{C}" y="{C+95}" text-anchor="middle" font-family="Amiri" font-weight="bold" font-size="330" fill="#2F6252">داليا</text>'
b += f'<path d="{star(4, 40, 12, cx=C, cy=C-230)}" fill="#D9A94E"/>'
icons['Calligraphy'] = svg(b, grad('bg', '#FDFBF6', '#F0E9DB'))

for name, s in icons.items():
    open(f'icons/{name}.svg', 'w').write(s)
    subprocess.run(['rsvg-convert', '-w', '1024', '-h', '1024', f'icons/{name}.svg', '-o', f'icons/{name}-a.png'], check=True)
    subprocess.run(['convert', f'icons/{name}-a.png', '-background', 'white', '-alpha', 'remove', '-alpha', 'off', f'icons/{name}.png'], check=True)
    os.remove(f'icons/{name}-a.png')
print('ok')
