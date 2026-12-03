#!/usr/bin/env python3
"""Genera el icono de la app (Android) y los archivos del logo.

Diseño: un anillo de progreso abierto arriba (el contador) del que brota una
hoja (la comida). Juntos se leen como una manzana. Fondo violeta (el color
principal de la app, #6200EE, en degradado), anillo amarillo → naranja → rosa
y hoja verde lima: colores complementarios que destacan a cualquier tamaño.

Todo sale de la geometría y los colores de este archivo; los PNG y SVG
generados no se editan a mano. Para cambiar el icono, tocar las constantes y
volver a ejecutar:

    python3 tool/icono/generar_icono.py

Requiere Pillow y numpy (pip install pillow numpy).

Escribe:
  - android/app/src/main/res/mipmap-*/ic_launcher.png: icono clásico
    (Android 7), cuadrado redondeado.
  - android/app/src/main/res/mipmap-*/ic_launcher_adaptive_back.png,
    ic_launcher_adaptive_fore.png e ic_launcher_monochrome.png: capas del
    icono adaptativo (Android 8+) y del icono temático (Android 13+), que
    declara mipmap-anydpi-v26/ic_launcher.xml.
  - docs/marca/icono.svg y docs/marca/icono_1024.png: el icono completo.
  - docs/marca/simbolo.svg: anillo y hoja sin fondo.
  - docs/marca/icono_play_512.png: icono de la ficha de Google Play (cuadrado
    sin transparencia; Play redondea las esquinas).

Coordenadas: el motivo se dibuja en «unidades de diseño» con el centro del
anillo en el origen (y hacia abajo). Para los iconos se usa el espacio «dp» del
icono adaptativo: el lienzo mide 108 dp, la parte visible 72 dp y la zona
segura es un círculo de 66 dp. El motivo se centra y se escala para que ningún
punto quede a más de RADIO_MAX_DP del centro; el icono completo es la parte
visible (72 dp), así que se ve igual que el adaptativo recortado en cuadrado.
"""

import math
import os

import numpy as np
from PIL import Image, ImageDraw

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RES = os.path.join(RAIZ, 'android', 'app', 'src', 'main', 'res')
MARCA = os.path.join(RAIZ, 'docs', 'marca')

# ── Colores ─────────────────────────────────────────────────────────────
FONDO = ('#7B2FF7', '#4A12D6')  # arriba-izquierda → abajo-derecha
ANILLO = ('#FFD43B', '#FF8A1F', '#FF3D7F')  # derecha → izquierda
HOJA = ('#22D67E', '#C6FF4D')  # base → punta
MONOCROMO = '#FFFFFF'

# ── Geometría (unidades de diseño) ──────────────────────────────────────
RADIO = 118  # radio del anillo (línea central)
GROSOR = 50  # grosor del trazo, con extremos redondeados
HUECO = 30  # medio ángulo del hueco superior, en grados desde las 12
HOJA_BASE = (-4.0, -RADIO + 2.0)  # arranca en el hueco del anillo
HOJA_ANGULO = 36  # inclinación desde la vertical, en sentido horario
HOJA_LARGO = 128
# Puntos de control de los dos lados de la hoja, en fracciones del largo, con
# la base en (0, 0) y la punta en (0, -1): lado derecho (base → punta) y lado
# izquierdo (punta → base).
HOJA_DERECHA = ((0.36, -0.30), (0.30, -0.70))
HOJA_IZQUIERDA = ((-0.12, -0.70), (-0.20, -0.28))

# ── Encaje en el icono (dp) ─────────────────────────────────────────────
RADIO_MAX_DP = 30.0  # dentro del círculo seguro de 66 dp, con margen
VISIBLE_DP = 72.0  # lado de la parte visible del icono adaptativo
LIENZO_DP = 108.0  # lado del lienzo del icono adaptativo
ESQUINA = 0.225  # radio de las esquinas del icono completo (fracción del lado)
LEGACY_MARGEN_DP = 48.0 / 44.0  # icono clásico: 44 dp de dibujo en 48 dp

DENSIDADES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
MAESTRO = 2048  # resolución de trabajo; después se reduce a cada tamaño


# ── Geometría ───────────────────────────────────────────────────────────

def punto(r, grados):
    """Punto del círculo de radio r, en grados desde las 12 en sentido horario."""
    a = math.radians(grados)
    return (r * math.sin(a), -r * math.cos(a))


