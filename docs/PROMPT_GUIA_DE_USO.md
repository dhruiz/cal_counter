# Prompt: guía de uso integrada con índice navegable

Prompt para crear, en otro proyecto, una guía de uso como la de cal_counter (Ajustes → Guía de uso): un índice que lleva al título de cada apartado y todas las funciones de cada pantalla explicadas en una línea.

**Cómo usarlo**: copia todo lo que hay debajo de la línea en una sesión de Claude Code abierta en el otro proyecto. La implementación de referencia es Flutter. Si el proyecto usa otra tecnología, el apartado 9 explica cómo trasladarla.

---

## Tarea

Crea dentro de la app una **«Guía de uso»** que explique **todas las acciones que se pueden hacer en cada pantalla**, de la forma más breve posible pero bien explicada. Debe tener un **índice** al principio: al tocar un apartado del índice, la vista se desplaza hasta que **el título de ese apartado queda arriba del todo**. Escribe la guía en el idioma de la interfaz de la app.

Antes de programar, lee la documentación del proyecto (README, CLAUDE.md o equivalente) y respeta sus convenciones: idioma, estilos, navegación y tests.

## 1. Requisitos de funcionamiento

1. **Acceso**: una entrada «Guía de uso» en el menú de ajustes. Si el engranaje de ajustes abre una pantalla en vez de un menú, conviértelo en un **menú desplegable** con la guía en primer lugar y, debajo, las demás pantallas de ajustes, separadas por un divisor. Si hay un interruptor suelto, como el tema oscuro, va al final como casilla. Pregúntame qué entradas quiero si no está claro.
2. **Índice** dentro de una tarjeta, al principio de la guía, con:
   - las secciones numeradas («1. Primeros pasos») en negrita y con su icono;
   - debajo de cada sección, sus apartados numerados y sangrados («1.1 Ideas clave»).

   Todas las entradas se pueden tocar y tienen el color de enlace del tema.
3. **Al tocar una entrada**: desplazamiento **animado** (unos 350 ms) hasta que el título del apartado o sección queda **arriba de la vista**, justo debajo de la barra superior. Tiene que funcionar también con los **últimos** apartados.
4. **Botón flotante «Volver al índice»** (flecha hacia arriba). Aparece cuando la vista ha bajado más de unos 400 px y vuelve al índice con la misma animación.
5. **Final**: el texto «Fin de la guía» y, debajo, espacio en blanco del alto de una pantalla (ver la trampa 2 del apartado 5).
6. **Formato del contenido**:
   - **Sección**: una por zona de la app (cada pestaña principal y Ajustes), con una intro de una frase opcional. Su título va en una banda de color con icono.
   - **Apartado**: una pantalla o función, con una intro opcional.
   - **Punto**: una viñeta «**Acción**: explicación». La acción va en negrita con el **nombre exacto que se ve en la app** (botón, menú, gesto); la explicación ocupa 1 o 2 frases y dice qué hace y cómo.
   - Gestos con verbos claros: «Tocar», «Mantener pulsado», «Deslizar», «Arrastrar».
   - Nombres de botones entre comillas angulares: «Guardar».
7. **Estructura recomendada**:
   1. **Primeros pasos**: ideas clave (los conceptos propios de la app explicados en una línea), primer arranque y cómo moverse por la app.
   2. Una sección **por cada pestaña o zona** principal, en el orden en que aparecen.
   3. **Ajustes** al final, con un apartado por cada entrada del menú, incluida la propia guía.

## 2. Cómo reunir el contenido (obligatorio antes de escribir)

La guía no puede inventar ni olvidar funciones. Recórrela así:

1. **Lee la documentación** (README, docs) para saber qué hace cada zona.
2. **Lista todas las pantallas** (en Flutter, `lib/**/views/*.dart` y `lib/**/widgets/*.dart`).
3. **Extrae los textos visibles** de cada archivo: títulos, botones, tooltips, menús, chips, diálogos y mensajes de lista vacía. Por ejemplo:
   ```bash
   ext() { grep -v "^\s*//" "$1" | grep -oE "'[¿¡«A-ZÁÉÍÓÚÑ][^']{2,}'" | sed -E "s/^'|'$//g" | awk '!s[$0]++' | tr '\n' '|'; echo; }
   for f in lib/presentation/views/*.dart; do echo "=== $f"; ext "$f"; done
   ```
