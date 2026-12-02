"""Fuentes oficiales de composición de alimentos para los generadores.

- CIQUAL 2025 (ANSES): "Anses. 2025. Ciqual French food composition table",
  https://doi.org/10.5281/zenodo.17550133. Criterio de las etiquetas de la UE.
- USDA FoodData Central, SR Legacy (abril de 2018). Dominio público.

Las descargas se comprueban con un sha256 fijado (y el md5 que publica ANSES
para CIQUAL). Ningún valor se escribe a mano: todo se lee de estos archivos.
"""

import csv
import hashlib
import io
import os
import re
import sys
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
import zipfile
from decimal import Decimal

USDA_URL = ('https://fdc.nal.usda.gov/fdc-datasets/'
            'FoodData_Central_sr_legacy_food_csv_2018-04.zip')
USDA_SHA256 = 'b80817294b8850530aaedf2e515c02593b1824f763a0ff356e5c2081643e6fd0'
USDA_PREFIJO = 'FoodData_Central_sr_legacy_food_csv_2018-04/'

CIQUAL_DOI = '10.5281/zenodo.17550133'
CIQUAL_URL = 'https://zenodo.org/api/records/17550133/files/{}/content'
CIQUAL_ARCHIVOS = {
    'alim_2025_11_03.xml': (
        '8e1171d63cee4b6010cfce25dd29243d',
        'e0b1de25b3039028205e9d54a96892e403e1b313c2efeb41180fabe132627478'),
    'compo_2025_11_03.xml': (
        '2da725585946434df320d8041631998b',
        '8c46a9032ece4eab4ffccc9dfcb0c490ec2f416aa664cc1ee013b241c6bdd4af'),
    'const_2025_11_03.xml': (
        'd8f2f25fdacb887bc993a6eeaf80f203',
        '3a231ea3e9836e4ac0b6ff94511e010210b2523d1b8b486c6b29e211066ba3f3'),
}

# Componentes de CIQUAL → clave del repertorio, con el nombre inglés que debe
# tener cada código en const_2025_11_03.xml (se comprueba).
CIQUAL_COMPONENTES = {
    '328': ('kcal', 'Energy, Regulation EU No 1169/2011 (kcal/100g)'),
    '25003': ('proteinas', 'Protein, crude, N x 6.25 (g/100g)'),
    '40000': ('grasas', 'Fat (g/100g)'),
    '40302': ('grasas_saturadas', 'FA saturated (g/100g)'),
    '31000': ('carbohidratos', 'Carbohydrate (g/100g)'),
    '32000': ('azucares', 'Sugars (g/100g)'),
    '34100': ('fibra', 'Fibres (g/100g)'),
    '10004': ('sal', 'Salt (g/100g)'),
}

# Identificadores de nutriente de FoodData Central (nutrient.csv) → clave.
NUTRIENTES = {
    '1008': 'kcal',              # Energy (KCAL)
    '1003': 'proteinas',         # Protein
    '1004': 'grasas',            # Total lipid (fat)
    '1258': 'grasas_saturadas',  # Fatty acids, total saturated
    '1005': 'carbohidratos',     # Carbohydrate, by difference
    '2000': 'azucares',          # Sugars, Total
    '1079': 'fibra',             # Fiber, total dietary
    '1093': 'sodio_mg',          # Sodium, Na (MG)
}

ESENCIALES = ('kcal', 'proteinas', 'grasas', 'carbohidratos')
ORDEN = ('kcal', 'proteinas', 'grasas', 'grasas_saturadas', 'carbohidratos',
         'azucares', 'fibra', 'sal')
ETIQUETAS = {
    'kcal': 'kcal', 'proteinas': 'proteínas', 'grasas': 'grasas',
    'grasas_saturadas': 'grasas saturadas', 'carbohidratos': 'carbohidratos',
    'azucares': 'azúcares', 'fibra': 'fibra', 'sodio_mg': 'sodio (sal)',
    'sal': 'sal',
}


def descargar_url(url, ruta):
    if not os.path.exists(ruta):
        print(f'Descargando {url}', file=sys.stderr)
        with urllib.request.urlopen(url, timeout=600) as r, open(ruta, 'wb') as out:
            out.write(r.read())
    with open(ruta, 'rb') as f:
        return f.read()


def numero(texto):
    d = Decimal(texto)
    if d == d.to_integral_value():
        return int(d)
    return float(d.normalize())