def _bezier(p0, p1, p2, p3, n):
    t = np.linspace(0.0, 1.0, n)[:, None]
    p0, p1, p2, p3 = (np.array(p) for p in (p0, p1, p2, p3))
    return ((1 - t) ** 3) * p0 + 3 * ((1 - t) ** 2) * t * p1 \
        + 3 * (1 - t) * t ** 2 * p2 + t ** 3 * p3


def hoja_tramos():
    """Los dos tramos cúbicos de la hoja (lado derecho y lado izquierdo)."""
    largo = HOJA_LARGO
    local = [(0, 0), *HOJA_DERECHA, (0, -1), *HOJA_IZQUIERDA, (0, 0)]
    local = [(x * largo, y * largo) for x, y in local]
    a = math.radians(HOJA_ANGULO)
    c, s = math.cos(a), math.sin(a)
    bx, by = HOJA_BASE
    p = [(bx + x * c - y * s, by + x * s + y * c) for x, y in local]
    return [p[0:4], p[3:7]]


def hoja_punta():
    return hoja_tramos()[0][3]


def hoja_poligono(n=200):
    a, b = hoja_tramos()
    return np.vstack([_bezier(*a, n), _bezier(*b, n)[1:]])


def contorno_motivo():
    """Puntos del borde exterior del motivo (para centrarlo y escalarlo)."""
    ext = RADIO + GROSOR / 2
    angulos = np.radians(np.linspace(0, 360, 721))
    anillo = np.stack([ext * np.sin(angulos), -ext * np.cos(angulos)], axis=1)
    return np.vstack([anillo, hoja_poligono()])


def encaje():
    """Centro del motivo (unidades de diseño) y escala (dp por unidad)."""
    pts = contorno_motivo()
    centro = (pts.min(axis=0) + pts.max(axis=0)) / 2
    radio = np.sqrt(((pts - centro) ** 2).sum(axis=1)).max()
    return centro, RADIO_MAX_DP / radio


def holgura_hoja():
    """Distancia (unidades de diseño) entre la hoja y el anillo."""
    hoja = hoja_poligono()
    return float(_distancia_anillo(hoja[:, 0], hoja[:, 1]).min() - GROSOR / 2)


# ── Rasterizado ─────────────────────────────────────────────────────────

