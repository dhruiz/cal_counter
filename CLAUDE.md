# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

> El `README.md` contiene la documentación completa (arquitectura, esquema, formatos, flujos). `docs/PLAN_REDISENO_BD.md` recoge el diseño y las decisiones del modelo. Aquí está lo esencial.

## Comandos

```bash
flutter pub get
dart run build_runner build                 # tras tocar lib/data/db/tables.dart (el .g.dart se versiona)
flutter analyze                             # lint (flutter_lints)
flutter test                                # todos los tests
flutter test test/unit/backup_test.dart     # un archivo
flutter test --name "modo carrito"          # un test por nombre
flutter build apk --release                 # build/app/outputs/flutter-apk/app-release.apk
```

- Build que falla por caché: `flutter clean && flutter pub get && flutter build apk --release`.
- Tests de base de datos: `memoryDb()` de `test/helpers/test_db.dart` (Drift `NativeDatabase.memory()`, mismo esquema que en el móvil). Sin FFI ni rutas.
- Tests de widgets: app real con `ProviderScope(overrides: [appDatabaseProvider.overrideWithValue(db)])`. Para leer la base de datos desde un `testWidgets` usar `tester.runAsync(...)`. Al final, `pumpWidget(SizedBox())` para cancelar los streams. Las listas largas necesitan `scrollUntilVisible`.
- Tests de widgets que abren `MainShell`: fijar `kProduceCatalogVersionKey` en `SharedPreferences.setMockInitialValues` si no prueban la importación automática. Si un test lee assets (`rootBundle`), llamar a `rootBundle.clear()` en `setUp`: un `Future` en caché de un test anterior queda ligado a su reloj simulado y no se completa.
- Tras `enterText` en un formulario desplazable, `pumpAndSettle` antes de tocar otro control: el campo se desplaza a la vista y, mientras dura la animación, la lista no recibe toques.
- `CartModeView.scannerBuilder` permite sustituir la cámara. `labelRecognizerProvider` permite sustituir el OCR.
- **Versión de Flutter: 3.47.9** (la del CI y la de referencia). El entorno en la nube `cal_counter` la instala al arrancar; con otra versión, `flutter pub get` reescribe `pubspec.lock` (baja `intl`, `matcher`…) y esos cambios no se suben. Instalación manual: `docs/TRASPASO.md` §5. Con 3.47.9, `dart format` no cambia nada que no se haya tocado.

## Arquitectura

Clean Architecture en 3 capas, con las dependencias apuntando al dominio:

- **`lib/domain/`**: Dart puro (solo `equatable`). Contiene entidades, interfaces de repositorio (las listas devuelven `Stream`), `TransactionRunner`, servicios puros y casos de uso (cada uno una clase con un único `call(...)`). **No importa nada de `data/`.**
- **`lib/data/`**:
  - `db/`: esquema Drift en `tables.dart`, `app_database.dart` (+ `.g.dart`) y `mappers.dart`.
  - `repositories/`: implementaciones Drift (alimentos, comidas, recetas, listas, compras, `category_repository_impl` y `scale_repository_impl`).
  - `backup/`: códecs de repertorio, TSV, respaldo completo y `.db` antiguo.
  - `ocr/`: ML Kit.
  - `parsers/`: recetas desde texto.
- **`lib/presentation/`**:
  - Riverpod 2.6. `core_providers.dart` es el **único punto de creación** de la base de datos (`appDatabaseProvider`), los repositorios y los casos de uso. Hay providers por módulo: `foods_provider`, `home_provider`, `recipes_provider`, `shopping_provider`, `purchases_provider` y `data_provider`.
  - Las vistas consumen providers; nunca instancian clases de `data/`.

**Reactividad**: los repositorios exponen `watch…()` y las pantallas se actualizan solas tras cualquier escritura. **No añadir `refresh()` ni cadenas de `invalidate` manuales.** `HomeNotifier.refresh()` solo cambia de día si la app pasó la medianoche abierta.