4. **Busca los gestos y los menús**: `onLongPress`, `Dismissible`/`onDismissed` (deslizar), `onTap`, `PopupMenuItem` (menú ⋮), `FloatingActionButton`, `tooltip:`, filtros (`FilterChip`, `ChoiceChip`, `SegmentedButton`) y enums con etiquetas visibles.
5. **Comprueba en el código cada afirmación dudosa**. Por ejemplo: ¿«Exportar» copia al portapapeles o guarda un archivo? ¿Qué filtros existen exactamente? ¿Qué pasa al borrar algo que tiene datos asociados?
6. **Sé honesto**: si un ajuste se guarda pero ninguna parte de la app lo usa, dilo en la guía («se guarda, pero de momento no cambia ningún cálculo») y avísame en el resumen final.
7. **Ninguna función sin su punto**: cada botón, menú y gesto que encuentres tiene que aparecer en algún punto de la guía.

## 3. Arquitectura (Flutter)

Archivos:

| Archivo | Contenido |
|---|---|
| `lib/presentation/views/user_guide_content.dart` | Solo datos: clases `GuideSection` → `GuideTopic` → `GuideItem` y la lista `const guiaDeUso`. Cada sección y cada apartado tiene un `id` único. |
| `lib/presentation/views/user_guide_view.dart` | La pantalla: índice, títulos, puntos, desplazamiento, botón de volver e iconos dentro del texto. |
| Menú de ajustes (p. ej. `widgets/settings_action.dart`) | La entrada «Guía de uso» → `UserGuideView.open(context)`. |
| `test/widget/user_guide_widget_test.dart` | Los tests del apartado 6. |

Separar los datos de la pantalla permite actualizar la guía sin tocar el widget y comprobar el contenido con tests.

## 4. Implementación de referencia (Flutter)

Úsala tal cual y adapta solo los colores o estilos al tema del proyecto. Los nombres van en español; tradúcelos si el proyecto usa otro idioma.

### 4.1 Datos (`user_guide_content.dart`)

```dart
import 'package:flutter/material.dart';

/// Contenido de la guía de uso. Al añadir o cambiar una función visible de
/// la app, actualizar aquí su punto.
class GuideItem {
  /// Lo que se toca o se ve, con el nombre que tiene en la app.
  final String accion;

  /// Qué hace y cómo, en una o dos frases.
  final String detalle;

  const GuideItem(this.accion, this.detalle);
}

class GuideTopic {
  final String id; // único en toda la guía
  final String titulo;
  final String? intro;
  final List<GuideItem> puntos;

  const GuideTopic({
    required this.id,
    required this.titulo,
    this.intro,
    required this.puntos,
  });
}

class GuideSection {
  final String id; // único en toda la guía
  final String titulo;
  final IconData icono;
  final String? intro;
  final List<GuideTopic> temas;

  const GuideSection({
    required this.id,
    required this.titulo,
    required this.icono,
    this.intro,
    required this.temas,
  });
}

const List<GuideSection> guiaDeUso = [
  GuideSection(
    id: 'conceptos',
    titulo: 'Primeros pasos',
    icono: Icons.lightbulb_outline,
    intro: 'Una frase sobre qué es la app.',
    temas: [
      GuideTopic(
        id: 'ideas',
        titulo: 'Ideas clave',
        puntos: [
          GuideItem('Concepto', 'Qué significa, en una o dos frases.'),
        ],
      ),
    ],
  ),
  // ... una GuideSection por zona de la app y, al final, la de Ajustes.
];
```

### 4.2 Pantalla (`user_guide_view.dart`)