def _rgb(hexa):
    return np.array([int(hexa[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255


def _degradado(x, y, p1, p2, colores):
    """Degradado lineal (interpolado en sRGB, como en SVG)."""
    dx, dy = p2[0] - p1[0], p2[1] - p1[1]
    t = ((x - p1[0]) * dx + (y - p1[1]) * dy) / (dx * dx + dy * dy)
    t = np.clip(t, 0, 1) * (len(colores) - 1)
    i = np.minimum(t.astype(np.int32), len(colores) - 2)
    f = (t - i)[..., None]
    tabla = np.stack([_rgb(c) for c in colores])
    return tabla[i] * (1 - f) + tabla[i + 1] * f


def _distancia_anillo(x, y):
    """Distancia a la línea central del arco abierto (sin el hueco)."""
    ang = np.degrees(np.arctan2(x, -y)) % 360
    en_arco = (ang >= HUECO) & (ang <= 360 - HUECO)
    d_arco = np.abs(np.hypot(x, y) - RADIO)
    (x0, y0), (x1, y1) = punto(RADIO, HUECO), punto(RADIO, 360 - HUECO)
    d_ext = np.minimum(np.hypot(x - x0, y - y0), np.hypot(x - x1, y - y1))
    return np.where(en_arco, d_arco, d_ext)


def _cobertura(distancia_borde, pixel):
    """Antialiasing analítico: distancia con signo al borde (negativa dentro)."""
    return np.clip(0.5 - distancia_borde / pixel, 0, 1).astype(np.float32)


class Lienzo:
    """Lienzo cuadrado que cubre [-medio, medio] dp en los dos ejes."""

    def __init__(self, medio_dp, n=MAESTRO):
        self.medio, self.n = medio_dp, n
        self.centro, self.escala = encaje()
        c = (np.arange(n, dtype=np.float32) + 0.5) / n * 2 * medio_dp - medio_dp
        self.xdp, self.ydp = np.meshgrid(c, c)
        self.pixel_dp = 2 * medio_dp / n
        # Coordenadas de diseño de cada píxel.
        self.x = self.xdp / self.escala + self.centro[0]
        self.y = self.ydp / self.escala + self.centro[1]
        self.color = np.zeros((n, n, 3), np.float32)  # premultiplicado
        self.alfa = np.zeros((n, n), np.float32)

    def _pintar(self, alfa, rgb):
        a = alfa[..., None]
        self.color = rgb * a + self.color * (1 - a)
        self.alfa = alfa + self.alfa * (1 - alfa)

    def fondo(self, redondeado=False):
        rgb = _degradado(self.xdp, self.ydp, (-36, -36), (36, 36), FONDO)
        if redondeado:
            medio = VISIBLE_DP / 2
            r = ESQUINA * VISIBLE_DP
            qx = np.abs(self.xdp) - (medio - r)
            qy = np.abs(self.ydp) - (medio - r)
            d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) \
                + np.minimum(np.maximum(qx, qy), 0) - r
            alfa = _cobertura(d, self.pixel_dp)
        else:
            alfa = np.ones_like(self.xdp)
        self._pintar(alfa, rgb)

    def motivo(self, monocromo=None):
        pixel = self.pixel_dp / self.escala
        anillo = _cobertura(_distancia_anillo(self.x, self.y) - GROSOR / 2, pixel)
        hoja = self._mascara_hoja()
        if monocromo:
            rgb = np.broadcast_to(_rgb(monocromo), self.color.shape)
            self._pintar(np.maximum(anillo, hoja), rgb)
            return
        self._pintar(anillo, _degradado(self.x, self.y, (RADIO, 0), (-RADIO, 0), ANILLO))
        self._pintar(hoja, _degradado(self.x, self.y, HOJA_BASE, hoja_punta(), HOJA))

    def _mascara_hoja(self, sobremuestreo=4):
        """Polígono de la hoja dibujado a 4× y reducido (antialiasing)."""
        n = self.n * sobremuestreo
        pts = (hoja_poligono() - self.centro) * self.escala  # dp
        pts = (pts + self.medio) / (2 * self.medio) * n
        img = Image.new('L', (n, n), 0)
        ImageDraw.Draw(img).polygon([tuple(p) for p in pts], fill=255)
        img = img.resize((self.n, self.n), Image.BOX)
        return np.asarray(img, np.float32) / 255

    def imagen(self):
        a = np.maximum(self.alfa, 1e-6)[..., None]
        rgb = np.where(self.alfa[..., None] > 0, self.color / a, 0)
        rgba = np.dstack([rgb, self.alfa])
        return Image.fromarray(np.round(rgba * 255).astype(np.uint8), 'RGBA')


def reducir(img, lado, opaco=False):
    """Reduce con promedio de área y alfa premultiplicado (sin halos)."""
    out = img.convert('RGBa').resize((lado, lado), Image.BOX).convert('RGBA')
    return out.convert('RGB') if opaco else out


def guardar_png(img, ruta):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    img.save(ruta, optimize=True)
    print('  ' + os.path.relpath(ruta, RAIZ))


# ── SVG ─────────────────────────────────────────────────────────────────

def _f(v):
    texto = f'{v:.2f}'.rstrip('0').rstrip('.')
    return '0' if texto == '-0' else texto


def _p(p):
    return f'{_f(p[0])} {_f(p[1])}'


def _stops(colores):
    paso = len(colores) - 1
    return ''.join(f'<stop offset="{_f(i / paso)}" stop-color="{c}"/>'
                   for i, c in enumerate(colores))


def svg_motivo():
    """Definiciones y trazos del motivo, en unidades de diseño."""
    (x0, y0), (x1, y1) = punto(RADIO, HUECO), punto(RADIO, 360 - HUECO)
    a, b = hoja_tramos()
    punta = hoja_punta()
    defs = (
        f'<linearGradient id="anillo" gradientUnits="userSpaceOnUse" '
        f'x1="{RADIO}" y1="0" x2="{-RADIO}" y2="0">{_stops(ANILLO)}</linearGradient>'
        f'<linearGradient id="hoja" gradientUnits="userSpaceOnUse" '
        f'x1="{_f(HOJA_BASE[0])}" y1="{_f(HOJA_BASE[1])}" '
        f'x2="{_f(punta[0])}" y2="{_f(punta[1])}">{_stops(HOJA)}</linearGradient>')
    cuerpo = (
        f'<path d="M{_p((x0, y0))}A{RADIO} {RADIO} 0 1 1 {_p((x1, y1))}" '
        f'fill="none" stroke="url(#anillo)" stroke-width="{GROSOR}" '
        f'stroke-linecap="round"/>'
        f'<path d="M{_p(a[0])}C{_p(a[1])} {_p(a[2])} {_p(a[3])}'
        f'C{_p(b[1])} {_p(b[2])} {_p(b[3])}Z" fill="url(#hoja)"/>')
    return defs, cuerpo


def svg_icono():
    defs, cuerpo = svg_motivo()
    centro, escala = encaje()
    m = VISIBLE_DP / 2
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{_f(-m)} {_f(-m)} '
        f'{_f(VISIBLE_DP)} {_f(VISIBLE_DP)}" width="1024" height="1024">'
        f'<defs><linearGradient id="fondo" gradientUnits="userSpaceOnUse" '
        f'x1="-36" y1="-36" x2="36" y2="36">{_stops(FONDO)}</linearGradient>'
        f'{defs}</defs>'
        f'<rect x="{_f(-m)}" y="{_f(-m)}" width="{_f(VISIBLE_DP)}" '
        f'height="{_f(VISIBLE_DP)}" rx="{_f(ESQUINA * VISIBLE_DP)}" fill="url(#fondo)"/>'
        f'<g transform="scale({escala:.6f}) translate({_f(-centro[0])} {_f(-centro[1])})">'
        f'{cuerpo}</g></svg>\n')


def svg_simbolo():
    defs, cuerpo = svg_motivo()
    pts = contorno_motivo()
    margen = 8
    x0, y0 = pts.min(axis=0) - margen
    x1, y1 = pts.max(axis=0) + margen
    ancho, alto = x1 - x0, y1 - y0
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{_f(x0)} {_f(y0)} '
        f'{_f(ancho)} {_f(alto)}" width="{round(ancho * 2)}" height="{round(alto * 2)}">'
        f'<defs>{defs}</defs>{cuerpo}</svg>\n')


def guardar_texto(texto, ruta):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    with open(ruta, 'w', encoding='utf-8') as f:
        f.write(texto)
    print('  ' + os.path.relpath(ruta, RAIZ))


# ── Salida ──────────────────────────────────────────────────────────────

def main():
    holgura = holgura_hoja()
    centro, escala = encaje()
    print(f'Escala {escala:.4f} dp/unidad; anillo de {2 * (RADIO + GROSOR / 2) * escala:.1f} dp; '
          f'holgura hoja-anillo {holgura:.1f} unidades')

    print('Logo:')
    guardar_texto(svg_icono(), os.path.join(MARCA, 'icono.svg'))
    guardar_texto(svg_simbolo(), os.path.join(MARCA, 'simbolo.svg'))

    completo = Lienzo(VISIBLE_DP / 2)
    completo.fondo(redondeado=True)
    completo.motivo()
    guardar_png(reducir(completo.imagen(), 1024), os.path.join(MARCA, 'icono_1024.png'))

    play = Lienzo(VISIBLE_DP / 2)
    play.fondo()
    play.motivo()
    guardar_png(reducir(play.imagen(), 512, opaco=True),
                os.path.join(MARCA, 'icono_play_512.png'))

    clasico = Lienzo(VISIBLE_DP / 2 * LEGACY_MARGEN_DP)
    clasico.fondo(redondeado=True)
    clasico.motivo()

    fondo = Lienzo(LIENZO_DP / 2)
    fondo.fondo()
    frente = Lienzo(LIENZO_DP / 2)
    frente.motivo()
    mono = Lienzo(LIENZO_DP / 2)
    mono.motivo(monocromo=MONOCROMO)

    print('Android:')
    capas = [(clasico, 'ic_launcher', 48, False),
             (fondo, 'ic_launcher_adaptive_back', 108, True),
             (frente, 'ic_launcher_adaptive_fore', 108, False),
             (mono, 'ic_launcher_monochrome', 108, False)]
    for lienzo, nombre, dp, opaco in capas:
        img = lienzo.imagen()
        for densidad, factor in DENSIDADES.items():
            ruta = os.path.join(RES, f'mipmap-{densidad}', f'{nombre}.png')
            guardar_png(reducir(img, round(dp * factor), opaco), ruta)


if __name__ == '__main__':
    main()