**Transacciones**: los casos de uso que escriben en varias tablas reciben `TransactionRunner` (Drift `transaction`, que se puede anidar).

**Navegación** imperativa (`Navigator.push`/`pop`). Raíz: `StartupGate`, que muestra la bienvenida la primera vez o `MainShell`. Pestañas: Calorías, Alimentos, Recetas y Compras.

## Modelo de datos (claves)

`alimentos` es el **núcleo**: recetas, compras, listas y comidas apuntan a él.

- **Claves foráneas activas** (`PRAGMA foreign_keys = ON` en `beforeOpen`). Las cascadas y los `SET NULL` funcionan. `compras → presentaciones` es `RESTRICT`: un alimento o presentación con compras se **archiva**, no se borra (`deleteFood`/`deletePackage`).
- **`alimentos`**:
  - `uuid` único (identidad para compartir) y `UNIQUE(nombre, marca)` con `COLLATE NOCASE`. Los duplicados sin tildes se detectan en `findByNameAndBrand`.
  - Tabla nutricional por 100 g/ml con 8 nutrientes **nulables** (`NULL` = desconocido ≠ 0).
  - "Pendiente" = le falta alguno de kcal, proteínas, grasas o carbohidratos. **Un pendiente no se registra en el contador** (`AddFoodToMeal` lanza; la interfaz ofrece completarlo con `FoodFlows.ensureComplete`, que para el alimento de una receta lleva a la receta).
  - v3: `es_alimento` (`false` = limpieza, higiene...: sin tabla, **nunca pendiente**, fuera del contador y de los ingredientes con `search(soloAlimentos: true)`, pero con compras y precios) y `nutricion_aproximada` (alimento de una receta sin peso final o con ingredientes sin datos).
  - **Nunca `REPLACE`**: editar es `update` (conserva id, uuid, vínculos y `uso_count`).
- **`presentaciones`**: aquí viven los códigos de barras (únicos, **normalizados** con `normalizeBarcode`: solo dígitos, UPC-A → EAN-13) y el `contenido` neto (€/kg). Un alimento puede tener varias.
  - v4: `unidad` del contenido (`NULL` = la del alimento, g o ml; `'ud'` = unidades, «cartón de 18 huevos»). Se escribe con `ContentField` (g/kg, ml/L o uds.; kg y L se guardan en g y ml) y se muestra con `formatContenido`/`packageContentText` (`package_content.dart`). En unidades no hay €/kg sino €/ud. (`PurchaseRecord.precioReferencia`) y `suggestPackage` las ignora.
- **`compras`**: `precio_cent` (**dinero en céntimos**), `unidades`, `establecimiento_id` y fecha `YYYY-MM-DD`. **Historial = 3 meses + la última compra de cada presentación** (`PurgeOldPurchases` al abrir la app y antes de exportar).
- **Carrito**: `items_lista.compra_id` apunta a la compra y de ahí salen unidades y precio (**nada se copia**). Desmarcar quita el vínculo y conserva la compra. "Quitar del carrito" borra la compra.
  - **Por tienda**: `ShoppingItem.tiendaCompra` (tienda de la compra enlazada). Cada tienda es un ticket: `totalsByStore` (`store_totals.dart`) y `ShoppingItemsState.totalesPorTienda`/`totalTiendaCent`. `findItemForFood(..., tienda:)` y `AddToCart` no suman a una compra de otra tienda: registran otra compra (y otro artículo).
  - **Sin lista**: `CartModeView.startWithoutList` pide la tienda, crea la lista «Tienda · fecha» y la borra si se sale sin comprar nada. `CartModeView(tienda:)` evita volver a preguntar.