```dart
import 'package:flutter/material.dart';

import 'user_guide_content.dart';

/// Guía de uso: índice al principio; tocar un apartado desplaza la vista
/// hasta su título; el botón ↑ vuelve al índice.
///
/// Todo se construye de una vez (SingleChildScrollView + Column, NO
/// ListView): así cada título tiene su contexto y Scrollable.ensureVisible
/// puede llegar a él aunque esté lejos.
class UserGuideView extends StatefulWidget {
  final List<GuideSection> secciones;

  const UserGuideView({super.key, this.secciones = guiaDeUso});

  static Future<void> open(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const UserGuideView()),
  );

  @override
  State<UserGuideView> createState() => _UserGuideViewState();
}

class _UserGuideViewState extends State<UserGuideView> {
  final _scroll = ScrollController();
  final _indice = GlobalKey();
  final Map<String, GlobalKey> _claves = {};
  bool _verVolver = false;

  GlobalKey _clave(String id) => _claves.putIfAbsent(id, GlobalKey.new);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_alDesplazar);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _alDesplazar() {
    final ver = _scroll.offset > 400;
    if (ver != _verVolver) setState(() => _verVolver = ver);
  }

  /// Lleva el widget de [clave] arriba del todo.
  void _ir(GlobalKey clave) {
    final ctx = clave.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secciones = widget.secciones;
    return Scaffold(
      appBar: AppBar(title: const Text('Guía de uso')),
      floatingActionButton: _verVolver
          ? FloatingActionButton.small(
              heroTag: 'guia_indice',
              tooltip: 'Volver al índice',
              onPressed: () => _ir(_indice),
              child: const Icon(Icons.arrow_upward),
            )
          : null,
      body: SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Todo lo que puedes hacer en cada pantalla. Toca un apartado '
              'del índice para ir a él.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 12),
            _Indice(
              key: _indice,
              secciones: secciones,
              onSeccion: (s) => _ir(_clave('s_${s.id}')),
              onTema: (t) => _ir(_clave('t_${t.id}')),
            ),
            for (var i = 0; i < secciones.length; i++) ...[
              _TituloSeccion(
                key: _clave('s_${secciones[i].id}'),
                numero: '${i + 1}',
                seccion: secciones[i],
              ),
              if (secciones[i].intro != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text.rich(
                    TextSpan(children: conIconos(secciones[i].intro!)),
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
              for (var j = 0; j < secciones[i].temas.length; j++)
                _Tema(
                  key: _clave('t_${secciones[i].temas[j].id}'),
                  numero: '${i + 1}.${j + 1}',
                  tema: secciones[i].temas[j],
                ),
            ],
            Padding(
              padding: const EdgeInsets.only(top: 32),
              child: Text(
                'Fin de la guía',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge,
              ),
            ),
            // Una pantalla de espacio al final para que también los últimos
            // apartados puedan subir hasta arriba al tocarlos en el índice.
            SizedBox(height: MediaQuery.sizeOf(context).height),
          ],
        ),
      ),
    );
  }
}

/// Símbolos que la fuente por defecto (Roboto) no incluye: se dibujan con el
/// icono que usa la app. Sin esto salen como un cuadrado o como un emoji.
const Map<String, IconData> iconosDeLaGuia = {
  '⋮': Icons.more_vert,
  '⚙': Icons.settings,
  '↑': Icons.arrow_upward,
  '→': Icons.arrow_forward,
  '⚠': Icons.warning_amber_rounded,
  '✕': Icons.close,
};

final RegExp _simbolos = RegExp('[${iconosDeLaGuia.keys.join()}]');

/// [texto] con sus símbolos (⋮, ⚙, ↑...) cambiados por iconos en línea.
List<InlineSpan> conIconos(String texto) {
  final spans = <InlineSpan>[];
  var desde = 0;
  for (final m in _simbolos.allMatches(texto)) {
    if (m.start > desde) {
      spans.add(TextSpan(text: texto.substring(desde, m.start)));
    }
    spans.add(
      WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Icon(iconosDeLaGuia[m[0]!], size: 18),
      ),
    );
    desde = m.end;
  }
  if (desde < texto.length) spans.add(TextSpan(text: texto.substring(desde)));
  return spans;
}

class _Indice extends StatelessWidget {
  final List<GuideSection> secciones;
  final ValueChanged<GuideSection> onSeccion;
  final ValueChanged<GuideTopic> onTema;

  const _Indice({
    super.key,
    required this.secciones,
    required this.onSeccion,
    required this.onTema,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enlace = theme.colorScheme.primary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Índice',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            for (var i = 0; i < secciones.length; i++) ...[
              InkWell(
                key: ValueKey('indice_${secciones[i].id}'),
                onTap: () => onSeccion(secciones[i]),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Icon(secciones[i].icono, size: 20, color: enlace),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${i + 1}. ${secciones[i].titulo}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: enlace,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              for (var j = 0; j < secciones[i].temas.length; j++)
                InkWell(
                  key: ValueKey('indice_${secciones[i].temas[j].id}'),
                  onTap: () => onTema(secciones[i].temas[j]),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(28, 6, 0, 6),
                    child: Text(
                      '${i + 1}.${j + 1}  ${secciones[i].temas[j].titulo}',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: enlace,
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TituloSeccion extends StatelessWidget {
  final String numero;
  final GuideSection seccion;

  const _TituloSeccion({
    super.key,
    required this.numero,
    required this.seccion,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 24),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(seccion.icono, color: scheme.onPrimary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$numero. ${seccion.titulo}',
              key: ValueKey('titulo_${seccion.id}'),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: scheme.onPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tema extends StatelessWidget {
  final String numero;
  final GuideTopic tema;

  const _Tema({super.key, required this.numero, required this.tema});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$numero  ${tema.titulo}',
            key: ValueKey('titulo_${tema.id}'),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          if (tema.intro != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text.rich(
                TextSpan(children: conIconos(tema.intro!)),
                style: theme.textTheme.bodyMedium,
              ),
            ),
          for (final p in tema.puntos)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('•  '),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            children: conIconos(p.accion),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const TextSpan(text: ': '),
                          ...conIconos(p.detalle),
                        ],
                      ),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
```

