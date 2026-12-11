# cal_counter — alimentos, calorías, recetas y compras

<img src="docs/marca/icono_1024.png" alt="Icono de CalCounter" width="96" align="right">

Aplicación Flutter (Android primario) para llevar las calorías y macros del día, guardar recetas y hacer la compra, todo alrededor de **un único repertorio de alimentos**. Interfaz y datos en **español**. Todo funciona en local, sin servicios online: el escáner de códigos y el OCR de etiquetas se ejecutan en el móvil.

> El diseño y las decisiones de este modelo están en [`docs/PLAN_REDISENO_BD.md`](docs/PLAN_REDISENO_BD.md).

---

## Índice

1. [Qué hace](#qué-hace)
2. [Entorno y comandos](#entorno-y-comandos)
3. [Arquitectura](#arquitectura)
4. [Modelo de datos](#modelo-de-datos)
5. [Flujos principales](#flujos-principales)
6. [Exportar, importar y compartir](#exportar-importar-y-compartir)
7. [OCR de etiquetas](#ocr-de-etiquetas)
8. [Calorías: objetivos, TDEE y día](#calorías-objetivos-tdee-y-día)
9. [Configuración Android](#configuración-android)
10. [Dependencias](#dependencias)
11. [Pruebas](#pruebas)
12. [Reglas que no deben romperse](#reglas-que-no-deben-romperse)

---

## Qué hace

Cuatro pestañas (`MainShell`, `NavigationBar` + `IndexedStack`):

| Pestaña | Contenido |
|---|---|
| **Calorías** | «Balance nutricional del día»: anillos de kcal, proteínas, grasas y carbohidratos frente a los objetivos y totales de grasas saturadas, azúcares y sal; *Registrar ingesta de...* (buscar por texto o escanear) y *Gestionar ingestas del día* (editar cantidades, renombrar, guardar una comida como alimento, exportar el día). Los cuatro anillos también están en un **widget de la pantalla de inicio** de Android («Balance del día»). |
| **Alimentos** | El repertorio: búsqueda sin tildes o por código de barras, filtros (pendientes, envasados, genéricos, preparados, **no alimentarios**, archivados) y **filtro por categoría**, insignia con los **pendientes de completar** y ficha de cada alimento (tabla nutricional, categoría, porciones caseras, presentaciones y códigos, precios por tienda y €/kg, recetas que lo usan). |
| **Recetas** | Cada receta es **un alimento más** («Nombre · Receta», por 100 g) que se mantiene al día solo y se apunta en Calorías por gramos. Ingredientes elegidos **desde el buscador** (como en el contador) con su cantidad; **peso final** al terminar (descontando la olla) para una tabla exacta, o **aproximada** con aviso mientras falte; **escalar raciones** y llevarlas a la lista de compra como mínimo; **ideas** («Sugiéreme algo», ordenar por lo que hace tiempo que no preparas, filtrar por categoría); búsqueda por los ingredientes que tienes; modo cocina; importar desde texto/plantilla/JSON/CSV. |
| **Compras** | Listas de compra con precio de referencia y **agrupadas por pasillos** (orden general o el de una tienda), cantidades **mínimas** de las recetas con el envase que las cubre, **modo carrito** con o sin lista (escanear lo que metes en el carrito con total en vivo **por tienda**, incluidas las **etiquetas de báscula** de los frescos al peso), artículos que **no son alimentos** (limpieza, higiene...) con su historial, e historial de precios exportable, con **buscador** y el **gasto por categoría**. Arriba, la tarjeta **En casa**. |

**En casa** (icono de la casa en Alimentos y en Compras, `HomeStockView`): lo que hay en casa, **estimado** a partir de lo comprado y cocinado menos lo apuntado en el contador y lo gastado al cocinar, con lo que se acaba arriba. Como no todo se apunta (otros cocinan, recetas que no están en la app), se corrige con un **recuento rápido de dos toques** (abrir y tocar «½», «1», «Se acabó»...), con «Deshacer». Se ve también en la ficha de cada alimento, en el buscador de Alimentos, en las listas, en «Te falta» del modo carrito y al llevar una receta a la lista (lo que hay de sobra sale sin marcar). Ver [En casa (inventario)](#en-casa-inventario).

**Ajustes**: el engranaje del AppBar de cada pestaña (`SettingsAction`) abre un menú con:

- **Guía de uso** (`UserGuideView`): todas las funciones de cada pantalla, con un índice que lleva al título de cada apartado y un botón para volver al índice. El contenido está en `user_guide_content.dart` (secciones → temas → puntos «acción: explicación»); los símbolos que Roboto no incluye (⋮, ⚙, ↑, →, ⚠, ✕) se dibujan con el icono de la app. Para replicarla en otro proyecto: [`docs/PROMPT_GUIA_DE_USO.md`](docs/PROMPT_GUIA_DE_USO.md).
- **Datos y respaldos**: compartir el repertorio, respaldo completo, TSV, importar `.db` antiguos y añadir la lista de frutas y verduras.
- **Categorías y pasillos**: crear, renombrar, borrar y ordenar las categorías arrastrando; orden general u orden propio de cada tienda.
- **Recipientes de cocina**: ollas y sartenes con su peso en vacío.
- **Datos personales** (`PersonalDataView`): datos para el TDEE y objetivos de macronutrientes.
- **Apariencia** (`AppearanceView`): **paleta de colores** (Violeta, Océano, Esmeralda, Atardecer, Frambuesa y Medianoche, cada una con versión clara y oscura y una miniatura de las dos) y modo Sistema/Claro/Oscuro. La paleta se aplica a toda la app al momento: barras superiores en degradado, botones, botón flotante (color de acento), barra inferior y anillos del contador.
- **Tema oscuro**: casilla para activarlo o desactivarlo.

---

## Entorno y comandos

| Componente | Versión |
|---|---|
| Flutter | 3.47 (Dart 3.13) |
| Base de datos | Drift 2.35 sobre SQLite 3.5x **incluida en la app** (paquete `sqlite3`, con FTS5) |
| Android | AGP 9.1.0, Gradle 9.3.1, Kotlin 2.4.0, `android.builtInKotlin=false`, `android.newDsl=false` (ver [Configuración Android](#configuración-android)) |

```bash
flutter pub get
dart run build_runner build          # regenera lib/data/db/app_database.g.dart tras tocar tables.dart
flutter analyze
flutter test                         # todos los tests
flutter test test/unit/backup_test.dart
flutter test --name "modo carrito"
flutter build apk --release          # build/app/outputs/flutter-apk/app-release.apk
```

Si el build falla por caché: `flutter clean && flutter pub get && flutter build apk --release`.

El archivo generado `app_database.g.dart` se versiona en el repositorio: solo hay que regenerarlo al cambiar el esquema.

---

## Arquitectura

Clean Architecture en tres capas; las dependencias apuntan al dominio.

```
lib/
  core/            tema y estilos (AppStyles, paletas AppPalette, colores AppColors), utilidades (formato de precios y números), constantes
  domain/          Dart puro (solo equatable)
    entities/      Food, FoodPortion, FoodPackage, NutritionFacts, Purchase, Store,
                   Category, ShoppingList/Item, Recipe/RecipeIngredient, Meal/MealItem,
                   Repertoire, UserSettings…
    repositories/  interfaces (las listas devuelven Stream) + TransactionRunner
                   (incluye CategoryRepository y ScaleRepository)
    services/      barcode (GTIN), money (céntimos), quantity_parser, nutrition_calculator,
                   nutrition_label_parser (OCR), ingredient_matcher, cart_matching,
                   category_guesser, aisle_grouping, scale_barcode, dates
    usecases/      una clase con un único call(...) por acción
  data/
    db/            tables.dart (esquema Drift), app_database.dart (+ .g.dart), mappers.dart
    repositories/  implementaciones Drift
    backup/        repertoire_codec (JSON), foods_tsv_codec, full_backup, legacy_db
    ocr/           mlkit_text_recognizer
    home_widget/   android_home_screen_widget (canal con el widget «Balance del día»)
    parsers/       recipe_text_codec (importar recetas desde texto)
  presentation/
    providers/     core_providers.dart (BD, repositorios, casos de uso) y uno por módulo
    views/, widgets/  (dialog_controllers: controladores de texto de los diálogos)
```

- **Un solo punto de creación de la base de datos**: `appDatabaseProvider` (en `core_providers.dart`), que la cierra al desecharse. En tests se sustituye por una en memoria con `ProviderScope(overrides: [appDatabaseProvider.overrideWithValue(db)])`.
- **Reactividad**: los repositorios exponen `watch…()` (streams de Drift). Las pantallas se actualizan solas después de cualquier escritura, sin `refresh()` ni `invalidate` manuales. `HomeNotifier`, `ShoppingItemsNotifier` y `RecipesNotifier` se suscriben a esos streams.
- **Transacciones**: los casos de uso que escriben en varias tablas reciben un `TransactionRunner` (Drift `transaction`). Ejemplos: alta en tienda, carrito, importación, migración.
- **Riverpod 2.6**: el código nuevo usa `StreamProvider`, `Provider` y `StateNotifier` cuando hace falta estado de pantalla.
- **Navegación imperativa** (`Navigator.push`/`pop` + `MaterialPageRoute`). La raíz es `StartupGate`, que muestra la bienvenida la primera vez o `MainShell`.

---

## Modelo de datos

Esquema **v7** (`lib/data/db/tables.dart`, `schemaVersion = 7`). Las **claves foráneas están activas** (`PRAGMA foreign_keys = ON` en cada apertura). Los días se guardan como `TEXT 'YYYY-MM-DD'`, las marcas de tiempo en ISO 8601 y el dinero en **céntimos** (`INTEGER`).

```
categorias ──< orden_pasillos >── establecimientos ──< codigos_bascula >── presentaciones
    │
    │ categoria_id (SET NULL)
    ▼
alimentos ──< porciones
    │  └────< presentaciones (código de barras) ──< compras >── establecimientos
    │                                                 ▲
    ├──< ingredientes_receta >── recetas              │ compra_id (carrito)
    ├──< items_lista >── listas_compra ───────────────┘
    ├──< items_comida (copia + vínculo) >── comidas
    ├──< movimientos_inventario >── recetas (SET NULL)
    └─── inventario_alimentos (1:1)
```

| Tabla | Qué guarda |
|---|---|
| `categorias` | Secciones del súper (v2): `nombre` único sin distinguir mayúsculas y `orden` general de los pasillos. Al instalar (y al migrar desde v1) se crean 13 por defecto: Frutas y verduras, Panadería, Carnicería, Pescadería, Charcutería y quesos, Lácteos y huevos, Despensa, Desayuno y dulces, Bebidas, Congelados, Platos preparados, Limpieza, Higiene y cuidado personal. |
| `alimentos` | El repertorio. `uuid` único (identidad para compartir), `nombre` + `marca` (únicos juntos, sin distinguir mayúsculas; marca `''` = genérico), `tipo` (`generico`/`envasado`/`preparado`), `unidad` (`g`/`ml`), `categoria_id` (v2, opcional, `SET NULL` al borrar la categoría). Tabla nutricional **por 100 g/ml** con 8 nutrientes (`kcal`, `proteinas`, `grasas`, `grasas_saturadas`, `carbohidratos`, `azucares`, `fibra`, `sal`); **`NULL` = desconocido** (no es lo mismo que 0). `nutricion_origen` (`manual`, `etiqueta_ocr`, `importado`, `calculado`), `uso_count`/`ultimo_uso` (lista de "más usados"), `archivado`. v3: `nutricion_aproximada` (tabla de una receta sin peso final o con ingredientes sin datos) y `es_alimento` (`false` = artículo de limpieza, higiene...: sin tabla nutricional, fuera del contador y de pendientes). v7: `sin_tabla` (alimento que se vende sin tabla nutricional, como el romero seco en frasco: nunca pendiente, fuera del contador y fuera del cálculo de las recetas). |
| `porciones` | Equivalencias caseras: "1 diente = 5 g", "1 vaso = 250 ml". Sirven para registrar rápido y para calcular recetas con "2 dientes de ajo". |
| `presentaciones` | Formato comercial de un alimento: `codigo_barras` (GTIN normalizado, único, `NULL` = granel), `descripcion` ("Brick 1 L"), `contenido` neto (para el precio por kg o litro). v4: `unidad` del contenido (`NULL` = la del alimento; `'ud'` = unidades, «cartón de 18 huevos», con precio por unidad). Un alimento puede tener varias. Los frescos de báscula usan una presentación **"Al peso"** sin código. |
| `establecimientos` | Tiendas, sin duplicados por mayúsculas. v2: `formato_bascula` (`'precio'`, `'peso'` o `NULL` = aún sin aprender) y `longitud_clave` (6 o 7, por defecto 7) de sus etiquetas de báscula. |
| `orden_pasillos` | Orden propio de los pasillos de una tienda (v2). PK `establecimiento_id + categoria_id`, `orden`. Sin filas, la tienda usa el orden general de `categorias`. |
| `codigos_bascula` | Etiquetas de báscula aprendidas (v2): en cada tienda, la `clave` (parte fija del código) apunta a una `presentacion_id`. Única por tienda + clave. |
| `compras` | Historial de precios: presentación, tienda, fecha, `precio_cent` unitario y `unidades`. v2: `peso_g` (peso real de la compra, para el €/kg de los frescos al peso). `ON DELETE RESTRICT`: una presentación con compras no se borra, se archiva. |
| `listas_compra` / `items_lista` | Listas y artículos (`alimento_id` opcional, `texto`, `cantidad`, `comprado`). En el carrito, `compra_id` apunta a la compra: unidades y precio se leen de ella, **no se copian**. v3: `cantidad_minima` (g/ml del alimento que piden las recetas, ya escalado y sumado entre recetas). |
| `recetas` / `ingredientes_receta` | Receta (`uuid`, porciones, `peso_final_g` cocinado y sin olla, `alimento_id` del alimento "preparado" que la representa —se crea y actualiza solo—, v3: `ultima_preparacion`) e ingredientes: `texto` siempre (generado al elegir el alimento, o el original de recetas antiguas e importadas), más `alimento_id`, `cantidad`, `unidad` (`g`, `ml` o nombre de una porción), `opcional`, v3 `nota` y v5 `ignorado` (se usa en la receta pero no cuenta en el cálculo: sal, agua, hojas para envolver). |
| `comidas` / `items_comida` | Registro del día. Los items guardan el nombre y los macros **ya escalados** (histórico inmutable) y un `alimento_id` informativo. v4: también `grasas_saturadas`, `azucares` y `sal` escalados (`NULL` si el alimento no los tenía). |
| `movimientos_inventario` | «En casa» (v6): lo que no sale de otras tablas. `tipo`: `recuento` (cantidad que hay, absoluta), `saldo` (absoluta: lo que había al consolidar el historial antiguo), `cocinado` (+ el plato al cocinar), `receta` (− lo gastado de un ingrediente al cocinar), `comida` (− lo comido de un día ya vaciado) y `gasto` (− «Gasté uno»). `cantidad` en `unidad` (`g`, `ml` o `ud`), `fecha` (día) y `creado` (marca de tiempo), `previo_dia` (en un recuento, lo que ya sumaba ese día antes de contar), `receta_id` (`SET NULL`) y `grupo` (los movimientos de un mismo cocinado, para deshacerlo junto). Cascada al borrar el alimento. |
| `inventario_alimentos` | Ajustes de «En casa» por alimento (v6, PK `alimento_id`, cascada): `seguir` (`false` = oculto) y `minimo` + `unidad_minimo` (avisar cuando quede menos). |
| `alimentos_fts` | Índice FTS5 (`unicode61 remove_diacritics 2`) sobre nombre y marca, mantenido por triggers. |

### Reglas del modelo

- **Completo** = tiene `kcal`, `proteinas`, `grasas` y `carbohidratos`. Si no, está **pendiente** (salvo los artículos que no son alimentos y los alimentos marcados «Sin tabla nutricional», que nunca lo están): aparece en Alimentos → Pendientes (con insignia), ordenado por prioridad (usado en recetas → comprado recientemente → resto).
- **Un alimento pendiente no se registra en Calorías con ceros**: al elegirlo se ofrece completarlo (formulario + lectura de etiqueta).
- **Borrar** un alimento sin compras lo borra, y sus porciones y presentaciones caen en cascada. Con compras se **archiva**. Recetas, listas y comidas que lo usaban quedan desvinculadas (`SET NULL`) pero conservan su texto.
- **Duplicados**: no puede haber dos alimentos con el mismo nombre y marca (sin tildes ni mayúsculas). Editar nunca borra y reinserta: se conservan el id, los vínculos y el uso.
- **Códigos de barras**: se normalizan antes de guardar o buscar (solo dígitos; UPC-A de 12 → EAN-13 con un 0 delante). Se valida el dígito de control, pero se permite guardar un código que no cuadre (códigos internos de tienda).
- **Búsqueda**: FTS5 por prefijo de palabra, sin tildes, con singular y sinónimos regionales (`papas` → patata). Detrás de esos resultados (con su orden: bm25 y uso) van los que contienen lo escrito **dentro** de una palabra, solo para las palabras de 4 letras o más (`FoodSearchRules.letrasParaBuscarDentro`, `TextFilter(dentroDesde:)`): «kohl» → Weißkohl, «hack» → Rinderhackfleisch, pero «sal» no trae «Physalis». La detección de duplicados (`findByNameAndBrand`, `findSimilar`) sigue solo por prefijo. Si lo escrito son 8–14 dígitos, se busca por código.
- **Purga del historial**: al abrir la app (y antes de exportarlo) se borran las compras de más de 3 meses, **salvo la última de cada presentación**. Antes, en la misma transacción, `ConsolidateInventory` resume en un `saldo` lo que esas compras (y los movimientos anteriores) dejaban en casa, para que «En casa» no cambie al purgar.
- **Categoría automática**: al insertar un alimento sin categoría, `FoodRepositoryImpl.saveFood` le asigna la que sugiere su nombre (`guessCategoryName`). El formulario pasa `adivinarCategoria: false` porque ya muestra la sugerencia en vivo y el usuario decide. Borrar una categoría deja sus alimentos sin categoría.
- **Códigos de báscula**: un EAN-13 que empieza por `2` (`isVariableMeasure`) **nunca** se guarda como `codigo_barras` de una presentación; se guarda su clave en `codigos_bascula`, ligada a la tienda.

### Migraciones

- **v6 → v7** (`from < 7`): `ADD COLUMN` de `alimentos.sin_tabla` (`false` para todo lo que había: los pendientes siguen pendientes hasta que se marquen). Test: `test/unit/schema_v7_test.dart` parte de `test/fixtures/schema_v6.sql`.
- **v5 → v6** (`from < 6`): crea `movimientos_inventario` e `inventario_alimentos` y sus índices (`ix_movimientos_inventario` por alimento y fecha, `_receta` y `_grupo`). No toca lo que había: lo ya comprado aparece en «En casa» desde el primer momento porque las compras se leen en vivo. Test: `test/unit/schema_v6_test.dart` parte de `test/fixtures/schema_v5.sql`.
- **v4 → v5** (`from < 5`): `ADD COLUMN` de `ingredientes_receta.ignorado` (`false` para todo lo que había). Test: `test/unit/schema_v5_test.dart` parte de `test/fixtures/schema_v4.sql`.
- **v3 → v4** (`from < 4`): `ADD COLUMN` de `items_comida.grasas_saturadas`, `items_comida.azucares`, `items_comida.sal` y `presentaciones.unidad`. Lo ya registrado en el día toma esos tres valores de su alimento (cantidad / 100 × valor; `NULL` si el alimento no lo tiene o ya no existe). Test: `test/unit/schema_v4_test.dart` parte de `test/fixtures/schema_v3.sql`.
- **v2 → v3** (`from < 3`): solo `ADD COLUMN`: `alimentos.nutricion_aproximada`, `alimentos.es_alimento`, `recetas.ultima_preparacion`, `ingredientes_receta.nota` e `items_lista.cantidad_minima`. Al abrir la app actualizada, el vigilante de recetas crea los alimentos de las recetas que ya se pueden contar. Test: `test/unit/schema_v3_test.dart` parte de `test/fixtures/schema_v2.sql` y compara tablas, columnas, índices y triggers con una instalación nueva.

- **v1 → v2** (`onUpgrade`, `from < 2`): crea `categorias`, `orden_pasillos` y `codigos_bascula`; añade `alimentos.categoria_id`, `establecimientos.formato_bascula`, `establecimientos.longitud_clave` y `compras.peso_g`; crea los índices nuevos; siembra las categorías por defecto (`sembrarCategorias`) y clasifica los alimentos existentes por su nombre (`clasificarAlimentos`). `onCreate` siembra las categorías igual. Las claves foráneas se desactivan durante la migración y se reactivan en `beforeOpen`.
- El test de migración parte de un volcado del esquema v1 con datos (`test/fixtures/schema_v1.sql`) y compara el resultado con una instalación nueva.

---

## Flujos principales

### Código de barras según el contexto

| Dónde | Código conocido | Código desconocido |
|---|---|---|
| Modo carrito / lista (**tienda**) | Ficha de precio | Aviso **"Producto no registrado"** y alta mínima: nombre, marca, presentación, contenido y precio. Crea un alimento **pendiente**, su presentación y la compra en una transacción (`RegisterFoodInStore`). **Nunca pide la tabla nutricional.** También permite "Es otra presentación de uno que ya tengo". |
| Registrar ingesta, Alimentos, vincular ingrediente (**casa**) | Abre o usa el alimento; si está pendiente, ofrece completarlo | Alta completa con tabla nutricional (y lectura de etiqueta) u "otra presentación de…" (`FoodFlows.foodForBarcode`) |
| Etiqueta de báscula en el **modo carrito** | Importe leído o calculado con el €/kg (ver [Etiquetas de báscula](#etiquetas-de-báscula-frescos-al-peso)) | Se elige o crea el alimento y la tienda aprende la etiqueta |
| Etiqueta de báscula en **casa** (`FoodFlows.scanAtHome`) | Se reconoce en cualquier tienda (`findAnyStore`); si la tienda usa formato peso, «Registrar ingesta de...» precarga los gramos | Aviso "aún sin aprender: escanéala una vez en el modo carrito" y se elige el alimento a mano. No se da de alta ningún código |

Siempre se puede escribir el código a mano.

### Carrito (`AddToCart`, `UpdateCartItem`, `RemoveFromCart`)

- **Sin lista** (`CartModeView.startWithoutList`, en Compras): basta con elegir la tienda. Se crea una lista «Tienda · fecha» con lo que se compra y se borra sola si se sale sin comprar nada.
- El artículo de la lista se elige así: si está en el carrito **de esta tienda**, ese; si no, un pendiente vinculado al alimento; si no, un pendiente sin vincular cuyo texto coincida (`findItemForFood(..., tienda:)`).
- Repetir un producto suma unidades a la misma compra **si es de la misma tienda**. Lo ya comprado en otra tienda no se toca: se registra otra compra (y otro artículo) en la actual.
- **Totales por tienda**: cada tienda es un ticket (`totalsByStore`, `ShoppingItemsState.totalesPorTienda`). La lista muestra un total por tienda y el general; el modo carrito, el de la tienda actual (con lo de otras tiendas aparte) y «Terminar compra», el total de esa tienda. La tienda se cambia desde el chip del AppBar.
- Desmarcar quita `compra_id` y conserva la compra. "Quitar del carrito" borra la compra.
- Total del carrito = Σ unidades × precio de las compras enlazadas.
- Marcar a mano un artículo muestra «Añadir precio» unos segundos; el aviso se quita al salir de la lista.
- Un pendiente sin vincular ("Fruta") se mete en el carrito eligiendo o creando su alimento: todo lo que se compra entra en el repertorio.
- **Al peso** (`AddToCart(alPeso: true, pesoG:)`): varios paquetes del mismo producto se acumulan en **una sola compra** (importe y peso sumados, 1 unidad). `PurchaseRecord.precioPorKiloCent` usa `compras.peso_g` si existe y, si no, el contenido de la presentación.
- La sección "Te falta" se agrupa por pasillos con el orden de la tienda actual.
- Al terminar se avisa de los productos nuevos que quedaron sin tabla nutricional.

### Categorías y orden de pasillos

- **Sugerencia por nombre** (`category_guesser.dart`): cada categoría por defecto tiene palabras clave y frases. Las frases tienen prioridad sobre las palabras sueltas; entre palabras gana la categoría con más coincidencias y, a igualdad, la de la palabra que aparece antes en el nombre ("Leche de coco" → Lácteos y huevos).
- **Agrupar por pasillos** (`groupByAisle`, en `aisle_grouping.dart`): un artículo vinculado usa la categoría de su alimento; uno de texto libre se clasifica por su nombre; lo que no encaja va a "Otros", al final. Dentro de cada grupo se respeta el orden de la lista.
- **Orden general y por tienda** (`CategoryRepository`): `reorder` guarda el orden general o el de una tienda; `resetStoreOrder` vuelve al general.
- **Dónde se ve**:
  - **Categorías y pasillos** (`CategoriesView`): reordenar arrastrando, selector "General / tienda", crear, renombrar, borrar y "Usar el general". Se abre desde Ajustes y desde el menú de la lista.
  - Formulario de alimento: categoría sugerida en vivo. Ficha: chip para cambiarla (`pickCategory`, `CategoryDropdown` en `widgets/category_widgets.dart`).
  - Pestaña Alimentos: chip de filtro por categoría (`kSinCategoria = 0` muestra los que no tienen).
  - Lista de compra: "Agrupar por pasillos" y "Ordenar por los pasillos de…" una tienda.
  - Historial de precios: **buscador** por nombre o marca (`TextFilter`: sin tildes ni mayúsculas, ß = ss, plural y sinónimos, dentro de las palabras) y tarjeta **"Gasto por categoría"** de los últimos 30 días o 3 meses (`PurchaseRepository.spendingByCategory`), fija arriba (se oculta mientras se busca; su altura máxima es el 42 % del espacio disponible, para que quepa con el teclado abierto); debajo, la última compra de cada producto, que se puede **borrar** deslizando o con pulsación larga (solo esa compra: el alimento se conserva y, si tenía otra anterior, aparece esa).

### Etiquetas de báscula (frescos al peso)

Una etiqueta de báscula es un EAN-13 que empieza por `2` (`ScaleLabel.parse`, en `scale_barcode.dart`):

- **Clave** (identifica el producto en la tienda): los primeros 7 dígitos, o 6 si la tienda usa un dígito de control del precio en la posición 7.
- **Valor**: siempre las cifras 8 a 12. Según la tienda es el **importe** en céntimos o el **peso** en gramos.

El mismo código significa cosas distintas en tiendas distintas, así que formato y productos se **aprenden por tienda** (`ScaleRepository`). En el modo carrito (`CartModeView._onScaleLabel`):

1. Primera etiqueta de una tienda: pregunta "¿importe X € o peso Y kg?" y guarda el formato (`setScaleFormat`).
2. Producto desconocido: se elige o crea con `FoodPickerView` y `LinkScaleCode` lo asocia a su presentación "Al peso" (creada si no existe).
3. Si otra bandeja difiere solo en la cifra 7, pregunta si es el mismo producto. Con un "sí", la tienda pasa a claves de 6 dígitos (`useShortKeys`, que recorta las claves ya aprendidas).
4. Formato peso: importe = peso × último €/kg de esa presentación en la tienda (`lastPricePerKiloCent`, `priceForWeight`). La primera vez se pide el importe.
5. `CartPriceSheet(alPeso: true)` pide el "Importe del paquete" sin unidades, y la compra se registra con su `peso_g`.

### Recetas (`nutrition_calculator.dart`, `recipe_food.dart`, `recipe_ideas.dart`)

El gestor de recetas sirve para tener **ideas de cosas que ya has preparado**, y cada receta se usa en el contador **como un alimento más**, apuntando los gramos de tu plato.

- **Ingredientes desde el buscador** (`IngredientSheet`): «Añadir ingrediente» abre el mismo buscador del contador (buscar, escanear o «Crear "X"» con el formulario completo y la lectura de etiqueta; solo alimentos, nunca el de la propia receta). Después se indica la cantidad en `g`/`ml` o en una porción del alimento (se puede crear una: «diente = 5 g»), una nota opcional («picada»), si es opcional y si se ignora en el cálculo. El **texto de la línea se genera solo** («2 dientes de ajo, picados»), así que nunca contradice a la cantidad, y el vínculo va con la fila (cambiar la cantidad no lo pierde).
- **Líneas por vincular**: las recetas antiguas, pegadas («Pegar lista») o importadas traen líneas de texto sin alimento. Se ven en naranja con «Buscar» y el asistente **Vincular automáticamente** (`SuggestIngredientLinks`: propone el alimento que mejor encaja y la cantidad leída; se revisa antes de guardar). No impiden guardar: la receta queda aproximada. Al importar una sola receta se pasa directamente a vincular sus ingredientes.
- **Ignorados en el cálculo** (`RecipeIngredient.ignorado`, v5): para lo que se usa pero no aporta o no se va a vincular (sal, agua, hojas para envolver, onoto). No suman aunque estén vinculados, no generan avisos (`calculateRecipeNutrition` los salta igual que a los opcionales), no están «por vincular» (`porVincular`) y `SuggestIngredientLinks` no los propone. Siguen en el detalle (marca «Ignorado en el cálculo»), en el modo cocina y en la lista de compra; a diferencia de «opcional», el texto de la línea no cambia. Se marcan con «Ignorar» en lo que falta del detalle (`RecipeActions.setIgnored`), en el menú ⋮ de la línea del formulario («Ignorar/Contar en el cálculo»), en la hoja del ingrediente y en «Vincular automáticamente».
- **Cálculo**: gramos de un ingrediente = la cantidad (`g`/`ml`) o `cantidad × gramos de la porción` ("dientes" ↔ "diente"). `total = Σ gramos/100 × valor por 100`. `peso = peso_final_g ?? Σ gramos`. **Por porción** = total / porciones. "Sal/pimienta/agua al gusto" (sin cantidad) no bloquean el cálculo; los ingredientes opcionales e ignorados no cuentan, ni los vinculados a un alimento sin tabla nutricional (v7).
- **Exacta o aproximada**: es **exacta** con todos los ingredientes completos **y** el peso final. Si no, se calcula **con los datos que hay** y es **aproximada**: se avisa en la receta (con la lista de lo que falta y su acción: Vincular, Cantidad, Añadir peso, Completar), en la ficha del alimento y al añadirlo en el contador («no se ha introducido el peso total final de la preparación…»).
- **Peso final** (`SetRecipeFinalWeight`, `FinalWeightDialog`): se introduce después de cocinar, desde la receta, desde el formulario (botón de báscula del campo) o al final del modo cocina. «En la olla»: peso total menos el de la olla, elegida de las **ollas guardadas** (`CookingPotRepository`, en SharedPreferences, clave `recipientes_cocina`; viajan en el respaldo completo). Se gestionan en **Ajustes → Recipientes de cocina** (`CookingPotsView`) y, al pulsar «Cocinar», después de las raciones se elige en cuál se va a cocinar (`ChoosePotSheet`: uno guardado, uno nuevo pesado en ese momento o ninguno); al pesar la preparación ya viene descontado. Si se cocinó escalada, el peso se guarda referido a la receta original. Marca la receta como preparada ese día.
- **Alimento de la receta** (`SyncRecipeFoods`): «Nombre · Receta» (`preparado`, `nutricion_origen = 'calculado'`, tabla por 100 g, porción «porción» = peso de una ración y `nutricion_aproximada`). Se crea en cuanto se conocen kcal, proteínas, grasas y carbohidratos y desde entonces **se actualiza solo**: lo llama `SaveRecipe` y un **vigilante** (`recipeFoodSyncProvider`, escuchado en `MainShell`) que reacciona a cualquier cambio en recetas, ingredientes, alimentos o porciones (completar la tabla de un ingrediente, importar, restaurar...). Solo escribe lo que cambia, así que su propia escritura no vuelve a escribir.
  - **Nunca sobrescribe otro alimento**: si «Nombre · Receta» ya es de un alimento que no es de ninguna receta, la receta avisa y se queda sin el suyo hasta que se renombra. Un «preparado» huérfano con ese nombre (receta borrada, repertorio importado) se adopta. Un vínculo antiguo a un alimento que no es «preparado» (lo dejaba el antiguo «Añadir a mis alimentos» al coincidir el nombre) se suelta sin tocar ese alimento.
  - Las recetas que usan el alimento de otra se calculan después de ella; un bucle (A contiene B y B contiene A) se corta sin contar ese ingrediente (`IngredientIssueKind.circular`).
  - **Borrar una receta conserva su alimento** (se puede seguir registrando). Renombrarla lo renombra. Los nombres de receta son únicos (sin tildes ni mayúsculas). Editar a mano la tabla de ese alimento muestra un aviso naranja (se sobrescribirá); completarlo desde el contador lleva a la receta.
  - En su ficha, «Ingredientes a la lista» lleva los **ingredientes** de la receta a una lista (no el alimento), y no se ofrecen «Registrar compra», presentaciones ni precios: se compran los ingredientes.
- **Escalar para verla** (`recipeScaleProvider`, `recipe_scale_widgets.dart`): raciones (o ×½, ×1, ×1½...) en un **recuadro resaltado arriba del detalle** («¿Para cuántas raciones?»; sustituye al chip de porciones), con «Más»/«Menos» o **escribiendo el número** (tocando la etiqueta); con otra escala, bajo «Ingredientes» se recuerda para cuántas raciones son. Las cantidades, el modo cocina, la lista de compra y el peso final usan esa escala (`scaledIngredientText`). No cambia la receta guardada.
- **Cocinar** (`CookModeView.open`): lo primero es «¿Cuántas raciones?» (`ChooseServingsSheet`, parte de la escala del detalle y la deja en `recipeScaleProvider`); después, el recipiente (`ChoosePotSheet`) y el modo cocina, que muestra las cantidades para esas raciones. Cancelar cualquiera de las dos preguntas no abre el modo cocina.
- **Escalar la receta guardada** (`recipe_scaling.dart`: `scaleRecipe`, `scaleIngredient`): multiplica las cantidades de los ingredientes vinculados, reescribe los números de las líneas de texto y escala el peso final (a 0,1 g); la tabla por 100 g no cambia porque las proporciones son las mismas. Dos caminos:
  - En el **formulario**, al guardar con otras porciones se pregunta «¿Ajustar las cantidades?»: *Ajustar cantidades* (escala todo) o *Solo cambiar el número* (los mismos ingredientes se reparten entre más o menos porciones).
  - En el **detalle**, con una escala distinta de la original, **«Guardar como receta nueva»** (`SaveScaledRecipeCopy`): una receta aparte («Nombre (1 ración)», editable y único) con su propio alimento, sin favorita ni última preparación; la original no cambia.
- **Texto escalado** (`scaledIngredientText`, compartido por la vista y el guardado): una línea que generó la app se rehace (plurales correctos); una con texto propio (importada y vinculada después) que dice la misma cantidad que la guardada conserva su texto («(para el guiso)») y cambia sus números; si no coincide, se rehace. Entiende fracciones («1½», «1/2», «1 y 1/2»), rangos («2-3», «2 a 3»), la cantidad al principio de un paréntesis («(120 gramos)», «(1 taza, para…)») o al final («Harina 200 g»), y pasa a g/ml por debajo de 1 kg/1 L y a kg/L desde 1000 g/ml («1,8 kilogramos» ×0,01 → «18 g»). Una línea sin cantidad muestra «(×2)» en la vista y se queda igual al guardar («Sal al gusto»).
- **Lista de compra** (`AddIngredientsToShoppingList`): cada línea se lleva con su cantidad escalada; si se sabe en g/ml (cantidad, porciones o lo escrito) se guarda como **mínimo** (`items_lista.cantidad_minima`). Si el artículo ya estaba pendiente, se **suma** (dos recetas con arroz).
  - **Ingredientes repetidos** en la misma receta (mismo alimento vinculado o mismo nombre, sin las notas «, para el sofrito», «(para la masa)», «para la masa» o «para freír», pero no «para arepas»: `shoppingItemName`/`shoppingItemKey`) entran como **un solo artículo con la suma**. Solo al llevarlos a la lista: la receta no cambia.
  - **Medidas de cocina → medidas de la tienda** (`shopping_quantity.dart`, `kMedidasDeCocina`, valores de referencia aproximados): taza y vaso 250 ml, cucharada 15 ml, cucharadita 5 ml, galón 3785 ml, onza 28,35 g y libra 453,6 g. Un alimento vinculado usa antes el peso de su porción («taza» de harina = 130 g) y junta g y ml en su unidad (como `gramsForIngredient`). Lo que no tiene equivalencia (dientes, pizcas, latas, hojas...) se suma en su unidad: `ShoppingQuantity` guarda una cantidad por unidad y se muestra «750 g + 3 dientes».
  - Para sumar a un artículo que ya estaba se relee su cantidad (`ShoppingQuantity.leer`, con el mínimo exacto si lo tiene); una cantidad escrita a mano («un saco», «2-3») no se reescribe. La lista muestra «mín. 750 g → 1 × Paquete 1 kg» con el envase que la cubre con menos sobrante (`suggestPackage`, según el contenido de las presentaciones). Cambiar a mano la cantidad o el alimento quita el mínimo.
- **Ideas** (`recipe_ideas.dart`): «Sugiéreme algo» propone una receta al azar en la que pesan las favoritas y las que hace tiempo que no preparas (las de los últimos días casi nunca), con «Otra» sin repetir. En «Por nombre» se ordena por favoritas, «hace más tiempo que no la preparas» o «preparadas hace poco» y se filtra por categoría. `ultima_preparacion` se guarda al pesar la preparación, al terminar el modo cocina o con «La he preparado hoy», y se ve en la lista («hace 3 semanas»).
- **Modo cocina**: ingredientes (escalados) y pasos en grande. Al empezar recuerda los datos que faltan, porque el envase está en la mano para leer la etiqueta; al terminar pide el peso.

### Artículos que no son alimentos

- `alimentos.es_alimento = false`: limpieza, higiene, hogar... Se dan de alta con el interruptor «Es un alimento» (formulario y alta rápida en la tienda), propuesto por el nombre (`pareceNoAlimentario`: categorías Limpieza e Higiene y cuidado personal).
- No tienen tabla nutricional, **nunca están pendientes**, no salen en el buscador del contador ni como ingredientes (`search(soloAlimentos: true)`) y no se pueden registrar en el día. Se compran, se escanean y guardan su historial de precios y €/kg como cualquier producto. Filtro «No alimentarios» en Alimentos.

### Alimentos sin tabla nutricional

- `alimentos.sin_tabla = true` (v7): un alimento que se vende **sin tabla nutricional** (romero seco en frasco, especias, hierbas). Se marca con el interruptor «Sin tabla nutricional» del formulario (también al completar un pendiente, y al crear un ingrediente); el formulario deja de pedir la tabla y la guarda vacía. No se ofrece en el alimento de una receta (su tabla se calcula).
- **Nunca está pendiente** (`Food.conTabla`, `kPendienteSql`): no sale en Alimentos → Pendientes ni en la insignia. Lista y ficha lo muestran con el chip «Sin tabla»; la ficha no ofrece «Añadir al día» y explica cómo quitar la marca.
- **No se registra en el día**: `AddFoodToMeal` lo rechaza y `FoodFlows.registerIntake` lo explica.
- **Sigue siendo un alimento**: sale entre los ingredientes posibles, se compra y tiene precios e inventario. En una receta **no cuenta en el cálculo**, como un ingrediente ignorado: `calculateRecipeNutrition` lo salta (ni suma ni pide cantidad ni datos), así que no deja la receta aproximada. El detalle y el formulario de la receta marcan la línea «Sin tabla nutricional: no cuenta».

### En casa (inventario)

Una **estimación** de lo que hay en casa que se corrige contando. Dominio puro en `stock_estimate.dart` (cálculo), `stock_text.dart` (textos, historial y botones del recuento), `cooking_stock.dart` (lo que gasta un cocinado) y `home_stock.dart` (la pantalla); datos en `InventoryRepository` (`watchAll`/`watchFor` devuelven `FoodStockData`: el alimento, sus presentaciones, porciones, compras, lo comido, los movimientos y los ajustes); providers en `inventory_provider.dart`.

- **Qué suma y qué resta**: las **compras** (unidades × contenido de la presentación, o `peso_g`) y lo **comido** (`items_comida.cantidad` con `alimento_id`) se leen **en vivo** de sus tablas: editar el carrito, quitar una compra o borrar una comida se refleja solo, sin copiar nada. Lo demás son `movimientos_inventario`: recuentos, cocinados y gastos. Cuando el día se vacía (`clearMealsAndItems`: exportar o descartar el día), lo comido se **pliega** antes en movimientos `comida` (uno por alimento y día) para que no vuelva a sumarse; «Eliminar Día» borra las comidas como si no se hubieran comido.
- **Cálculo** (`estimateStock`): parte del último recuento o saldo (el «ancla») y recorre los días: suma compras y cocinados, resta lo comido y gastado y **nunca baja de 0**. Si tuvo que recortar (se gastó más de lo que constaba), `faltanCompras` avisa de que quizá faltan compras por anotar, mientras no haya entradas después. Un recuento guarda `previo_dia` (lo que ya sumaba ese día antes de contar), así que el ancla vale `cantidad − previo_dia` al empezar el día y lo de antes del recuento no se cuenta dos veces.
- **Unidad**: la del alimento (g o ml), o `ud` si la presentación de referencia (la última comprada con contenido) es de unidades («cartón de 18 huevos»). Para pasar de unidades a gramos (lo comido) se usa el peso de una unidad (`unitWeight`: porción «unidad», «ud.», «pieza», la que empieza como el nombre del alimento o la única). Si falta el contenido del envase o ese peso, la ficha avisa (`StockIssueKind`) y «Indicar» lo pide.
- **Seguido**: todo lo comprado, contado o cocinado, salvo lo que se deja de seguir (`inventario_alimentos.seguir = false`) o está archivado. Lo que no se sigue no muestra nada.
- **Fiabilidad**: alta = contado hace ≤ 7 días; media = contado hace ≤ 30 días o con una compra o un cocinado en los últimos 7; baja, el resto. Un `saldo` no cuenta como recuento.
- **Se acaba**: `agotado` (menos de media unidad en `ud`; en g/ml, menos del 2 % del envase de referencia, como poco 0,5), `quedaPoco` (hasta el mínimo indicado o, sin mínimo, por debajo de un 25 % de lo habitual: la compra media, en un plato lo último cocinado y, si no, un envase) y `quizaPoco` (por el **ritmo de compra**: con 3 días de compra o más, ya pasó el intervalo habitual desde la última y no está contado esta semana). En «Lo que se acaba, a la lista» los `quizaPoco` salen sin marcar.
- **Recuento rápido** (`StockCountSheet`, dos toques: abrir y elegir): «Se acabó», ¼, ½, ¾, 1, 1½, 2 y 3 envases de la presentación de referencia, números en `ud`, partes del plato cocinado («Todo») o una cantidad escrita. Tras guardar, un `SnackBar` con «Deshacer» borra el movimiento. «Gasté uno» (`SpendStock`) resta un envase o una unidad.
- **Platos**: el alimento de una receta suma al cocinarla (peso final, o la suma de los ingredientes, por la escala) y resta lo que se come de él; sus ingredientes se restan **al cocinar**, no al comer, para no contarlos dos veces. Lo anota `RegisterCooking` desde «La he preparado hoy» y al terminar el modo cocina (`CookedStockSheet`: cada ingrediente marcado salvo los opcionales, cantidades editables); `UndoCooking` borra el `grupo`.
- **Receta → lista**: `AddToShoppingListDialog.showForRecipe` muestra lo que hay en casa de cada ingrediente y deja sin marcar los que alcanzan (no agotados, con cantidad suficiente y fiabilidad no baja).
- **Historial** (`stockHistory`): compras, lo apuntado, recuentos, saldos, cocinados y gastos con su signo. Se pueden borrar los movimientos salvo el `saldo`; las compras y comidas se borran en su sitio.

---

## Exportar, importar y compartir

Todo se guarda y se abre con el selector del sistema (SAF en Android, sin permisos de almacenamiento). "Importar" detecta el tipo de archivo por su contenido.

| Formato | Contenido | Al importar |
|---|---|---|
| **Repertorio** `.json` (`RepertoireCodec`) | Alimentos con porciones, presentaciones y categoría (por nombre); recetas opcionales (con los ingredientes vinculados por `uuid`). **Sin datos personales**: ni comidas, ni compras, ni precios, ni uso, ni lo que hay en casa, ni ajustes. | **Fusiona** (`ImportRepertoire`) |
| **Respaldo completo** `.json` (`FullBackupService`) | Todas las tablas tal cual (incluidas `categorias`, `orden_pasillos`, `codigos_bascula` y, desde v6, `movimientos_inventario` e `inventario_alimentos`) + ajustes (SharedPreferences) | **Reemplaza** todo, en una transacción, después de guardar una copia automática del estado actual (`respaldo_automatico_*.json` en documentos). Un respaldo anterior a v2 se restaura y después se siembran las categorías y se clasifican los alimentos. Si el respaldo es anterior a la lista de frutas y verduras (no trae `catalogo_frutas_version`), esa marca se borra y la lista se vuelve a incorporar sola |
| **TSV** (`FoodsTsvCodec`) | `uuid nombre marca tipo unidad codigos kcal grasas grasas_saturadas carbohidratos azucares fibra proteinas sal categoria es_alimento sin_tabla` (TAB; celdas vacías = desconocido; `es_alimento` = `no` en los artículos que no son alimentos; `sin_tabla` = `sí` en los alimentos sin tabla nutricional, v7) | Fusiona. Las columnas se leen por nombre: acepta archivos sin `categoria`, `es_alimento` ni `sin_tabla` y **también la cabecera antigua** `id alimento kCal grasas carbohidratos proteinas` |
| **`.db` antiguo** (`LegacyData`) | `db_alimentos` de versiones anteriores | Fusiona los alimentos |
| Recetas `.txt`/JSON/CSV (`RecipeTextCodec`) | Recetas sueltas | Omite las que ya existen por nombre |
| CSV diario / historial de precios | Exportación (TAB, extensión `.csv`) | — |

Estructura del repertorio: `{"formato": "cal_counter/repertorio", "version": 1, "exportado", "alimentos": [{"uuid", "nombre", "marca", "tipo", "unidad", "categoria", "es_alimento", "sin_tabla", "nutricion": {..., "origen", "aproximada"}, "porciones": [...], "presentaciones": [...]}], "recetas": [{..., "ingredientes": [{"texto", "alimento_uuid", "cantidad", "unidad", "opcional", "nota", "ignorado"}]}]}`. Los campos desconocidos se ignoran y las versiones mayores más nuevas se rechazan con un mensaje claro. `es_alimento` (solo si es `false`), `aproximada` (solo si es `true`) y `nota` son campos añadidos y opcionales (v3), igual que la `unidad` de una presentación (v4, solo si es `"ud"`) el `ignorado` de un ingrediente (v5, solo si es `true`) y el `sin_tabla` de un alimento (v7, solo si es `true`), sin cambiar la versión del formato: un archivo anterior se lee igual y una versión anterior de la app los ignora. El alimento de una receta viaja como un alimento más («Nombre · Receta»); en el destino la receta lo adopta.

**Categorías en el intercambio**: viajan siempre **por nombre**, nunca por id. `categoria` es un campo opcional (añadido sin cambiar la versión del formato); si la categoría no existe en el destino, se crea. Al fusionar, un alimento local conserva su categoría y solo toma la importada si no tenía ninguna.

**Fusión** (`ImportRepertoire`, todo en una transacción y con vista previa):

1. **Emparejado**: cada alimento importado busca su pareja local por **uuid**, luego por **código de barras** y luego por **nombre y marca** (sin tildes ni mayúsculas).
2. **Sin pareja**: se crea conservando su uuid.
3. **Con pareja**:
   - Se rellenan los huecos de la tabla nutricional.
   - Si ambos tienen valores distintos, se aplica la política: *Conservar los míos* (por defecto) o *Usar los importados*.
   - Se añaden las porciones y presentaciones que falten. Un código que ya es de otro alimento se ignora y se informa.
4. **Recetas**: se emparejan por uuid o nombre; las que ya existen se omiten. Su alimento («Nombre · Receta») lo adopta la receta en cuanto el vigilante la pone al día.
5. **Resultado**: importar dos veces el mismo archivo no duplica nada.

**Primer arranque** (`OnboardingView`, solo con el repertorio vacío):

- **Importar mis datos de la versión anterior**: aparece si existe `db_ctrl_calorias.db` y migra todo con `MigrateLegacyData`, según el Apéndice A del plan:
  - Cada producto pasa a ser un alimento envasado, con la tabla de su alimento vinculado.
  - Las compras pasan a céntimos.
  - Se migran las listas con el carrito, las recetas y las comidas.
  - El archivo antiguo **no se modifica**.
  - En *Datos y respaldos* el aviso «Hay datos de la versión anterior de la app» ofrece **Importar** o **Descartar**: descartar borra `db_ctrl_calorias.db` (y sus archivos `-journal`/`-wal`/`-shm`) con `discardLegacyDatabase`, previa confirmación, y marca `migracion_legado_hecha` para que el aviso no vuelva.
- **Catálogo base (retirado)**: las versiones anteriores ofrecían 678 alimentos genéricos (`alimentos_base.json`). Ya no se incluye en la app; las instalaciones que lo cargaron lo conservan y el archivo queda en `test/fixtures/alimentos_base_v1.json` para comprobar que la lista nueva no choca con él.
- **Frutas, verduras y hortalizas**: 229 alimentos en `assets/semilla/frutas_verduras.json` con el nombre en español y en alemán («Manzana con piel, cruda / Apfel mit Schale, roh»). La tabla sale de CIQUAL 2025 (ANSES; carbohidratos sin fibra y proteína bruta, como las etiquetas de la UE) cuando publica cifra para kcal, proteínas, grasas y carbohidratos, y si no, del alimento entero en USDA SR Legacy (FoodData Central; carbohidratos con fibra). Ningún valor está estimado: lo que la fuente no publica queda vacío. Lleva porciones caseras de USDA y una nota con la fuente y su código. Se carga en la bienvenida («Empezar con frutas y verduras»); en una instalación que ya tenía datos se incorpora sola, una vez, la primera vez que se abre la app tras actualizar (y no vuelve aunque se borren alimentos). También se puede añadir desde *Datos y respaldos → Catálogos incluidos*. Lo genera `tool/semilla/generar_frutas_verduras.py`; criterios y lista completa en `docs/FRUTAS_VERDURAS.md`.
- **Carnes, aves y despensa (para importar)**: `docs/alimentos/carnes_aves_y_despensa.json`, 42 alimentos (cortes de res y cerdo, aves, vísceras y los ingredientes del guiso de la hallaca) que se importan desde *Datos y respaldos → Importar*. Base CIQUAL 2025; los nutrientes que CIQUAL no da como cifra se completan con el equivalente de USDA SR Legacy y la nota de cada alimento dice cuáles. Lo genera `tool/semilla/generar_carnes_aves_despensa.py`; criterios y lista en `docs/alimentos/carnes_aves_y_despensa.md`.
- **Restaurar o importar** un archivo.
- **Empezar vacío.**

---

## OCR de etiquetas

Desde el formulario de alimento, *Leer la etiqueta con la cámara* sigue estos pasos:

1. Foto con `image_picker` (cámara o galería).
2. Reconocimiento de texto con **ML Kit** en el dispositivo (`MlKitLabelRecognizer`, modelo latino incluido: sin internet).
3. Interpretación con `NutritionLabelParser`, que es Dart puro y está probado con textos reales:
   - Agrupa en filas las líneas que están a la misma altura, porque el OCR devuelve las columnas por separado.
   - Reconoce las etiquetas UE en español, portugués, francés, inglés, italiano y alemán (incluidos "Brennwert" y "Eiweiß", también leído como "Eiweiss" o "EiweiB").
   - Toma la columna "por 100 g/ml" e ignora los % de ingesta de referencia.
   - Energía: usa las kcal; si solo hay kJ, divide entre 4,184.
   - Corrige errores típicos del OCR (`O`→`0`, `l`→`1`, comas sueltas).
   - "<0,5 g" (también "≤", "menos de" y "weniger als", con o sin espacio), "trazas" y "Spuren" cuentan como 0. Con ">6 g" (también "≥", "más de" y "mehr als") toma el mínimo y lo marca como dudoso. Con sodio o Natrium, `sal = sodio × 2,5`.
   - Si solo hay valores por ración y lee su peso, los convierte a 100 g. También lee el contenido neto ("Peso neto", "Nettofüllmenge", "Inhalt"…).
   - Marca como dudosos los valores sin unidad o incoherentes (saturadas > grasas, azúcares > hidratos, kcal que no cuadran con los macros).
4. Hoja de revisión (`LabelReviewSheet`) con la foto, los valores y avisos. Los valores pasan al formulario y **nunca se guardan sin que el usuario confirme**. El origen queda como `etiqueta_ocr`.

El reconocedor se inyecta con `labelRecognizerProvider` (sustituible en tests).

---

## Calorías: objetivos, TDEE y día

- **Objetivos**:
  - `proteinas = peso × g/kg`
  - `grasas = peso × g/kg`
  - **carbohidratos = residuo calórico**: `(kcalObjetivo − (proteinas·4 + grasas·9)) / 4`, nunca negativo
  - Una sola implementación: getters `proteinsRequired`, `fatsRequired` y `carbsRequired` de `UserSettings`.
- **TDEE** (`PersonalDataView`, Ajustes → Datos personales):
  - Con % de grasa corporal válido: **Katch-McArdle**, `TMB = 370 + 21,6 × masa magra` (el sexo no interviene y su selector se deshabilita).
  - Si no: **Mifflin-St Jeor**, `10·peso + 6,25·altura − 5·edad + (5 | −161)`.
  - `TDEE = TMB × factor de actividad`.
- **Pantalla**: «Balance nutricional del día» con las calorías (anillo, consumidas / objetivo y restantes) y los tres macronutrientes; debajo, los totales de grasas saturadas, azúcares y sal (solo suman los alimentos que los indican, con un aviso si a alguno le falta), y los botones «Registrar ingesta de...» y «Gestionar ingestas del día».
- **Agregar** (`AddFoodToMeal`): `factor = cantidad / 100` sobre la tabla del alimento (también saturadas, azúcares y sal, que quedan `NULL` si el alimento no los tiene). **Editar la cantidad** (`updateMealItem`) aplica `ratio = nueva / anterior` sobre lo ya guardado, sin volver a consultar el alimento.
- **Comidas**: se nombran `Comida_N` con `nextMealName` (el mayor N + 1, nunca un nombre que ya exista). La cantidad sugerida es el máximo que cabe en todas las metas restantes. Las porciones caseras aparecen como atajos.
- **Exportar el día** (`ExportDayToCsv`): TAB, cabecera `nombre_comida\tcantidad\talimento\tgrasas\tcarbos\tproteinas\tkcal`, fila final `Total`. **Tras exportar con éxito vacía `comidas` e `items_comida`.**
- **Nuevo día** (`CheckNewDayOnStartup`): al abrir la app **o al volver a primer plano** (`AppLifecycleListener` → `HomeNotifier.syncToday()`), si hay items **y** la última fecha es anterior a hoy, se ofrece exportar o descartar el día anterior. Si la app quedó abierta pasada la medianoche, el contador pasa solo al día nuevo.
- **Decimales**: los campos numéricos aceptan coma o punto, y Material está en español (`flutter_localizations`, `es-ES`).
- **Widget «Balance del día»** (pantalla de inicio de Android, 4 × 2 celdas, redimensionable): los cuatro anillos de hoy con el porcentaje, lo consumido / el objetivo y lo que queda o el exceso. Tocarlo abre la app.
  - **Lo dibuja Android** (`BalanceWidget.kt`: `AppWidgetProvider`, `RemoteViews` con `layout/widget_balance.xml`; los anillos se pintan como `NutrientRing` en mapas de bits). Sin paquetes de Flutter.
  - **La app le envía los datos** por el canal `cal_counter/widget` (`AndroidHomeScreenWidget`, `homeScreenWidgetProvider`): `balanceWidgetDataProvider` reúne los totales de `homeProvider`, los objetivos de `settingsProvider` y los colores de los anillos de la paleta (claro y oscuro), y `balanceWidgetSyncProvider` (escuchado en `MainShell`) los envía cuando cambian; datos iguales no se reenvían. Android los guarda en sus `SharedPreferences` (`widget_balance`) y redibuja los widgets colocados.
  - **Cambio de día sin abrir la app**: si los datos son de otro día, el widget muestra el día vacío con los objetivos. Una alarma inexacta (sin despertar el móvil) lo redibuja poco después de medianoche, y también al cambiar la hora o la zona horaria. Sin actualización periódica.
  - **Claro y oscuro**: sigue el modo del sistema. En Android 12+ el lanzador recibe los anillos en las dos versiones y cambia solo; antes se pintan con el modo del momento. Fondo y textos en `values/` y `values-night/widget_balance.xml`.
  - **Estilo** (`WidgetStyle` en `home_screen_widget.dart`; Ajustes → Apariencia → «Widget de la pantalla de inicio», con vista previa; `widgetStyleProvider` guarda el nombre de cada opción en `widget_<opción>`). El mensaje lleva **valores, no nombres** (`opacidadFondo`, `escalaTexto`, `grosor`, más `colores` y `forma`), para que las tablas solo estén en Dart. El fondo es una `ImageView` (`@id/fondo`) aparte de los anillos, para cambiar su forma, su opacidad y su color con `RemoteViews`.
    - **Fondo** (`WidgetFondo`): opaco, translúcido (65 %) o transparente. Sin fondo, la tinta sale del fondo de pantalla (`WallpaperColors`: `HINT_SUPPORTS_DARK_TEXT` en Android 12+, luminancia del color principal en 8.1–11; si no se sabe, texto claro): texto oscuro, o texto claro con sombra y los colores del modo oscuro con `layout/widget_balance_sombra.xml` (copia de `widget_balance.xml` con los estilos `.Sombra`, porque la sombra no se puede poner desde el código; un test comprueba que son iguales). Se recalcula cada vez que se redibuja el widget, no al cambiar el fondo de pantalla.
    - **Colores** (`WidgetColores`): la paleta de la app o los del sistema (Material You, solo Android 12+; antes, los de la app): fondo (filtro de color sobre `@id/fondo`) y textos en `values-v31`/`values-night-v31/widget_sistema.xml`, y anillos con los acentos `system_accent1/3/2` (tono 600 en claro, 200 en oscuro) y el acento principal girado 40°.
    - **Forma** (`WidgetForma`): las esquinas del sistema (`widget_fondo.xml`, en Android 12+ con `system_app_widget_background_radius`), recta, redonda o píldora (`widget_fondo_recta/redonda/pildora.xml`); la píldora añade margen a los lados.
    - **Tamaño del texto** (`WidgetTexto`: 0,85, 1 o 1,2 × 12/11 sp) y **grosor de los anillos** (`WidgetGrosor`: 6, 9 o 13 % del diámetro). El tamaño del widget lo pone el lanzador: el código lee su hueco (`getAppWidgetOptions`, y `onAppWidgetOptionsChanged` al estirarlo), da a los textos el mismo tamaño en las cuatro columnas (el pedido o el que quepa, mínimo 7 sp, con el tamaño de letra del sistema) y como mucho la mitad del alto; los anillos ocupan el resto.

---

## Configuración Android

- **Toolchain**: AGP 9.1.0, Gradle 9.3.1 y KGP 2.4.0, con `android.builtInKotlin=false` y `android.newDsl=false`, los mismos flags que la plantilla de Flutter 3.47 (su plugin de Gradle aún no soporta `newDsl=true`). Con `builtInKotlin=false` cada plugin aplica KGP. Revisar al actualizar Flutter.
- **`file_picker` 13+**: la 11 omitía KGP bajo AGP 9 y su código Kotlin no se compilaba. Desde la 12, `saveFile(fileName:, bytes:)` escribe el archivo con SAF y devuelve `Uri?` (se muestra con `AppUtils.formatRutaGuardada`), y `pickFile()` devuelve un `PlatformFile?` que se lee con `readAsBytes()`.
- **`google_mlkit_text_recognition` ^1.0.3**: desde la 0.17 usa el Kotlin integrado de AGP. La 0.16 aplicaba KGP por su cuenta y Flutter 3.47 avisaba de que versiones futuras no compilarán con plugins así.
- **R8** (`android/app/proguard-rules.pro`): `-dontwarn` para los reconocedores de chino, devanagari, japonés y coreano que referencia ML Kit pero que la app no incluye (solo usa el alfabeto latino). Sin ellas, `flutter build apk --release` falla en `minifyReleaseWithR8`.
- **SQLite**: la incluye el paquete `sqlite3` mediante *build hooks*. Durante el build descarga binarios precompilados, así que el build necesita internet.
- **Permisos**: `CAMERA` (escáner de códigos con `mobile_scanner` y fotos con `image_picker`), con `uses-feature camera required=false`: sin cámara se escribe el código a mano. **Sin permisos de almacenamiento**: importar y exportar usa SAF.
- **Sin `INTERNET` en release**: ML Kit lo añade para su telemetría (`com.google.android.datatransport`) y el manifiesto principal lo quita con `tools:node="remove"`. Los manifiestos de debug y profile lo declaran para las herramientas de Flutter.
- **Firma de release** opcional con `android/key.properties` (no versionado: `storeFile`, `storePassword`, `keyAlias`, `keyPassword`). Sin él se firma con la clave de debug.
- **iOS**: `Info.plist` incluye `NSCameraUsageDescription` y `NSPhotoLibraryUsageDescription`. No se ha probado en iOS.
- `file_saver` se eliminó (aplicaba KGP y bloqueaba la toolchain); no reintroducirlo.
- **Nombre visible: «CalCounter»** (`android:label` del manifiesto y `title` de `MaterialApp`, que es el de la lista de apps recientes). El paquete, la base de datos, los nombres de archivo y los formatos de intercambio (`cal_counter/repertorio`, `cal_counter/respaldo`) siguen siendo `cal_counter`: cambiarlos rompería los respaldos ya guardados.
- **Widget «Balance del día»**: receptor `.BalanceWidgetProvider` (no exportado) en el manifiesto, `xml/widget_balance_info.xml` y el canal en `MainActivity`. Ver [Calorías: objetivos, TDEE y día](#calorías-objetivos-tdee-y-día).
- **Icono**: anillo de progreso abierto con una hoja (una manzana), sobre fondo violeta. Adaptativo (`mipmap-anydpi-v26/ic_launcher.xml`: fondo, frente y capa monocroma para el icono temático de Android 13+) y clásico (`ic_launcher.png`) para Android 7. Todo lo genera `tool/icono/generar_icono.py` (Pillow y numpy) a partir de su geometría y sus colores, junto con el logo en `docs/marca/` (`icono.svg`, `simbolo.svg` sin fondo, `icono_1024.png` e `icono_play_512.png` para la ficha de Google Play). No editar los PNG a mano: cambiar las constantes del script y volver a ejecutarlo.

---

## Dependencias

| Paquete | Uso |
|---|---|
| `flutter_riverpod` 2.6 | Estado e inyección de dependencias |
| `drift`, `drift_flutter`, `sqlite3` | Base de datos (Drift sobre SQLite incluida, FTS5) |
| `uuid` | Identidad global de alimentos, presentaciones y recetas |
| `mobile_scanner` | Escáner de códigos de barras (ML Kit incluido) |
| `google_mlkit_text_recognition` (1.0), `image_picker` | OCR de etiquetas |
| `file_picker` | Guardar/abrir archivos con SAF |
| `path_provider`, `path` | Directorios (base de datos antigua, temporales, copia automática) |
| `shared_preferences` | Ajustes del usuario y tema |
| `csv`, `intl`, `equatable` | CSV diario, formato es-ES, igualdad de entidades |
| dev: `drift_dev`, `build_runner` | Generación de código de Drift |
| dev: `flutter_lints`, `plugin_platform_interface` | Análisis; mock de `file_picker` |

---

## Pruebas

- `test/unit/db_repositories_test.dart`: repositorios Drift en memoria: claves foráneas y cascadas, FTS (tildes, prefijos, dentro de las palabras desde 4 letras, sinónimos, código), duplicados, archivado, pendientes, porciones, compras y purga, alta en tienda (transaccional), carrito, recetas, comidas y CSV.
- `test/unit/domain_services_test.dart`: GTIN, céntimos, cantidades de ingredientes, `NutritionFacts` y cálculo nutricional de recetas.
- `test/unit/backup_test.dart`:
  - repertorio de ida y vuelta, importar dos veces, huecos y conflictos, emparejado por código y versiones
  - TSV (incluido el formato antiguo)
  - respaldo completo
  - lectura del `.db` de la v1.2 (`test/fixtures/`) y migración completa de una instalación antigua
- `test/unit/nutrition_label_parser_test.dart`: 23 casos: una y dos columnas, ruido de OCR, solo kJ, multilingüe, alemán, ración, sodio, trazas, "<" y ">", incoherencias, agrupación por geometría y peso neto.
- `test/unit/balance_widget_test.dart`: widget «Balance del día»: mensaje a Android (claves que lee `BalanceWidget.kt`), sin la parte nativa o fuera de Android no falla, y la app envía los anillos de hoy al abrir y al cambiar una ingesta, los objetivos o la paleta (no los reenvía si no cambian).
- `test/unit/schema_v7_test.dart`: **migración v6 → v7** (desde `test/fixtures/schema_v6.sql`): los alimentos existentes siguen con su tabla (y los pendientes, pendientes), marcar uno sin tabla lo saca de los pendientes y el esquema queda idéntico a una instalación nueva.
- `test/unit/no_table_test.dart`: alimentos sin tabla nutricional: nunca pendientes (también en SQL y en el filtro), fuera del contador, fuera del cálculo de las recetas (con y sin cantidad; el alimento de la receta sale exacto y nunca se marca), repertorio (solo si es verdad; al importar rellena el hueco de un alimento vacío y no pisa la marca local), TSV y respaldo completo (también los anteriores, sin la columna).
- `test/unit/schema_v6_test.dart`: **migración v5 → v6** (desde `test/fixtures/schema_v5.sql`): crea las tablas de «En casa» sin tocar lo que había y deja el esquema idéntico a una instalación nueva.
- `test/unit/inventory_test.dart`: «En casa» sin base de datos: compras, comidas y recuentos del mismo día, recorte a 0 y compras que faltan, unidades y peso de una unidad, fiabilidad, ritmo de compra, «se acaba», textos («≈ 600 g (1½ paquetes)»), botones del recuento, historial, la pantalla agrupada y lo que gasta un cocinado.
- `test/unit/inventory_db_test.dart`: «En casa» con la base de datos: compras y cambios del carrito en vivo, lo comido plegado al vaciar el día, recontar, gastar y deshacer, cocinar y deshacer, ajustes, borrado en cascada, consolidación antes de purgar (y recuentos posteriores), `watchAll` y respaldo completo.
- `test/unit/schema_v5_test.dart`: **migración v4 → v5** (desde `test/fixtures/schema_v4.sql`, esquema idéntico a una instalación nueva) e ingredientes ignorados: se guardan, no se proponen al vincular, la receta queda completa sin ellos y viajan en el repertorio.
- `test/unit/schema_v4_test.dart`: **migración v3 → v4 con datos** (desde `test/fixtures/schema_v3.sql`): relleno de saturadas/azúcares/sal desde el alimento, unidad de la presentación y esquema idéntico a una instalación nueva.
- `test/unit/package_content_test.dart`: contenido con unidad (formato, opciones, precio por unidad, envase sugerido) y su paso por el alta y el repertorio.
- `test/unit/cart_store_test.dart`: emparejado por tienda, totales por tienda y `AddToCart` al cambiar de tienda.
- `test/unit/schema_v3_test.dart`: **migración v2 → v3 con datos** (desde `test/fixtures/schema_v2.sql`), comparando tablas, columnas, índices y triggers con una instalación nueva.
- `test/unit/recipe_food_sync_test.dart`: alimento de la receta (creación, aproximado sin peso final, peso final con escala, datos parciales, renombrar y borrar, no sobrescribir otro alimento, adoptar huérfanos y soltar vínculos antiguos, recetas anidadas y bucles, nombres únicos) y artículos que no son alimentos fuera del contador, de las sugerencias y de pendientes.
- `test/unit/recipe_scale_shopping_test.dart`: textos de ingredientes (plurales, notas, escala), envase sugerido y lista de compra con mínimos escalados y sumados entre recetas; ingredientes repetidos en un artículo, medidas de cocina pasadas a ml/g (sueltas, escaladas y de alimentos vinculados, con el peso de su porción), sumar a lo que ya estaba sin tocar lo escrito a mano, y `ShoppingQuantity` (suma por unidad y lectura de sus textos).
- `test/unit/recipe_scaling_test.dart`: texto escalado (fracciones, rangos, kg ↔ g y L ↔ ml, paréntesis, líneas vinculadas importadas o generadas), receta escalada (ida y vuelta) y copia escalada guardada como receta nueva con su alimento.
- `test/unit/recipe_ideas_test.dart`: órdenes, categorías, «hace X días» y sugerencias ponderadas sin repetir.
- `test/unit/non_food_test.dart`: propuesta por el nombre, alta en tienda, repertorio y TSV con los campos nuevos (y archivos anteriores) y respaldo completo.
- `test/unit/phase7_test.dart`:
  - adivinador de categorías e instalación nueva con categorías
  - **migración v1 → v2 con datos** (desde `test/fixtures/schema_v1.sql`, comparando el esquema con una instalación nueva)
  - asignación automática, filtro por categoría, orden por tienda, crear/renombrar/borrar categorías
  - agrupación por pasillos y gasto por categoría
  - categoría en repertorio, TSV y respaldo
  - etiquetas de báscula: parseo, lectura, aprendizaje por tienda, carrito acumulado y clave de 6 dígitos
- `test/widget/`:
  - `modules_smoke_test.dart`: recorre la app real sobre una base de datos en memoria: alimentos, registrar ingesta, recetas (vinculación automática, alimento de la receta, ingrediente desde el buscador, pegar lista e importar), compras y modo carrito con cámara simulada.
  - `onboarding_test.dart`: primer arranque.
  - `legacy_data_widget_test.dart`: descartar los datos de la versión anterior (borra el archivo, el aviso no vuelve y los datos actuales no cambian).
  - `label_review_test.dart`: revisión de la lectura de etiquetas.
  - `phase7_widget_test.dart`: lista agrupada por pasillos, categoría sugerida y filtro; flujo completo de báscula en el modo carrito; pantalla de categorías.
  - `add_food_popup_test.dart`: "Nueva comida" no reutiliza un `Comida_N` existente y la cantidad acepta coma decimal.
  - `recipes_v3_widget_test.dart`: peso final con olla guardada, aviso de tabla aproximada en el contador, escala de raciones hasta la lista de compra e ideas (sugerir, «La he preparado hoy» con la hoja de «En casa», ordenar).
  - `non_food_widget_test.dart`: filtro «No alimentarios», fuera del contador y alta sin tabla nutricional.
  - `appearance_widget_test.dart`: Apariencia desde el engranaje (elegir paleta y modo, se guardan) y la app entera con la paleta guardada (tema, anillos y degradado de la barra en las cuatro pestañas; cambia sin reiniciar).
  - `user_guide_widget_test.dart`: menú del engranaje (abre cada pantalla y cambia el tema), contenido de la guía (identificadores únicos y símbolos con icono) y cada apartado del índice lleva su título arriba; el botón ↑ vuelve al índice.
  - `recipe_scaling_widget_test.dart`: cambiar las porciones en el formulario (ajustar cantidades, solo el número o cancelar), escribir las raciones en el detalle y «Guardar como receta nueva» (y con un nombre repetido), y «Cocinar» pregunta primero las raciones (con y sin raciones en la receta).
  - `no_table_widget_test.dart`: marcar «Sin tabla nutricional» al completar un pendiente desde Alimentos (desaparece el aviso, chip en la ficha y sin «Añadir al día») y desde lo que falta de una receta (deja de faltar y la línea se marca).
  - `recipe_ignored_widget_test.dart`: ignorar ingredientes en el cálculo desde lo que falta del detalle, desde el menú de la línea del formulario (y volver a contarlos) y en «Vincular automáticamente».
  - `recipes_fixes_widget_test.dart`: el formulario de recetas lleva al campo que falta, recipientes de cocina (gestión, elección al cocinar tras las raciones y descuento), peso final con olla desde el formulario y ficha del alimento de una receta.
  - `inventory_widget_test.dart`: «En casa» en la ficha (lo comprado, recuento en dos toques, «Deshacer» y «Gasté uno»), ficha sin datos, la pantalla (se acaba, buscar y a la lista), contar tocando un alimento, la línea «En casa» en listas y buscador, la tarjeta de Compras y anotar un cocinado (y deshacerlo).
  - `shopping_fixes_widget_test.dart`: contenido en unidades, modo carrito sin lista, aviso «Añadir precio», totales por tienda en la lista y en el carrito, y borrado y búsqueda en el historial de precios (también con el teclado abierto en un móvil pequeño).
- De la auditoría técnica (`docs/AUDITORIA_TECNICA.md`): `home_notifier_test.dart` (cambio de día con la app abierta, errores de carga, borrar el día), `meal_naming_test.dart`, `app_utils_test.dart` (decimales y ruta guardada), `ingredient_matcher_test.dart`, `recipe_text_codec_test.dart`, `settings_test.dart` y `theme_provider_test.dart` (también la paleta guardada).
- `palettes_test.dart`: al menos 4 paletas; en cada una, claro y oscuro, contraste del texto sobre la barra, los botones y los colores con significado (≥ 4,5:1) y de los anillos (≥ 3:1); y que ninguna vista de `lib/presentation` use colores fijos (`Colors.*`, `Color(0x…)`), salvo el visor de la cámara.
- Integración continua (`.github/workflows/ci.yml`): `flutter analyze` y `flutter test` en cada push y pull request.

---

## Reglas que no deben romperse

1. **El repertorio es el núcleo**: lo que se compra, se cocina o se come apunta a `alimentos`. No crear catálogos paralelos.
2. **Desconocido ≠ 0**: los nutrientes desconocidos son `NULL`. Un pendiente no se registra en el contador.
3. **Nada de `REPLACE`** sobre `alimentos`: editar con `update` conserva id, uuid, vínculos y uso.
4. **Claves foráneas activas**: no borrar padres a mano esperando huérfanos. Un alimento con compras se archiva.
5. **Dinero en céntimos** (`precio_cent`). Para mostrarlo, `AppUtils.formatPrecioCent` ("1,05 €"); para leer lo que escribe el usuario, `parsePrecioCent` (acepta coma o punto).
6. **El carrito no duplica datos**: unidades y precio se leen de la compra enlazada (`compra_id`).
7. **Historial = 3 meses + la última compra de cada presentación.** La purga automática no borra nunca esa última compra (el usuario sí puede borrar una compra a mano, desde la ficha o el historial).
8. **`items_comida` es histórico**: valores ya escalados y nombre copiado. Editar la cantidad escala por proporción.
9. **`ExportDayToCsv` vacía el día tras un export con éxito** (deliberado). Para exportar sin vaciar, crear otro caso de uso.
10. **`CheckNewDayOnStartup`** exige items **y** última fecha anterior a hoy.
11. **Esquema**: tocar `tables.dart` implica subir `schemaVersion`, escribir la migración en `MigrationStrategy`, regenerar con `build_runner` y cubrirlo con tests.
12. **Formatos de intercambio estables**: el repertorio y el respaldo están versionados. Ampliarlos sin romper los archivos ya compartidos.
13. **Normalización simétrica**: `ingredient_matcher.dart` se aplica igual a recetas, búsqueda y sugerencias. No guardar columnas derivadas.
14. **Todo en local**: no consultar servicios online (ni para códigos de barras ni para OCR).
15. **Idioma español** en la interfaz, en las columnas de la base de datos, en las claves de SharedPreferences y en los comentarios.
16. **`UserSettings`**: cada campo nuevo necesita su clave en `SettingsRepositoryImpl.getSettings()` (con valor por defecto) y en `saveSettings()`.
17. **Tema** solo con `themeProvider` (modo) y `paletteProvider` (paleta); `AppStyles.tema(paleta, brillo)` construye el tema. **Ningún color fijo en las vistas**: los del esquema (`Theme.of(context).colorScheme`) o los de `context.colores` (`AppColors`: éxito, aviso, info, peligro, neutro, anillos, degradado de la barra). Cada `AppBar` lleva `flexibleSpace: const AppBarGradient()`. Un test lo vigila.
18. **Códigos de báscula**: un EAN-13 con prefijo `2` nunca se guarda como `codigo_barras` de una presentación. Su clave va en `codigos_bascula`, por tienda.
19. **Categorías por nombre** en repertorios, TSV y respaldos; nunca por id.
20. **Diálogos con campos de texto**: crear los controladores con `DialogControllers` (`widgets/dialog_controllers.dart`). Liberarlos justo después de `await showDialog` provoca "used after being disposed" mientras el diálogo aún se cierra.
21. **El alimento de una receta es derivado**: lo crea y actualiza `SyncRecipeFoods` (marca `Receta`). No editarlo a mano desde el código ni sobrescribir con él otro alimento; para cambiarlo, cambiar la receta. Guardar recetas con `SaveRecipe` (nombre único).
22. **Artículos que no son alimentos** (`es_alimento = false`): fuera del contador, de los ingredientes y de pendientes (`kPendienteSql`, `search(soloAlimentos: true)`), pero con compras y precios como cualquier producto. Los **alimentos sin tabla nutricional** (`sin_tabla`, v7) tampoco son pendientes ni se cuentan en el día, y en las recetas no cuentan en el cálculo; sí son ingredientes.
23. **«En casa» no copia**: compras y comidas se leen en vivo; solo se guardan los movimientos que no salen de otra tabla. Lo comido se pliega en movimientos **antes** de vaciar el día (`clearMealsAndItems`) y las compras se consolidan en un `saldo` **antes** de purgarlas (`PurgeOldPurchases` con `ConsolidateInventory`, en la misma transacción). Los ingredientes de un plato se restan al cocinar, nunca al comer el plato.

\*\*
NOTA PERSONAL:
Como generar el APK?

El comando es simplemente:

flutter build apk --release

Lo ejecutas desde la raíz del proyecto (d:/DESARROLLO/FlutterProjects/cal_counter).

El APK queda en build/app/outputs/flutter-apk/app-release.apk.

Si en algún momento el build falla con errores de cache (como pasó hoy), el procedimiento de rescate es:

flutter clean && flutter pub get && flutter build apk --release
\*\*