def cargar_usda(cache):
    """SR Legacy (CSV de FoodData Central). Devuelve, por NDB de 5 cifras:
    descripción y FDC ID, nutrientes y porciones (seq_num → (cantidad,
    modificador, gramos))."""
    datos = descargar_url(USDA_URL, os.path.join(cache, os.path.basename(USDA_URL)))
    digest = hashlib.sha256(datos).hexdigest()
    if digest != USDA_SHA256:
        sys.exit(f'ERROR: sha256 de {USDA_URL} = {digest}, se esperaba {USDA_SHA256}')

    def tabla(nombre):
        with zipfile.ZipFile(io.BytesIO(datos)) as z:
            texto = z.read(USDA_PREFIJO + nombre).decode('utf-8')
        return csv.DictReader(io.StringIO(texto))

    fdc_de = {f'{int(r["NDB_number"]):05d}': r['fdc_id']
              for r in tabla('sr_legacy_food.csv')}
    ndb_de = {f: n for n, f in fdc_de.items()}
    desc = {}
    for r in tabla('food.csv'):
        if r['fdc_id'] in ndb_de:
            desc[ndb_de[r['fdc_id']]] = {'fdc': r['fdc_id'], 'desc': r['description']}
    nut = {}
    for r in tabla('food_nutrient.csv'):
        if r['nutrient_id'] in NUTRIENTES and r['fdc_id'] in ndb_de:
            nut.setdefault(ndb_de[r['fdc_id']], {})[NUTRIENTES[r['nutrient_id']]] = r['amount']
    pesos = {}
    for r in tabla('food_portion.csv'):
        if r['fdc_id'] in ndb_de:
            pesos.setdefault(ndb_de[r['fdc_id']], {})[int(r['seq_num'])] = (
                r['amount'], r['modifier'], r['gram_weight'])
    print(f'USDA SR Legacy: {len(desc)} alimentos, sha256 correcto.', file=sys.stderr)
    return desc, nut, pesos


def _xml(e, tag):
    x = e.find(tag)
    if x is None or x.get('missing') is not None:
        return None
    return (x.text or '').strip()


def cargar_ciqual(cache):
    datos = {}
    for nombre, (md5, sha) in CIQUAL_ARCHIVOS.items():
        url = CIQUAL_URL.format(urllib.parse.quote(nombre))
        b = descargar_url(url, os.path.join(cache, nombre))
        if hashlib.md5(b).hexdigest() != md5 or hashlib.sha256(b).hexdigest() != sha:
            sys.exit(f'ERROR: {nombre} no coincide con el md5/sha256 esperado')
        datos[nombre] = b

    const = {_xml(c, 'const_code'): _xml(c, 'const_nom_eng')
             for c in ET.fromstring(datos['const_2025_11_03.xml'])}
    for cod, (_, nombre) in CIQUAL_COMPONENTES.items():
        if const.get(cod) != nombre:
            sys.exit(f'ERROR: componente CIQUAL {cod} = {const.get(cod)!r}, '
                     f'se esperaba {nombre!r}')

    alim = {_xml(a, 'alim_code'): {'fr': _xml(a, 'alim_nom_fr'),
                                   'eng': _xml(a, 'alim_nom_eng')}
            for a in ET.fromstring(datos['alim_2025_11_03.xml'])}
    compo = {}
    for _, e in ET.iterparse(io.BytesIO(datos['compo_2025_11_03.xml'])):
        if e.tag != 'COMPO':
            continue
        cod = _xml(e, 'const_code')
        if cod in CIQUAL_COMPONENTES:
            clave = CIQUAL_COMPONENTES[cod][0]
            compo.setdefault(_xml(e, 'alim_code'), {})[clave] = _xml(e, 'teneur')
        e.clear()
    print(f'CIQUAL 2025: {len(alim)} alimentos, md5 y sha256 correctos.',
          file=sys.stderr)
    return alim, compo


# ─── Utilidades comunes ─────────────────────────────────────────────────────

CIFRA_CIQUAL = re.compile(r'^\d+(,\d+)?$')


def valores_ciqual(compo, codigo):
    """(cifras, sin_cifra): las cifras publicadas y, para el resto de los
    8 nutrientes, el texto de la fuente ("-", "traces", "< 0,5"...)."""
    v = compo.get(codigo, {})
    cifras, sin_cifra = {}, {}
    for clave in ORDEN:
        texto = v.get(clave)
        if texto is not None and CIFRA_CIQUAL.match(texto):
            cifras[clave] = numero(texto.replace(',', '.'))
        else:
            sin_cifra[clave] = texto or '-'
    return cifras, sin_cifra


def completo_ciqual(compo, codigo):
    cifras, _ = valores_ciqual(compo, codigo)
    return all(c in cifras for c in ESENCIALES)


def texto_fuente(t):
    return {'-': 'sin dato', 'traces': 'trazas'}.get(t, t)


def nombre_app(es, de):
    """Nombre que ve la app: "español / alemán" (se busca en los dos)."""
    assert ' / ' not in es and ' / ' not in de, (es, de)
    return f'{es} / {de}'