- **`ingredientes_receta`**: `texto` siempre (generado al elegir el alimento con `ingredientLine`, o el original de recetas antiguas/importadas, que quedan «por vincular»), más `alimento_id`/`cantidad`/`unidad` opcionales (`g`, `ml` o nombre de una porción) y `nota` (v3). El vínculo va con la fila: el formulario edita filas, no texto.
  - v5: `ignorado` = se usa pero **no cuenta en el cálculo** (sal, agua, hojas para envolver): `calculateRecipeNutrition` lo salta (como a un opcional, aunque esté vinculado), no genera `issues`, no está `porVincular` y `SuggestIngredientLinks` no lo propone. Sigue en el detalle («Ignorado en el cálculo», `kIgnoradoEnElCalculo`), el modo cocina y la lista de compra; no cambia el texto. Se marca con «Ignorar» en lo que falta del detalle (`RecipeActions.setIgnored`), el menú ⋮ de la línea del formulario, la hoja del ingrediente y `RecipeLinkView`. Usar `porVincular` (no `!vinculado`) para contar lo que falta por vincular.
- **`recetas`**: `alimento_id` es el alimento «Nombre · Receta» (`kMarcaReceta`), **derivado**: lo crea y actualiza `SyncRecipeFoods` (nunca a mano). `peso_final_g` sin olla; `ultima_preparacion` (v3) para las ideas. Nombre único (`SaveRecipe`).
- **`items_lista.cantidad_minima`** (v3): g/ml del alimento que piden las recetas, escalado y sumado entre recetas; `cantidad` es el texto. Editar a mano la cantidad o el alimento lo borra.
- **`items_comida`**: valores **ya escalados** y nombre copiado (histórico), más un `alimento_id` informativo. Editar la cantidad aplica `ratio = nueva/anterior` sobre lo guardado. v4: `grasas_saturadas`, `azucares` y `sal` (nulables: `NULL` = el alimento no lo tenía); Calorías los suma con `PartialTotal` (solo los conocidos y cuántos faltan).
- **Búsqueda**: FTS5 (`alimentos_fts`, triggers) por prefijo, sin tildes, con singular y sinónimos (`searchVariants`). `normalizeText` convierte la ß en «ss» y `ftsQuery` busca cada variante con «ss» también con ß (el índice guarda el nombre tal cual). 8–14 dígitos se buscan como código. Después de lo encontrado por prefijo (mismo orden) `_searchQuery` añade lo que contiene cada palabra **dentro** de otra, solo para palabras de 4 letras o más (`FoodSearchRules.letrasParaBuscarDentro`; «hack» → «Rinderhackfleisch», «sal» no trae «Physalis»). `findByNameAndBrand`/`findSimilar` usan `dentroDePalabras: false`. `TextFilter` (`text_filter.dart`) hace esa comparación: las mismas normalizaciones y sinónimos, cada palabra dentro del texto («kohl» → «Weißkohl»), con `dentroDesde` para exigir principio de palabra a las cortas; el historial de precios lo usa sin límite.
- **Categorías** (v2): `categorias` (`nombre` único NOCASE, `orden` general) y `alimentos.categoria_id` (`SET NULL`). `orden_pasillos` (PK tienda + categoría) guarda el orden propio de una tienda; sin filas se usa el general. 13 categorías por defecto (`defaultCategories`), sembradas con `sembrarCategorias`.
- **Báscula** (v2): `establecimientos.formato_bascula` (`'precio'|'peso'|NULL`) y `longitud_clave` (6 o 7). `codigos_bascula` (único por tienda + `clave`) apunta a la presentación "Al peso" del alimento. `compras.peso_g` es el peso real de la compra.
- **Esquema actual: v5** (`schemaVersion = 5`; v3, v4 y v5 solo añaden columnas; v4 rellena lo comido desde su alimento; v5 añade `ingredientes_receta.ignorado`). Cambiarlo exige subir `schemaVersion`, añadir la migración en `onUpgrade` (`if (from < N)`), ejecutar `build_runner` y escribir tests. Los tests de migración parten de `test/fixtures/schema_v1.sql` (v1→v2, `phase7_test.dart`), `schema_v2.sql` (v2→v3, `schema_v3_test.dart`), `schema_v3.sql` (v3→v4, `schema_v4_test.dart`) y `schema_v4.sql` (v4→v5, `schema_v5_test.dart`), y comparan tablas, columnas, índices y triggers con una instalación nueva. Para una v6, generar `schema_v5.sql` desde una instalación nueva **antes** de tocar `tables.dart` (volcado de `sqlite_master` ordenado por `rowid`, sin las tablas internas `alimentos_fts_*` pero **con** los triggers `alimentos_fts_ai/ad/au`).

