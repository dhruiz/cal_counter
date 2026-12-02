#!/usr/bin/env python3
"""Genera docs/alimentos/carnes_aves_y_despensa.json desde CIQUAL 2025 y USDA.

Repertorio para importar en la app (Datos y respaldos → Importar): cortes de
res y cerdo, aves, vísceras y despensa de uso diario en Latinoamérica, con los
ingredientes del guiso de la hallaca.

Ningún valor se escribe a mano: todos se leen de las tablas oficiales
(ver fuentes.py). Regla, a petición del usuario («principalmente CIQUAL y, si
falta algún dato, completar con USDA»):

  1. Cada alimento parte de CIQUAL 2025.
  2. Los nutrientes que CIQUAL no da como cifra («-», «traces», «< x») se
     completan con el alimento equivalente de USDA SR Legacy, y la nota dice
     cuáles. La sal de USDA es sodio × 2,5.
  3. La energía nunca se mezcla: si CIQUAL no da las kcal, el alimento entero
     sale de USDA (si no, las kcal no cuadrarían con los macronutrientes).
     Tampoco se completan carbohidratos con USDA si ese alimento tiene fibra
     en USDA (allí los carbohidratos la incluyen): también saldría entero.
  4. Las grasas saturadas solo se completan si la grasa total de la muestra
     de USDA está a ±25 % de la de CIQUAL (si no, serían piezas distintas).
  5. Si ninguna de las dos fuentes da un dato, queda vacío.

Uso:
    python3 tool/semilla/generar_carnes_aves_despensa.py [--cache DIR]
"""

import argparse
import json
import os
import sys
import tempfile
import uuid
from decimal import Decimal

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fuentes import (  # noqa: E402
    CIQUAL_DOI, ESENCIALES, ETIQUETAS, ORDEN, cargar_ciqual, cargar_usda,
    nombre_app, numero, texto_fuente, valores_ciqual)

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SALIDA = os.path.join(RAIZ, 'docs', 'alimentos', 'carnes_aves_y_despensa.json')
DOC = os.path.join(RAIZ, 'docs', 'alimentos', 'carnes_aves_y_despensa.md')
FRUTAS = os.path.join(RAIZ, 'assets', 'semilla', 'frutas_verduras.json')

CARNE = 'Carnicería'
CHARC = 'Charcutería y quesos'
DESP = 'Despensa'
BEB = 'Bebidas'

SIN_HUESO = ('Valores de la carne sin hueso (parte comestible): si pesas la '
             'pieza con hueso, cuenta solo el peso de la carne.')

