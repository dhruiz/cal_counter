# Carnes, aves y despensa (CIQUAL 2025 y USDA SR Legacy)

> Archivo generado por `tool/semilla/generar_carnes_aves_despensa.py`. No editar a mano.

`carnes_aves_y_despensa.json` contiene **42 alimentos** en formato `cal_counter/repertorio` v1: los ingredientes del guiso de la hallaca y cortes de res, cerdo y aves de uso diario. Se importa desde *Datos y respaldos → Importar*. Importarlo dos veces no duplica nada, y las alcaparras son la misma entrada que la lista de frutas y verduras.

## Fuentes y criterio

- **Base: CIQUAL 2025** (Anses. 2025. *Ciqual French food composition table*. https://doi.org/10.5281/zenodo.17550133): carbohidratos sin fibra y proteína bruta (N × 6,25), como las etiquetas de la UE.
- **Complemento: USDA FoodData Central, SR Legacy** (2018, dominio público), con el alimento equivalente. Se toman de USDA solo los nutrientes que CIQUAL no da como cifra («-», «traces», «< x»); la nota de cada alimento dice cuáles. La sal de USDA es sodio × 2,5.
- **La energía no se mezcla**: si CIQUAL no da las kcal, el alimento entero sale de USDA (carbohidratos con fibra incluida). Es el caso del osobuco y de las alcaparras.
- **Grasas saturadas**: solo se completan con USDA si la grasa total de su muestra está a ±25 % de la de CIQUAL; si no, serían piezas distintas y el dato queda vacío (pernil de cerdo).
- **Ningún valor está escrito a mano ni estimado.** Lo que no da ninguna de las dos fuentes queda vacío.
- **Carne con hueso**: las tablas dan los valores por 100 g de parte comestible (sin hueso). Por eso «con hueso» y «sin hueso» son la misma entrada: hay que contar solo el peso de la carne.
- **Carne de guiso y de sopa**: CIQUAL tiene una sola entrada para las dos (bourguignon / pot-au-feu).
- Porciones caseras de USDA solo donde la pieza es la misma.

## No incluidos

El **papelón (panela)** no está en CIQUAL 2025 ni en USDA SR Legacy (solo tienen azúcar blanco, azúcar moreno y melaza, que son otros productos). Lo fiable es tomar los datos de la etiqueta del paquete: la app puede leerla con la cámara al crear el alimento. Tampoco están las **semillas ni el aceite de onoto (achiote)**.

## Lista

| Alimento | Fuente | Descripción en la fuente | Completado con USDA | kcal | Prot. | Grasas | Carb. | Categoría |
|---|---|---|---|---:|---:|---:|---:|---|
| Carne de res para guiso o para sopa, cruda / Rindfleisch zum Schmoren oder für Suppe, roh | CIQUAL 6231 | Boeuf, à bourguignon ou pot-au-feu, cru | — | 164 | 24 | 7,5 | 0 | Carnicería |
| Costilla de res, con o sin hueso, cruda / Rinderrippe (Short Ribs), mit oder ohne Knochen, roh | CIQUAL 6122 | Boeuf, plat de côtes cru | — | 287 | 18,4 | 23,7 | 0 | Carnicería |
| Osobuco (pierna de res, lagarto), con o sin hueso, crudo / Ossobuco (Rinderbeinscheibe), mit oder ohne Knochen, roh | USDA 169441 | Beef, shank crosscuts, separable lean only, trimmed to 1/4" fat, choice, raw | — | 128 | 21,75 | 3,85 | 0 | Carnicería |
| Carne molida de res 5 % de grasa, cruda / Rinderhackfleisch 5 % Fett, roh | CIQUAL 6250 | Boeuf, steak haché 5% MG cru | — | 130 | 21,9 | 4,59 | 0,3 | Carnicería |
| Carne molida de res 10 % de grasa, cruda / Rinderhackfleisch 10 % Fett, roh | CIQUAL 6252 | Boeuf, steak haché 10% MG cru | — | 170 | 20 | 10 | 0 | Carnicería |
| Carne molida de res 15 % de grasa, cruda / Rinderhackfleisch 15 % Fett, roh | CIQUAL 6254 | Boeuf, steak haché 15% MG cru | — | 215 | 20,2 | 14,8 | 0,47 | Carnicería |
| Carne molida de res 20 % de grasa, cruda / Rinderhackfleisch 20 % Fett, roh | CIQUAL 6256 | Boeuf, steak haché 20% MG cru | — | 249 | 17,2 | 20 | 0 | Carnicería |
| Bistec de res, crudo / Rindersteak, roh | CIQUAL 6201 | Boeuf, steak ou bifteck cru | — | 229 | 18,7 | 17,2 | 0,06 | Carnicería |
| Lomito de res (solomillo, filete), crudo / Rinderfilet, roh | CIQUAL 6116 + USDA 173988 | Boeuf, filet cru | azúcares | 132 | 21,6 | 4,95 | 0,22 | Carnicería |
| Falda de res (bavette), cruda / Flanksteak (Bavette), roh | CIQUAL 6212 | Boeuf, bavette d'aloyau crue | — | 133 | 20,4 | 5,67 | 0 | Carnicería |
| Cadera de res (rumsteck), cruda / Rumpsteak (Hüfte), roh | CIQUAL 6206 | Boeuf, rumsteck cru | — | 118 | 23,5 | 2,5 | 0,4 | Carnicería |
| Muchacho redondo (peceto), crudo / Rinder-Semerrolle, roh | CIQUAL 6106 + USDA 171745 | Boeuf, rond de gîte cru | azúcares | 111 | 22,9 | 2,02 | 0,38 | Carnicería |
| Rabo de res, crudo / Ochsenschwanz, roh | CIQUAL 6311 | Boeuf, queue crue | — | 203 | 21,5 | 12,9 | 0,23 | Carnicería |
| Hígado de res, crudo / Rinderleber, roh | CIQUAL 40104 | Foie, génisse, cru | — | 136 | 21 | 4,3 | 3,33 | Carnicería |
| Lengua de res, cruda / Rinderzunge, roh | CIQUAL 40202 | Langue, boeuf, crue | — | 195 | 16,8 | 13,8 | 0,82 | Carnicería |
| Mondongo (panza, callos de res), crudo / Rinderkutteln (Pansen), roh | CIQUAL 40502 | Tripes, boeuf, crues | — | 81,5 | 12,1 | 3,69 | 0 | Carnicería |
| Panceta de cerdo (cochino), cruda / Schweinebauch, roh | CIQUAL 28002 + USDA 167812 | Porc, poitrine crue | azúcares | 253 | 17 | 20,5 | 0 | Carnicería |
| Chuleta de cerdo (cochino), cruda / Schweinekotelett, roh | CIQUAL 28100 | Porc, côte crue | — | 164 | 19,8 | 9,3 | 0,38 | Carnicería |
| Lomito de cerdo (solomillo), crudo / Schweinefilet, roh | CIQUAL 28204 | Porc, filet mignon cru | — | 123 | 21,2 | 4,09 | 0,4 | Carnicería |
| Pernil de cerdo (pierna), crudo / Schweinekeule, roh | CIQUAL 28102 | Porc, rouelle de jambon crue | — | 149 | 20,2 | 7,56 | 0 | Carnicería |
| Costillas de cerdo, crudas / Schweinerippchen (Spareribs), roh | CIQUAL 28400 | Porc, travers cru | — | 237 | 18 | 18 | 0,6 | Carnicería |
| Paleta de cerdo (hombro), cruda / Schweineschulter, roh | CIQUAL 28001 | Porc, épaule crue | — | 178 | 18,9 | 11,2 | 0,38 | Carnicería |
| Tocineta ahumada (bacon), cruda / Geräucherter Bauchspeck (Bacon), roh | CIQUAL 28502 | Poitrine de porc en salaison, fumée, crue | — | 303 | 15,6 | 26,1 | 0,79 | Charcutería y quesos |
| Pechuga de pollo sin piel, cruda / Hähnchenbrustfilet ohne Haut, roh | CIQUAL 36017 + USDA 171077 | Poulet, filet sans peau cru | azúcares | 110 | 23,4 | 1,5 | 0 | Carnicería |
| Pierna de pollo (muslo y pata) con piel, cruda / Hähnchenschenkel mit Haut, roh | CIQUAL 36002 + USDA 172378 | Poulet, cuisse, viande et peau crue | azúcares | 192 | 17,3 | 13,5 | 0 | Carnicería |
| Pierna de pollo (muslo y pata) sin piel, cruda / Hähnchenschenkel ohne Haut, roh | CIQUAL 36024 | Poulet, cuisse, viande crue | — | 114 | 19,3 | 4,05 | 0 | Carnicería |
| Alas de pollo, crudas / Hähnchenflügel, roh | CIQUAL 36023 | Poulet, aile, viande et peau crues | — | 181 | 20,4 | 11 | 0 | Carnicería |
| Pollo con piel (carne de todo el pollo), crudo / Hähnchenfleisch mit Haut, roh | CIQUAL 36016 | Poulet, viande et peau crues | — | 173 | 21,5 | 9,54 | 0,3 | Carnicería |
| Pollo sin piel (carne de todo el pollo), crudo / Hähnchenfleisch ohne Haut, roh | CIQUAL 36003 | Poulet, viande crue | — | 109 | 20,9 | 2,89 | 0 | Carnicería |
| Pollo hervido para desmechar (pierna sin piel) / Hähnchenschenkel gekocht, ohne Haut | CIQUAL 36030 + USDA 172381 | Poulet, cuisse, viande bouillie/cuite à l'eau | grasas saturadas | 188 | 24,8 | 9,52 | 0,7 | Carnicería |
| Hígado de pollo, crudo / Hähnchenleber, roh | CIQUAL 40111 | Foie, poulet, cru | — | 114 | 16,9 | 4,83 | 0,73 | Carnicería |
| Molleja de pollo, cruda / Hähnchenmagen, roh | CIQUAL 40700 | Gésier, poulet, cru | — | 99,1 | 16,8 | 3,53 | 0 | Carnicería |
| Pechuga de pavo (escalope), cruda / Putenschnitzel (Putenbrust), roh | CIQUAL 36304 | Dinde, escalope crue | — | 108 | 23,7 | 1,48 | 0 | Carnicería |
| Vino tinto (para el guiso) / Rotwein (zum Kochen) | CIQUAL 5214 + USDA 173190 | Vin rouge | grasas, azúcares, fibra, sal | 75,7 | 0,16 | 0 | 0 | Bebidas |
| Harina de maíz / Maismehl | CIQUAL 9545 | Farine de maïs | — | 362 | 5,59 | 1,39 | 80,9 | Despensa |
| Harina de maíz blanco, desgerminada y enriquecida / Weißes Maismehl, entkeimt, angereichert | USDA 168922 | Cornmeal, degermed, enriched, white | — | 370 | 7,11 | 1,75 | 79,45 | Despensa |
| Aceite de girasol / Sonnenblumenöl | CIQUAL 17440 + USDA 171025 | Huile de tournesol | carbohidratos | 900 | 0,25 | 100 | 0 | Despensa |
| Alcaparras, en conserva / Kapern, eingelegt | USDA (lista de frutas y verduras) | Capers, canned | — | 23 | 2,36 | 0,86 | 4,89 | Despensa |
| Aceitunas verdes rellenas / Gefüllte grüne Oliven | CIQUAL 13147 | Olives vertes, fourrées ou farcies (anchois, poivrons, etc.) | — | 156 | 2,09 | 15,2 | 1,17 | Despensa |
| Vinagre / Essig | CIQUAL 11018 | Vinaigre | — | 22,5 | 0,04 | 0,1 | 0,95 | Despensa |
| Cubito de caldo de res (pastilla), deshidratado / Rinderbrühwürfel, getrocknet | CIQUAL 11001 | Bouillon de boeuf, déshydraté | — | 232 | 10,2 | 13,3 | 18 | Despensa |
| Cubito de caldo de pollo (pastilla), deshidratado / Hühnerbrühwürfel, getrocknet | CIQUAL 11174 | Bouillon de volaille, déshydraté | — | 193 | 13 | 8 | 17 | Despensa |