## Lógica de negocio crítica

- **Alta según el contexto**:
  - En la tienda (carrito/lista), un código desconocido avisa "no registrado" y pide solo nombre, marca, presentación y precio (`RegisterFoodInStore`, transaccional). **Nunca la tabla nutricional.**
  - En casa (`FoodFlows.foodForBarcode`) se ofrece el alta completa u "otra presentación de…".
- **Recetas** (`nutrition_calculator.dart`, `recipe_food.dart`): gramos = cantidad (g/ml) o cantidad × porción; total, por 100 g (`peso = peso_final_g ?? Σ gramos crudos`) y por porción. Se calcula **con los datos que hay**: `exacta` = ingredientes completos **y** peso final; si no, `aproximada` (aviso en la receta, en la ficha y al añadir en el contador). `issues` lista lo que falta con su acción (vincular, cantidad, peso de la porción, completar; `circular` corta bucles entre recetas). `SuggestIngredientLinks` propone vínculos (solo alimentos).
  - **Cada receta es un alimento** «Nombre · Receta» (`SyncRecipeFoods`). En su ficha (`recipeByFoodProvider`), «Ingredientes a la lista» lleva los ingredientes (`AddToShoppingListDialog.showForRecipe`) y no hay «Registrar compra», presentaciones ni precios; al editarlo, aviso naranja. El alimento se crea cuando se conocen los 4 esenciales y después se actualiza siempre. Lo llaman `SaveRecipe`, `SetRecipeFinalWeight` y el **vigilante** `recipeFoodSyncProvider` (escuchado en `MainShell`, reacciona a `watchNutritionInputs`: recetas, ingredientes, alimentos y porciones). Solo escribe lo que cambia (si no, bucle). **Nunca sobrescribe otro alimento** (conflicto → aviso en la receta); adopta un `preparado` huérfano con su nombre; suelta vínculos antiguos a alimentos que no son `preparado`. Borrar la receta conserva su alimento.
  - **Ingredientes desde el buscador** (`IngredientSheet`, `FoodPickerView(soloAlimentos:, excluir:)`), peso final con olla (`FinalWeightDialog(recipiente:, conRecipiente:)`, ollas en SharedPreferences `recipientes_cocina`, gestionadas en Ajustes → «Recipientes de cocina» (`CookingPotsView`); `CookModeView.open` pregunta antes las raciones con `ChooseServingsSheet` (las deja en `recipeScaleProvider`) y luego el recipiente con `ChoosePotSheet`, y al pesar se descuenta solo; el campo de peso final del formulario también abre el diálogo), escala para verla (`recipeScaleProvider`, `scaledIngredientText`; recuadro resaltado «¿Para cuántas raciones?» arriba del detalle, con `RecipeScale`/`RecipeScaleStepper` de `recipe_scale_widgets.dart`; el peso final se guarda dividido por la escala) o para guardarla (`scaleRecipe`/`scaleIngredient` de `recipe_scaling.dart`: al cambiar las porciones en el formulario se pregunta si ajustar las cantidades; «Guardar como receta nueva» del detalle con `SaveScaledRecipeCopy`; `scaledIngredientText(marcarSinCantidad: false)` deja igual las líneas sin cantidad), lista de compra con mínimos (`AddIngredientsToShoppingList`, `suggestPackage`) e ideas (`recipe_ideas.dart`: `suggestRecipe` con `Random` y fecha inyectables).