# Cada alimento: ciqual (código) y/o usda (NDB equivalente, para completar o,
# sin CIQUAL, como fuente única), nombres español / alemán, categoría, nota
# propia y porciones de USDA (seq_num, nombre, "cantidad modificador" esperado
# en food_portion.csv; solo cuando la pieza es la misma).
ALIMENTOS = [
    # ── Res: los ingredientes pedidos ───────────────────────────────────
    dict(ciqual='6231', usda='23093',
         es='Carne de res para guiso o para sopa, cruda',
         de='Rindfleisch zum Schmoren oder für Suppe, roh', cat=CARNE,
         nota='CIQUAL tiene una sola entrada para la carne de guiso '
              '(bourguignon) y la de sopa (pot-au-feu).'),
    dict(ciqual='6122', usda='13147',
         es='Costilla de res, con o sin hueso, cruda',
         de='Rinderrippe (Short Ribs), mit oder ohne Knochen, roh', cat=CARNE,
         nota=SIN_HUESO),
    dict(ciqual='6150', usda='13227',
         es='Osobuco (pierna de res, lagarto), con o sin hueso, crudo',
         de='Ossobuco (Rinderbeinscheibe), mit oder ohne Knochen, roh', cat=CARNE,
         nota=SIN_HUESO + ' USDA: solo la carne magra, sin la grasa separable.'),
    # ── Res: otros cortes de uso diario ─────────────────────────────────
    dict(ciqual='6250', usda='23557', es='Carne molida de res 5 % de grasa, cruda',
         de='Rinderhackfleisch 5 % Fett, roh', cat=CARNE),
    dict(ciqual='6252', usda='23562', es='Carne molida de res 10 % de grasa, cruda',
         de='Rinderhackfleisch 10 % Fett, roh', cat=CARNE),
    dict(ciqual='6254', usda='23567', es='Carne molida de res 15 % de grasa, cruda',
         de='Rinderhackfleisch 15 % Fett, roh', cat=CARNE),
    dict(ciqual='6256', usda='23572', es='Carne molida de res 20 % de grasa, cruda',
         de='Rinderhackfleisch 20 % Fett, roh', cat=CARNE),
    dict(ciqual='6201', usda=None, es='Bistec de res, crudo',
         de='Rindersteak, roh', cat=CARNE),
    dict(ciqual='6116', usda='23342', es='Lomito de res (solomillo, filete), crudo',
         de='Rinderfilet, roh', cat=CARNE),
    dict(ciqual='6212', usda='13970', es='Falda de res (bavette), cruda',
         de='Flanksteak (Bavette), roh', cat=CARNE),
    dict(ciqual='6206', usda=None, es='Cadera de res (rumsteck), cruda',
         de='Rumpsteak (Hüfte), roh', cat=CARNE),
    dict(ciqual='6106', usda='23330', es='Muchacho redondo (peceto), crudo',
         de='Rinder-Semerrolle, roh', cat=CARNE),
    dict(ciqual='6311', usda=None, es='Rabo de res, crudo',
         de='Ochsenschwanz, roh', cat=CARNE),
    dict(ciqual='40104', usda='13325', es='Hígado de res, crudo',
         de='Rinderleber, roh', cat=CARNE,
         nota='CIQUAL: hígado de novilla (génisse).'),
    dict(ciqual='40202', usda='13339', es='Lengua de res, cruda',
         de='Rinderzunge, roh', cat=CARNE),
    dict(ciqual='40502', usda='13341', es='Mondongo (panza, callos de res), crudo',
         de='Rinderkutteln (Pansen), roh', cat=CARNE),
    # ── Cerdo ───────────────────────────────────────────────────────────
    dict(ciqual='28002', usda='10005', es='Panceta de cerdo (cochino), cruda',
         de='Schweinebauch, roh', cat=CARNE),
    dict(ciqual='28100', usda='10036', es='Chuleta de cerdo (cochino), cruda',
         de='Schweinekotelett, roh', cat=CARNE, nota=SIN_HUESO),
    dict(ciqual='28204', usda='10218', es='Lomito de cerdo (solomillo), crudo',
         de='Schweinefilet, roh', cat=CARNE),
    dict(ciqual='28102', usda='10008', es='Pernil de cerdo (pierna), crudo',
         de='Schweinekeule, roh', cat=CARNE, nota=SIN_HUESO),
    dict(ciqual='28400', usda='10088', es='Costillas de cerdo, crudas',
         de='Schweinerippchen (Spareribs), roh', cat=CARNE, nota=SIN_HUESO),
    dict(ciqual='28001', usda='10070', es='Paleta de cerdo (hombro), cruda',
         de='Schweineschulter, roh', cat=CARNE),
    dict(ciqual='28502', usda='10123', es='Tocineta ahumada (bacon), cruda',
         de='Geräucherter Bauchspeck (Bacon), roh', cat=CHARC),
    # ── Aves ────────────────────────────────────────────────────────────
    dict(ciqual='36017', usda='05062', es='Pechuga de pollo sin piel, cruda',
         de='Hähnchenbrustfilet ohne Haut, roh', cat=CARNE),
    dict(ciqual='36002', usda='05075', es='Pierna de pollo (muslo y pata) con piel, cruda',
         de='Hähnchenschenkel mit Haut, roh', cat=CARNE, nota=SIN_HUESO,
         porciones=[(3, '1 pata (muslito) con piel', '1 drumstick with skin'),
                    (4, '1 muslo (contramuslo) con piel', '1 thigh with skin')]),
    dict(ciqual='36024', usda='05080', es='Pierna de pollo (muslo y pata) sin piel, cruda',
         de='Hähnchenschenkel ohne Haut, roh', cat=CARNE, nota=SIN_HUESO,
         porciones=[(4, '1 pata (muslito), sin hueso ni piel',
                     '1 drumstick bone and skin removed'),
                    (3, '1 muslo (contramuslo), sin hueso ni piel',
                     '1 thigh bone and skin removed')]),
    dict(ciqual='36023', usda='05100', es='Alas de pollo, crudas',
         de='Hähnchenflügel, roh', cat=CARNE, nota=SIN_HUESO),
    dict(ciqual='36016', usda='05006', es='Pollo con piel (carne de todo el pollo), crudo',
         de='Hähnchenfleisch mit Haut, roh', cat=CARNE, nota=SIN_HUESO),
    dict(ciqual='36003', usda='05011', es='Pollo sin piel (carne de todo el pollo), crudo',
         de='Hähnchenfleisch ohne Haut, roh', cat=CARNE, nota=SIN_HUESO),
    dict(ciqual='36030', usda='05083', es='Pollo hervido para desmechar (pierna sin piel)',
         de='Hähnchenschenkel gekocht, ohne Haut', cat=CARNE,
         nota=SIN_HUESO + ' CIQUAL: carne de pierna hervida.',
         porciones=[(2, '1 taza, picado', '1 cup, chopped or diced')]),
    dict(ciqual='40111', usda='05027', es='Hígado de pollo, crudo',
         de='Hähnchenleber, roh', cat=CARNE,
         porciones=[(2, '1 hígado', '1 liver')]),
    dict(ciqual='40700', usda='05023', es='Molleja de pollo, cruda',
         de='Hähnchenmagen, roh', cat=CARNE),
    dict(ciqual='36304', usda='05219', es='Pechuga de pavo (escalope), cruda',
         de='Putenschnitzel (Putenbrust), roh', cat=CARNE),
    # ── Despensa y bebidas del guiso ────────────────────────────────────
    dict(ciqual='5214', usda='14096', es='Vino tinto (para el guiso)',
         de='Rotwein (zum Kochen)', cat=BEB,
         nota='Las kcal incluyen las del alcohol. Al cocinar se evapora '
              'parte del alcohol; las tablas no dicen cuánto, así que se '
              'cuenta el vino tal cual.',
         porciones=[(2, '1 copa (5 fl oz)', '1 serving (5 fl oz)')]),
    dict(ciqual='9545', usda=None, es='Harina de maíz', de='Maismehl', cat=DESP,
         nota='CIQUAL no indica si es precocida ni el color del maíz.'),
    dict(ciqual=None, usda='20322', es='Harina de maíz blanco, desgerminada y enriquecida',
         de='Weißes Maismehl, entkeimt, angereichert', cat=DESP,
         nota='USDA no indica si es precocida.',
         porciones=[(1, '1 taza', '1 cup')]),
    dict(ciqual='17440', usda='04506', es='Aceite de girasol', de='Sonnenblumenöl',
         cat=DESP,
         porciones=[(1, '1 cucharada', '1 tbsp'), (3, '1 cucharadita', '1 tsp')]),
    dict(alcaparras=True),  # la misma entrada que la lista de frutas y verduras
    dict(ciqual='13147', usda=None, es='Aceitunas verdes rellenas',
         de='Gefüllte grüne Oliven', cat=DESP,
         nota='CIQUAL: rellenas de anchoa, pimiento, etc.'),
    dict(ciqual='11018', usda='02053', es='Vinagre', de='Essig', cat=DESP,
         porciones=[(1, '1 cucharada', '1 tbsp')]),
    dict(ciqual='11001', usda='06076', es='Cubito de caldo de res (pastilla), deshidratado',
         de='Rinderbrühwürfel, getrocknet', cat=DESP,
         nota='Por 100 g de cubito seco; el peso de cada cubito depende de la marca.'),
    dict(ciqual='11174', usda='06081', es='Cubito de caldo de pollo (pastilla), deshidratado',
         de='Hühnerbrühwürfel, getrocknet', cat=DESP,
         nota='Por 100 g de cubito seco; el peso de cada cubito depende de la marca.'),
]