### 4.3 Entrada en el menú de ajustes

```dart
PopupMenuButton<String>(
  icon: const Icon(Icons.settings),
  tooltip: 'Ajustes',
  onSelected: (v) {
    if (v == 'guia') UserGuideView.open(context);
    // ... las demás entradas de ajustes
  },
  itemBuilder: (_) => const [
    PopupMenuItem(
      value: 'guia',
      child: ListTile(
        leading: Icon(Icons.menu_book_outlined),
        title: Text('Guía de uso'),
        contentPadding: EdgeInsets.zero,
      ),
    ),
    PopupMenuDivider(),
    // ... las demás pantallas de ajustes
    // y, si hay tema oscuro: CheckedPopupMenuItem(value: 'tema', checked: oscuro, ...)
  ],
)
```

## 5. Trampas conocidas (todas pasaron en el proyecto original)

1. **`ListView` (o `ListView.builder`) rompe los enlaces**: solo construye lo que está en pantalla, así que la `GlobalKey` de un título lejano no tiene contexto y `ensureVisible` no hace nada. Usa `SingleChildScrollView` + `Column`. Es solo texto, así que construirlo todo de una vez no da problemas de rendimiento.
2. **Los últimos apartados no suben hasta arriba**: el desplazamiento no puede pasar del final del contenido. Termina la guía con un `SizedBox` del **alto de la pantalla** (`MediaQuery.sizeOf(context).height`). Con un 70 % no basta: falló en el test.
3. **Símbolos que salen como un cuadrado**: Roboto no tiene ⋮ ⚙ ↑ → ⚠ ✕ ★ ✓. Según el móvil salen como un cuadrado o como un emoji. Dibújalos con `conIconos` y añade al mapa cualquier símbolo nuevo; un test lo comprueba. Roboto sí tiene « » · … • – × −.
4. **El mismo texto en el índice y en el título** hace que los tests no sepan cuál tocar. Usa claves distintas: `ValueKey('indice_<id>')` para la entrada y `ValueKey('titulo_<id>')` para el título. La `GlobalKey` va en el widget que envuelve el título, no en el `Text`.
5. **Tocar una entrada del índice que está fuera de la pantalla no hace nada** en los tests: el índice es largo. Llama antes a `tester.scrollUntilVisible(entrada, -400, scrollable: find.byType(Scrollable).first)`, que la trae a la vista aunque ya esté construida.
6. **La fuente de los tests es más ancha que la real**: puede provocar desbordamientos que no se ven en el móvil, y las capturas salen con cuadrados en vez de letras. Para revisar la guía a ojo, carga Roboto con `FontLoader` (en el SDK, `bin/cache/artifacts/material_fonts/`) en un test temporal y guarda capturas con `RenderRepaintBoundary.toImage`. Bórralo al terminar.
7. **Desplegables y filas que se desbordan** en pantallas estrechas: si tocas otras pantallas de ajustes, usa `isExpanded: true` en los desplegables y `Flexible` en las etiquetas de las filas.

## 6. Tests mínimos (`test/widget/user_guide_widget_test.dart`)