- **Carbohidratos objetivo = residuo calórico**: `(kcal − (prot·4 + grasas·9))/4`. **TDEE**: Katch-McArdle si hay % de grasa válido (ignora el sexo); si no, Mifflin-St Jeor. Después, `× factor de actividad`.
- **`ExportDayToCsv` vacía `comidas` e `items_comida` tras un export con éxito.** Es deliberado; no quitarlo. CSV con TAB y extensión `.csv`.
- **`CheckNewDayOnStartup`** solo dispara si hay items **y** la última fecha es anterior a hoy.
- **Intercambio** (`data/backup/`):
  - Repertorio JSON versionado (`cal_counter/repertorio` v1) **sin datos personales**. Fusión con `ImportRepertoire`: uuid → código → nombre y marca, rellena huecos, `ConflictPolicy` para valores distintos, una transacción, `dryRun` para la vista previa.
  - Respaldo completo (`cal_counter/respaldo`) que reemplaza todo y guarda antes una copia automática. Las claves de `kAjustesDeLosDatos` (marcas que describen el contenido de la base de datos, como `catalogo_frutas_version`) se borran si el respaldo no las trae: `restore(json, ajustesDeLosDatos: ...)`.
  - TSV ampliado; acepta la cabecera antigua de 6 columnas.
  - `.db` antiguo (`LegacyData`) y migración de la instalación anterior (`MigrateLegacyData`), sin tocar el archivo original. «Descartar» en el aviso de Datos y respaldos lo borra (`discardLegacyDatabase`, con confirmación) y marca `kLegacyMigrated`.
  - Los formatos ya compartidos no deben romperse: solo campos **añadidos y opcionales**. v3 añadió `es_alimento` (solo si `false`), `nutricion.aproximada` (solo si `true`) y la `nota` del ingrediente al repertorio, y la columna final `es_alimento` (`no`) al TSV. v4 añadió la `unidad` de la presentación al repertorio (solo si es `ud`) y v5 el `ignorado` del ingrediente (solo si es `true`).
  - **La categoría viaja por nombre**, nunca por id: campo `categoria` del repertorio (se crea en destino si no existe; un alimento local solo la toma si no tenía), columna `categoria` del TSV y tablas `categorias`/`orden_pasillos`/`codigos_bascula` en el respaldo. Al restaurar un respaldo v1 se resiembran las categorías y se reclasifican los alimentos.
- **Categorías y pasillos** (`category_guesser.dart`, `aisle_grouping.dart`, `CategoryRepository`):
  - `FoodRepository.saveFood(food, {adivinarCategoria = true})` asigna al insertar la categoría de `guessCategoryName` si `categoriaId` es null. El formulario pasa `adivinarCategoria: false` (muestra la sugerencia y decide el usuario).
  - Filtro: `search`/`watchSearch(categoriaId:)`; `kSinCategoria = 0` = sin categoría.
  - `groupByAisle`: un artículo vinculado usa la categoría de su alimento, el texto libre se clasifica por nombre y "Otros" va al final. Listas y "Te falta" del modo carrito se agrupan así.
  - Gasto por categoría: `PurchaseRepository.spendingByCategory(desde)`.
- **Etiquetas de báscula** (`scale_barcode.dart`, `scale_labels.dart`, `ScaleRepository`): EAN-13 con prefijo `2`. Clave = 7 primeros dígitos (6 si la tienda lleva dígito de control del precio en la 7ª); valor = cifras 8–12, importe en céntimos o peso en gramos según la tienda.
  - Se aprende **por tienda**: formato (primera etiqueta), producto (`LinkScaleCode` → presentación "Al peso") y clave de 6 (`useShortKeys`, si dos bandejas solo difieren en la cifra 7 y el usuario confirma).
  - Formato peso: importe = peso × último €/kg (`lastPricePerKiloCent`); la primera vez se pide.
  - `AddToCart(alPeso: true, pesoG:)` acumula varios paquetes en una sola compra (importe y peso sumados, 1 unidad). `PurchaseRecord.precioPorKiloCent` usa `peso_g` si existe.
  - En casa, `FoodFlows.scanAtHome` la reconoce en cualquier tienda y con formato peso precarga los gramos.
  - **Un código de báscula nunca se guarda como `codigo_barras`** de una presentación.