NO_INCLUIDOS = (
    'El **papelón (panela)** no está en CIQUAL 2025 ni en USDA SR Legacy (solo '
    'tienen azúcar blanco, azúcar moreno y melaza, que son otros productos). '
    'Lo fiable es tomar los datos de la etiqueta del paquete: la app puede '
    'leerla con la cámara al crear el alimento. Tampoco están las **semillas '
    'ni el aceite de onoto (achiote)**.')


def valores_usda(nut, ndb):
    """Cifras de USDA para los 8 nutrientes de la app (sal = sodio × 2,5)."""
    v = nut.get(ndb, {})
    out = {}
    for clave in ('kcal', 'proteinas', 'grasas', 'grasas_saturadas',
                  'carbohidratos', 'azucares', 'fibra'):
        if clave in v:
            out[clave] = numero(v[clave])
    if 'sodio_mg' in v:
        sal = Decimal(v['sodio_mg']) * Decimal('2.5') / Decimal(1000)
        out['sal'] = float(sal.normalize()) if sal else 0
    return out


def porciones_usda(ndb, lista, pesos):
    out = []
    for seq, nombre, esperado in lista:
        amount, modificador, gramos = pesos[ndb][seq]
        if f'{amount} {modificador}' != esperado:
            sys.exit(f'ERROR: porción {ndb}/{seq}: {amount} {modificador!r} != {esperado!r}')
        out.append({'nombre': nombre, 'gramos': numero(gramos)})
    return out