```dart
testWidgets('cada apartado del índice lleva su título arriba', (tester) async {
  tester.view.physicalSize = const Size(393 * 3, 851 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const MaterialApp(home: UserGuideView()));
  await tester.pumpAndSettle();
  final arriba = tester.getTopLeft(find.byType(SingleChildScrollView)).dy;
  final scroll = find.byType(Scrollable).first;

  Future<void> comprobar(String id, double margen) async {
    final entrada = find.byKey(ValueKey('indice_$id'));
    await tester.scrollUntilVisible(entrada, -400, scrollable: scroll);
    await tester.tap(entrada);
    await tester.pumpAndSettle();
    final titulo = tester.getTopLeft(find.byKey(ValueKey('titulo_$id')));
    expect(titulo.dy - arriba, inInclusiveRange(0, margen), reason: id);
  }

  for (final s in guiaDeUso) {
    await comprobar(s.id, 40); // 24 de margen + 10 de relleno
    for (final t in s.temas) {
      await comprobar(t.id, 24); // 20 de separación
    }
  }
});
```

Además:

- **Contenido**: los `id` son únicos (prefijos `s_` y `t_`), ninguna sección ni apartado está vacío, ninguna acción ni explicación está vacía, y todo carácter con código ≥ U+2190 (salvo `−`) tiene icono en `iconosDeLaGuia`.
- **Volver al índice**: al tocar una sección lejana, el texto «Índice» ya no se puede tocar y aparece el tooltip «Volver al índice»; al pulsarlo, «Índice» vuelve a poder tocarse (`find.text('Índice').hitTestable()`).
- **Menú**: el engranaje (`find.byTooltip('Ajustes')`) muestra «Guía de uso» y la abre. Si el menú tiene otras entradas, comprueba que cada una abre su pantalla y que la casilla del tema cambia el tema.
- Si las vistas usan providers o base de datos, monta la app con los mismos overrides que el resto de tests del proyecto.

Pasa el analizador y **todos** los tests del proyecto antes de dar el trabajo por terminado.

## 7. Mantenimiento

- Añade al CLAUDE.md (o a las normas del proyecto): **«Al añadir, quitar o cambiar una función visible, actualizar su punto en `user_guide_content.dart`. Los símbolos que Roboto no tiene se dibujan con `iconosDeLaGuia`; un test lo comprueba.»**
- Menciona la guía y su archivo de contenido en el README.

## 8. Criterios de aceptación

- [ ] El menú de ajustes tiene «Guía de uso» y la abre.
- [ ] El índice muestra todas las secciones y apartados, numerados.
- [ ] Tocar **cualquier** entrada, incluida la última, deja su título arriba, con animación.
- [ ] El botón ↑ aparece al bajar y vuelve al índice.
- [ ] Cada botón, menú, gesto y filtro de cada pantalla tiene su punto, con el nombre exacto que se ve en la app y comprobado en el código.
- [ ] Ningún símbolo sale como un cuadrado ni como un emoji.
- [ ] El analizador no da avisos y pasan todos los tests, incluidos los nuevos.
- [ ] Resumen final con lo hecho, lo comprobado y cualquier función que no hace nada o se comporta de forma rara.

## 9. Otros frameworks

La idea es la misma en cualquier tecnología: **cada título tiene un identificador, el índice desplaza hasta él, hay espacio al final y un botón para volver**.

- **Web (HTML/React/Vue)**: cada título lleva `id="t-ideas"` y el índice usa `<a href="#t-ideas">` o `element.scrollIntoView({behavior: 'smooth', block: 'start'})`. Con una cabecera fija, pon `scroll-margin-top` igual a su altura. Al final, `<div style="min-height:100vh">`. Botón «Volver al índice» que aparece al pasar 400 px de desplazamiento. Iconos en línea con SVG.
- **Jetpack Compose**: aquí `LazyColumn` sí sirve, porque se desplaza por posición: `listState.animateScrollToItem(indice)`. Calcula la posición de cada título y deja un elemento final del alto de la pantalla. El botón aparece con `listState.firstVisibleItemIndex > 0`.
- **SwiftUI**: `ScrollViewReader` + `.id("t-ideas")` en cada título y `proxy.scrollTo("t-ideas", anchor: .top)` dentro de `withAnimation`. Usa `Spacer().frame(height: altoDePantalla)` al final.
- **React Native**: `ScrollView` con `onLayout` en cada título para guardar su `y` y `scrollTo({y, animated: true})`. Con `FlatList`, `scrollToIndex` y `getItemLayout`.

Si dudas entre construir todo o de forma perezosa: si el desplazamiento usa la **posición** de un elemento (Compose, `FlatList`), puede ser perezoso; si usa el **contexto o el elemento** del título (Flutter `ensureVisible`, `scrollIntoView`), todo tiene que estar construido.