- **Catálogo base (retirado)**: los 678 alimentos genéricos de versiones anteriores ya no se incluyen. Las instalaciones que lo cargaron lo conservan; el archivo está en `test/fixtures/alimentos_base_v1.json` solo para que los tests comprueben que la lista de frutas y verduras no choca con él (uuid y nombre).
- **Frutas y verduras**: `assets/semilla/frutas_verduras.json` (229: 130 CIQUAL 2025 + 99 USDA SR Legacy; se lee con `loadProduceCatalog()`, sin caché porque se usa una vez; `AppConstants.produceCatalogCount` debe coincidir, lo comprueba un test; nombre «español / alemán» para buscar en los dos idiomas). **Generado** por `tool/semilla/generar_frutas_verduras.py` (`python3 tool/semilla/generar_frutas_verduras.py`; descarga CIQUAL de Zenodo y SR Legacy de FoodData Central, con sha256 fijado), que también reescribe `docs/FRUTAS_VERDURAS.md`: no editar a mano. Ningún valor se escribe ni se estima: un dato sin cifra en la fuente queda `null`. CIQUAL si publica cifra para los 4 esenciales (carbohidratos sin fibra, proteína N × 6,25, sal directa); si no, el alimento entero de USDA (carbohidratos con fibra; sal = sodio × 2,5). Nunca se mezclan fuentes en una tabla. **Se importa sola una vez por versión** al abrir la app (`autoImportProduceProvider`, escuchado en `MainShell`; clave `catalogo_frutas_version`). Al regenerar la lista hay que subir `kProduceCatalogVersion` para que llegue a las instalaciones existentes. «Empezar vacío» y «Empezar con frutas y verduras» de la bienvenida la marcan como hecha.
- **Carnes, aves y despensa** (repertorio para importar a mano, no es un asset): `docs/alimentos/carnes_aves_y_despensa.json` (42), **generado** por `tool/semilla/generar_carnes_aves_despensa.py`, que reescribe también su `.md`. Base CIQUAL; los nutrientes sin cifra en CIQUAL se completan con el equivalente USDA (nota por alimento), salvo las kcal: sin kcal en CIQUAL, el alimento entero sale de USDA; las saturadas solo si la grasa total de USDA está a ±25 %. Las alcaparras son la misma entrada (uuid) que en `frutas_verduras.json`. Los dos generadores comparten la descarga y lectura de fuentes en `tool/semilla/fuentes.py`.
- **OCR**: `NutritionLabelParser` (Dart puro, con tests) y `MlKitLabelRecognizer`. Los valores se revisan (`LabelReviewSheet`) y pasan al formulario: **nunca se guardan sin confirmar**.
- **Precios**: mostrar con `AppUtils.formatPrecioCent` ("1,05 €"); campos con `suffixText: '€'`; leer con `parsePrecioCent` (coma o punto).
- **Escáner**: `mobile_scanner`; siempre se ofrece escribir el código a mano. **Todo local**: no consultar servicios online. `BarcodeScannerPanel` solo lee mientras su ruta es la actual (con una hoja, un diálogo u otra pantalla encima se pausa), con `activo: true` (el modo carrito pasa `!_busy`) y con la app en primer plano. El panel no vibra: vibra quien acepta el código.
- **Artículos que no son alimentos**: interruptor «Es un alimento» en `FoodFormView` y `NewProductSheet`, propuesto por `pareceNoAlimentario` (categorías Limpieza e Higiene). `FoodFlows.registerIntake` los rechaza.
- **Fórmula de requerimientos única**: getters `proteinsRequired`, `fatsRequired` y `carbsRequired` (recortado a 0) de `UserSettings`; no duplicarla en vistas ni notifiers.
- **Cambio de día con la app abierta**: `HomeView` escucha `AppLifecycleListener(onResume:)` → `HomeNotifier.syncToday()` (reloj inyectable), que mueve `selectedDate` al día actual, vuelve a observar `watchDay` y relanza el diálogo de nuevo día. `refresh()` también reintenta si el flujo del día falló (`HomeState.error`).
- **Comidas nuevas**: `nextMealName` (mayor `Comida_N` + 1, nunca un nombre existente).
- **Campos numéricos**: coma o punto (`parseDecimal` de `money.dart` o `AppUtils.parseDecimal`, `AppUtils.decimalInputFormatter`); precargar con `AppUtils.formatNumero`/`formatDecimalEditable`.
- **Búsqueda de recetas por ingredientes** (`ingredient_matcher.dart`): se ejecuta en cada pulsación; `parseIngredientLine` tiene caché (función pura, `ParsedIngredient.tokens` inmodificable). No crear `RegExp` dentro de bucles.