def cita_usda(desc, ndb):
    return (f'USDA FoodData Central, SR Legacy, FDC ID {desc[ndb]["fdc"]} '
            f'(NDB {int(ndb)}) «{desc[ndb]["desc"]}»')


def alimento(item, desc, nut, pesos, alim, compo):
    """Devuelve (alimento del repertorio, fila del documento)."""
    ciqual, ndb = item.get('ciqual'), item.get('usda')
    cifras, sin_cifra = valores_ciqual(compo, ciqual) if ciqual else ({}, {})
    usda = valores_usda(nut, ndb) if ndb else {}
    entero_usda = ciqual is None or 'kcal' not in cifras or (
        'carbohidratos' in sin_cifra and usda.get('fibra', 0) > 0)
    porciones = porciones_usda(ndb, item.get('porciones', []), pesos) if ndb else []

    if entero_usda:
        if not ndb:
            sys.exit(f'ERROR: {item["es"]}: CIQUAL incompleto y sin equivalente USDA')
        nutricion = dict(usda)
        notas = (f'Fuente: {cita_usda(desc, ndb)}. Valores por 100 g de parte '
                 'comestible. Carbohidratos totales (por diferencia, incluyen la '
                 'fibra).')
        if 'sal' in usda:
            notas += ' Sal = sodio × 2,5.'
        faltan = [ETIQUETAS[c] for c in ORDEN if c not in usda]
        if faltan:
            notas += f' Sin dato en la fuente: {", ".join(faltan)}.'
        if ciqual:
            notas += (f' Se usa USDA porque CIQUAL 2025 (código {ciqual}) no da '
                      'cifra de ' + ', '.join(
                          f'{ETIQUETAS[c]} ({texto_fuente(t)})'
                          for c, t in sin_cifra.items() if c in ESENCIALES) + '.')
        uid = f'cal_counter/usda-sr-legacy/{ndb}'
        fuente = f'USDA {desc[ndb]["fdc"]}'
        descripcion = desc[ndb]['desc']
        completados = []
    else:
        nutricion = dict(cifras)
        # Las saturadas dependen de la grasa total: solo se toman de USDA si su
        # muestra tiene una grasa parecida (±25 %); si no, se mezclarían dos
        # piezas distintas (p. ej. 6,5 g de saturadas sobre 7,6 g de grasa).
        no_comparable = (
            'grasas_saturadas' in sin_cifra and 'grasas_saturadas' in usda
            and abs(usda.get('grasas', 0) - cifras['grasas'])
            > 0.25 * cifras['grasas'])
        completados = [c for c in sin_cifra if c in usda
                       and not (c == 'grasas_saturadas' and no_comparable)]
        for c in completados:
            nutricion[c] = usda[c]
        fr = alim[ciqual]['fr']
        notas = (f'Fuente: Anses. 2025. Ciqual French food composition table '
                 f'(doi:{CIQUAL_DOI}), código {ciqual} «{fr}». Valores por 100 g '
                 'de parte comestible. Carbohidratos disponibles (sin la fibra) y '
                 'proteína bruta (N × 6,25).')
        if completados:
            notas += (f' Completado con {cita_usda(desc, ndb)}: ' + ', '.join(
                f'{ETIQUETAS[c]} (en CIQUAL: {texto_fuente(sin_cifra[c])})'
                for c in completados) + '.')
            if 'sal' in completados:
                notas += ' Sal de USDA = sodio × 2,5.'
        vacios = [c for c in sin_cifra if c not in usda]
        if vacios:
            notas += ' Sin dato en ninguna de las dos fuentes: ' + ', '.join(
                ETIQUETAS[c] for c in vacios) + '.'
        if no_comparable:
            notas += (' Grasas saturadas sin dato: CIQUAL no las da y la muestra '
                      f'de USDA tiene {fmt(usda["grasas"])} g de grasa frente a '
                      f'{fmt(cifras["grasas"])} g, así que no son comparables.')
        uid = f'cal_counter/ciqual-2025/{ciqual}'
        fuente = f'CIQUAL {ciqual}' + (f' + USDA {desc[ndb]["fdc"]}' if completados else '')
        descripcion = fr

    for esencial in ESENCIALES:
        if esencial not in nutricion:
            sys.exit(f'ERROR: {item["es"]} sin {esencial}')
    if item.get('nota'):
        notas += ' ' + item['nota']
    if porciones:
        notas += (f' Porciones: pesos de USDA SR Legacy (FDC ID '
                  f'{desc[ndb]["fdc"]}, parte comestible).')
    a = {
        'uuid': str(uuid.uuid5(uuid.NAMESPACE_URL, uid)),
        'nombre': nombre_app(item['es'], item['de']),
        'tipo': 'generico',
        'unidad': 'g',
        'categoria': item['cat'],
        'nutricion': {**{c: nutricion[c] for c in ORDEN if c in nutricion},
                      'origen': 'importado'},
        'notas': notas,
    }
    if porciones:
        a['porciones'] = porciones
    return a, {'fuente': fuente, 'descripcion': descripcion,
               'completados': [ETIQUETAS[c] for c in completados]}


def alcaparras():
    """La entrada de la lista de frutas y verduras, tal cual: mismo uuid y
    nombre, así importarla no crea un duplicado."""
    with open(FRUTAS, encoding='utf-8') as f:
        lista = json.load(f)['alimentos']
    a = next(x for x in lista if x['nombre'].startswith('Alcaparras'))
    a = dict(a, categoria=DESP)
    return a, {'fuente': 'USDA (lista de frutas y verduras)',
               'descripcion': a['notas'].split('«')[1].split('»')[0],
               'completados': []}


def construir(desc, nut, pesos, alim, compo):
    alimentos, filas = [], []
    for item in ALIMENTOS:
        a, fila = alcaparras() if item.get('alcaparras') else alimento(
            item, desc, nut, pesos, alim, compo)
        alimentos.append(a)
        filas.append(fila)
    nombres = [a['nombre'].lower() for a in alimentos]
    assert len(set(nombres)) == len(nombres), 'nombre repetido'
    assert len({a['uuid'] for a in alimentos}) == len(alimentos), 'uuid repetido'
    rep = {'formato': 'cal_counter/repertorio', 'version': 1,
           'exportado': '2026-12-02T00:00:00Z', 'alimentos': alimentos}
    return rep, filas


def fmt(v):
    return '—' if v is None else str(v).replace('.', ',')