## Toolchain Android (no tocar sin revisar)

- AGP 9.1.0 + Gradle 9.3.1 + KGP 2.4.0, con `android.builtInKotlin=false` / `android.newDsl=false` (los flags de la plantilla de Flutter 3.47: su plugin de Gradle aún no soporta `newDsl=true`). Flutter de referencia: 3.47.x.
- **`file_picker` 13+** (la 11 no aplicaba KGP bajo AGP 9 y no compilaba). API 12+: `saveFile(fileName:, bytes:)` escribe el archivo vía SAF y devuelve `Uri?` (mostrar con `AppUtils.formatRutaGuardada`; ruta vacía = cancelado para `ExportDayToCsv`); `pickFile()` devuelve `PlatformFile?` y se lee con `readAsBytes()` (sin `withData` ni `FilePickerResult`). Todo pasa por `FileTransfer` salvo el CSV del día, recetas e historial.
- **`google_mlkit_text_recognition` ^1.0.3** (con `google_mlkit_commons` 1.0.x): usa el Kotlin integrado de AGP, así que no dispara el aviso de Flutter sobre plugins que aplican KGP. La 0.16 sí lo aplicaba y Flutter avisa de que versiones futuras no compilarán con plugins así; no volver a ella.
- **R8**: `android/app/proguard-rules.pro` lleva `-dontwarn` para los reconocedores de chino/devanagari/japonés/coreano que referencia ML Kit y que no se incluyen (solo `TextRecognitionScript.latin`; el plugin los declara `compileOnly`). Sin esas reglas el build release falla en `minifyReleaseWithR8`.
- **Manifiesto**: sin permisos de almacenamiento (todo por SAF) y sin `INTERNET` en release (`tools:node="remove"`; lo añade la telemetría de ML Kit). Debug/profile lo declaran para las herramientas de Flutter. Firma de release opcional con `android/key.properties` (no versionado).
- `file_saver` se eliminó; no reintroducirlo.
- **Nombre visible «CalCounter»** (`android:label` y `MaterialApp.title`). El paquete, la base de datos y los formatos (`cal_counter/repertorio`, `cal_counter/respaldo`) siguen siendo `cal_counter`: no renombrarlos.
- **Icono** (adaptativo + monocromo + clásico) y logo (`docs/marca/`): **generados** por `python3 tool/icono/generar_icono.py` (Pillow y numpy). No editar los PNG a mano: cambiar la geometría o los colores del script y volver a ejecutarlo.
- SQLite la incluye `sqlite3` mediante build hooks (descarga binarios al compilar).

## Convenciones

- **Idioma español** en la interfaz, columnas de la base de datos, claves de SharedPreferences y comentarios. No mezclar idiomas. Nombres de clases en inglés (`Food`, `Recipe`...), campos en español.
- Al añadir campos a `UserSettings`: añadir su clave en `SettingsRepositoryImpl` tanto en `getSettings()` (con default de `UserSettings.initial()`) como en `saveSettings()`.
- **Tema y paletas**: modo con `themeProvider` y paleta con `paletteProvider` (clave `paleta_colores`, por `AppPalette.name`); `main.dart` usa `AppStyles.tema(paleta, brillo)` (`lib/core/styles.dart`, en caché). Las paletas (`lib/core/palettes.dart`, enum `AppPalette`: Violeta, Océano, Esmeralda, Atardecer, Frambuesa y Medianoche) dan la semilla del `ColorScheme` (variante `vibrant`), el acento (terciarios con `fidelity`: botón flotante), el degradado de la barra y los anillos, en claro y en oscuro; `primarioClaro`/`contenedorClaro`/`contenedorOscuro` corrigen un tono del esquema que no convence. **Nada de colores fijos en `lib/presentation`** (`palettes_test.dart` lo comprueba; solo se libra el visor de la cámara): esquema (`Theme.of(context).colorScheme`) o `context.colores` (`AppColors` de `lib/core/app_colors.dart`: `exito`, `aviso`, `info`, `peligro`, `neutro`, `favorito`, `anillo*`, `barraInicio`/`barraFin`/`sobreBarra`, `vivo`); texto sobre un relleno de color con `AppColors.textoSobre`; texto secundario con `AppStyles.etiqueta(context)`. Cada `AppBar` lleva `flexibleSpace: const AppBarGradient()` (`widgets/app_bar_gradient.dart`) y no fija colores (los pone `appBarTheme`). Al añadir una paleta, los tests de contraste deben pasar en claro y en oscuro. Avisos con `InfoBanner` y alimentos con `FoodTile`/`PendingChip` (`widgets/food_widgets.dart`). Categorías con `CategoryDropdown`/`pickCategory` (`widgets/category_widgets.dart`).
- Engranaje de Ajustes en el AppBar de las pestañas con `SettingsAction` (`widgets/settings_action.dart`): menú con Guía de uso (`UserGuideView`), Datos y respaldos, Categorías y pasillos, Recipientes de cocina, Datos personales (`PersonalDataView`), Apariencia (`AppearanceView`: paleta y modo) y Tema oscuro.
- **Guía de uso**: contenido en `views/user_guide_content.dart` (secciones → temas → puntos «acción: explicación»). **Al añadir, quitar o cambiar una función visible, actualizar su punto de la guía.** Los símbolos que Roboto no tiene se dibujan con `iconosDeLaGuia` (un test lo comprueba).
- **Formularios largos**: en un `SingleChildScrollView` (no `ListView`, que desmonta y deja sin validar los campos fuera de pantalla) y, si `validate()` falla, `revealFirstFormError(_formKey)` (`widgets/form_scroll.dart`) lleva al primer campo con error. Un bloque que no es campo (los ingredientes) se valida como `FormField`. Campos repetidos del mismo tipo con `ValueKey` (en una lista, el estado y el foco van por posición: un aviso que aparece encima los desplazaba al campo vecino) y los avisos que aparecen y desaparecen al escribir, debajo de los campos que los provocan.
- **SnackBar con acción**: en Flutter 3.47 es persistente por defecto (`persist: false` + `duration` si debe cerrarse solo) y vive en el `ScaffoldMessenger` raíz: si su acción usa el estado de la pantalla, quitarlo al salir (`PopScope`) y comprobar `mounted` (ver `ShoppingListDetailView._toggle`).
- **Diálogos con campos de texto: usar `DialogControllers`** (`widgets/dialog_controllers.dart`). Liberar un `TextEditingController` justo después de `await showDialog` provoca "used after being disposed" mientras el diálogo aún se cierra.