def escribir_doc(rep, filas):
    lineas = [
        '# Carnes, aves y despensa (CIQUAL 2025 y USDA SR Legacy)',
        '',
        '> Archivo generado por `tool/semilla/generar_carnes_aves_despensa.py`. '
        'No editar a mano.',
        '',
        f'`carnes_aves_y_despensa.json` contiene **{len(rep["alimentos"])} '
        'alimentos** en formato `cal_counter/repertorio` v1: los ingredientes '
        'del guiso de la hallaca y cortes de res, cerdo y aves de uso diario. '
        'Se importa desde *Datos y respaldos → Importar*. Importarlo dos veces '
        'no duplica nada, y las alcaparras son la misma entrada que la lista de '
        'frutas y verduras.',
        '',
        '## Fuentes y criterio',
        '',
        '- **Base: CIQUAL 2025** (Anses. 2025. *Ciqual French food composition '
        'table*. https://doi.org/10.5281/zenodo.17550133): carbohidratos sin '
        'fibra y proteína bruta (N × 6,25), como las etiquetas de la UE.',
        '- **Complemento: USDA FoodData Central, SR Legacy** (2018, dominio '
        'público), con el alimento equivalente. Se toman de USDA solo los '
        'nutrientes que CIQUAL no da como cifra («-», «traces», «< x»); la nota '
        'de cada alimento dice cuáles. La sal de USDA es sodio × 2,5.',
        '- **La energía no se mezcla**: si CIQUAL no da las kcal, el alimento '
        'entero sale de USDA (carbohidratos con fibra incluida). Es el caso del '
        'osobuco y de las alcaparras.',
        '- **Grasas saturadas**: solo se completan con USDA si la grasa total de '
        'su muestra está a ±25 % de la de CIQUAL; si no, serían piezas '
        'distintas y el dato queda vacío (pernil de cerdo).',
        '- **Ningún valor está escrito a mano ni estimado.** Lo que no da ninguna '
        'de las dos fuentes queda vacío.',
        '- **Carne con hueso**: las tablas dan los valores por 100 g de parte '
        'comestible (sin hueso). Por eso «con hueso» y «sin hueso» son la misma '
        'entrada: hay que contar solo el peso de la carne.',
        '- **Carne de guiso y de sopa**: CIQUAL tiene una sola entrada para las '
        'dos (bourguignon / pot-au-feu).',
        '- Porciones caseras de USDA solo donde la pieza es la misma.',
        '',
        '## No incluidos',
        '',
        NO_INCLUIDOS,
        '',
        '## Lista',
        '',
        '| Alimento | Fuente | Descripción en la fuente | Completado con USDA | kcal | Prot. | Grasas | Carb. | Categoría |',
        '|---|---|---|---|---:|---:|---:|---:|---|',
    ]
    for a, f in zip(rep['alimentos'], filas):
        n = a['nutricion']
        lineas.append(
            f"| {a['nombre']} | {f['fuente']} | {f['descripcion']} "
            f"| {', '.join(f['completados']) or '—'} | {fmt(n.get('kcal'))} "
            f"| {fmt(n.get('proteinas'))} | {fmt(n.get('grasas'))} "
            f"| {fmt(n.get('carbohidratos'))} | {a['categoria']} |")
    with open(DOC, 'w', encoding='utf-8', newline='\n') as fh:
        fh.write('\n'.join(lineas) + '\n')


def main():
    p = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    p.add_argument('--cache', help='carpeta para guardar las descargas')
    args = p.parse_args()
    cache = args.cache or tempfile.mkdtemp(prefix='carnes_')
    os.makedirs(cache, exist_ok=True)
    desc, nut, pesos = cargar_usda(cache)
    alim, compo = cargar_ciqual(cache)
    rep, filas = construir(desc, nut, pesos, alim, compo)
    os.makedirs(os.path.dirname(SALIDA), exist_ok=True)
    with open(SALIDA, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(rep, f, ensure_ascii=False, indent=1)
        f.write('\n')
    escribir_doc(rep, filas)
    print(f'{len(rep["alimentos"])} alimentos → {os.path.relpath(SALIDA, RAIZ)} '
          f'y {os.path.relpath(DOC, RAIZ)}', file=sys.stderr)


if __name__ == '__main__':
    main()
